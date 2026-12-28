#!/usr/bin/env node
/**
 * SignalClear (清讯信号) — Comprehensive Offline Unit Test & AppGallery Compliance Gate
 * Zero external dependencies. Run with: node scripts/run_all_tests.mjs
 */

import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import zlib from 'node:zlib';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..');

// Auto re-exec with --experimental-transform-types so plain `node scripts/run_all_tests.mjs`
// can import ArkTS enum/class modules cleanly without flags or warnings.
if (!process.execArgv.includes('--experimental-transform-types')) {
  const res = spawnSync(
    process.execPath,
    ['--experimental-transform-types', '--no-warnings', __filename, ...process.argv.slice(2)],
    { stdio: 'inherit', cwd: REPO_ROOT }
  );
  process.exit(res.status ?? 1);
}

// ---------------------------------------------------------------------------
// Minimal test harness
// ---------------------------------------------------------------------------
let totalTests = 0;
let passedTests = 0;
const failures = [];

function suite(title, fn) {
  console.log(`\n━━ ${title} ━━`);
  fn();
}

function test(name, fn) {
  totalTests++;
  try {
    fn();
    passedTests++;
    console.log(`  ✓ ${name}`);
  } catch (err) {
    failures.push({ name, err });
    console.error(`  ✗ ${name}`);
    console.error(`    ${err instanceof Error ? err.message : String(err)}`);
  }
}

// ---------------------------------------------------------------------------
// Load real pure ArkTS modules into an isolated temp dir (splitting interface
// imports to `import type` for Node ESM type-stripping compatibility)
// ---------------------------------------------------------------------------
function preparePureArkTsModules() {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'signalclear-test-'));
  const filesToStage = [
    'entry/src/main/ets/model/SignalModels.ets',
    'entry/src/main/ets/utils/SignalConverters.ets',
    'entry/src/main/ets/utils/ReportFormatter.ets',
    'entry/src/main/ets/theme/FreshTheme.ets'
  ];

  // Collect all exported interface names across staged files
  const interfaceNames = new Set();
  const rawMap = new Map();
  for (const rel of filesToStage) {
    const src = fs.readFileSync(path.join(REPO_ROOT, rel), 'utf8');
    rawMap.set(rel, src);
    for (const m of src.matchAll(/export\s+interface\s+([A-Za-z0-9_]+)/g)) {
      interfaceNames.add(m[1]);
    }
  }

  for (const rel of filesToStage) {
    let code = rawMap.get(rel);
    // Rewrite relative imports: append .ts and split interface symbols into `import type`
    code = code.replace(
      /import\s*\{([\s\S]*?)\}\s*from\s*['"](\.[^'"]+)['"];/g,
      (_match, specifiers, modPath) => {
        const names = specifiers
          .split(',')
          .map((s) => s.trim())
          .filter(Boolean);
        const typeNames = names.filter((n) => interfaceNames.has(n));
        const valueNames = names.filter((n) => !interfaceNames.has(n));
        const target = modPath.endsWith('.ts') ? modPath : `${modPath}.ts`;
        const parts = [];
        if (typeNames.length > 0) {
          parts.push(`import type { ${typeNames.join(', ')} } from '${target}';`);
        }
        if (valueNames.length > 0) {
          parts.push(`import { ${valueNames.join(', ')} } from '${target}';`);
        }
        return parts.join('\n');
      }
    );

    const outPath = path.join(tmpDir, rel.replace(/\.ets$/, '.ts'));
    fs.mkdirSync(path.dirname(outPath), { recursive: true });
    fs.writeFileSync(outPath, code, 'utf8');
  }

  return tmpDir;
}

// ---------------------------------------------------------------------------
// Helpers for JSON5 parsing, PNG inspection, and ArkTS scanning
// ---------------------------------------------------------------------------
function parseJson5Loose(raw) {
  // Strip single-line and block comments safely outside string literals
  let out = '';
  let inStr = false;
  let quote = '';
  let esc = false;
  for (let i = 0; i < raw.length; i++) {
    const ch = raw[i];
    const next = raw[i + 1];
    if (inStr) {
      out += ch;
      if (esc) {
        esc = false;
      } else if (ch === '\\') {
        esc = true;
      } else if (ch === quote) {
        inStr = false;
      }
      continue;
    }
    if (ch === '"' || ch === "'") {
      inStr = true;
      quote = ch;
      out += ch;
      continue;
    }
    if (ch === '/' && next === '/') {
      while (i < raw.length && raw[i] !== '\n') i++;
      out += '\n';
      continue;
    }
    if (ch === '/' && next === '*') {
      i += 2;
      while (i < raw.length && !(raw[i] === '*' && raw[i + 1] === '/')) i++;
      i++;
      continue;
    }
    out += ch;
  }
  // Remove trailing commas before } or ]
  const cleaned = out.replace(/,\s*([}\]])/g, '$1');
  return JSON.parse(cleaned);
}

function paethPredictor(a, b, c) {
  const p = a + b - c;
  const pa = Math.abs(p - a);
  const pb = Math.abs(p - b);
  const pc = Math.abs(p - c);
  if (pa <= pb && pa <= pc) return a;
  if (pb <= pc) return b;
  return c;
}

function inspectPng(absPath) {
  const buf = fs.readFileSync(absPath);
  const sig = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  assert.ok(buf.subarray(0, 8).equals(sig), `Invalid PNG signature: ${absPath}`);
  let offset = 8;
  let width = 0;
  let height = 0;
  let bitDepth = 0;
  let colorType = 0;
  let interlace = 0;
  const idatChunks = [];
  while (offset + 8 <= buf.length) {
    const length = buf.readUInt32BE(offset);
    const type = buf.subarray(offset + 4, offset + 8).toString('ascii');
    const data = buf.subarray(offset + 8, offset + 8 + length);
    if (type === 'IHDR') {
      width = data.readUInt32BE(0);
      height = data.readUInt32BE(4);
      bitDepth = data.readUInt8(8);
      colorType = data.readUInt8(9);
      interlace = data.readUInt8(12);
    } else if (type === 'IDAT') {
      idatChunks.push(data);
    }
    offset += 12 + length;
  }
  let cornerAlpha = 255;
  let minAlpha = 255;
  let maxAlpha = 255;
  if ((colorType === 6 || colorType === 4) && idatChunks.length > 0) {
    assert.equal(bitDepth, 8, `Unsupported bitDepth ${bitDepth} for alpha scan: ${absPath}`);
    assert.equal(interlace, 0, `Unsupported interlaced PNG for alpha scan: ${absPath}`);
    const bpp = colorType === 6 ? 4 : 2;
    const stride = width * bpp;
    const raw = zlib.inflateSync(Buffer.concat(idatChunks));
    assert.equal(raw.length, height * (stride + 1), `Unexpected inflated PNG size: ${absPath}`);
    const prev = new Uint8Array(stride);
    const curr = new Uint8Array(stride);
    minAlpha = 255;
    maxAlpha = 0;
    for (let y = 0; y < height; y++) {
      const rowStart = y * (stride + 1);
      const filter = raw[rowStart];
      for (let x = 0; x < stride; x++) {
        const val = raw[rowStart + 1 + x];
        const a = x >= bpp ? curr[x - bpp] : 0;
        const b = prev[x];
        const c = x >= bpp ? prev[x - bpp] : 0;
        if (filter === 0) curr[x] = val;
        else if (filter === 1) curr[x] = (val + a) & 0xff;
        else if (filter === 2) curr[x] = (val + b) & 0xff;
        else if (filter === 3) curr[x] = (val + ((a + b) >> 1)) & 0xff;
        else if (filter === 4) curr[x] = (val + paethPredictor(a, b, c)) & 0xff;
        else throw new Error(`Unsupported PNG filter ${filter} in ${absPath}`);
      }
      if (y === 0) {
        cornerAlpha = curr[bpp - 1];
      }
      for (let x = bpp - 1; x < stride; x += bpp) {
        const alpha = curr[x];
        if (alpha < minAlpha) minAlpha = alpha;
        if (alpha > maxAlpha) maxAlpha = alpha;
      }
      prev.set(curr);
    }
  }
  return { width, height, bitDepth, colorType, cornerAlpha, minAlpha, maxAlpha };
}

function walkFiles(dir, predicate, acc = []) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    if (entry.name === 'node_modules' || entry.name === '.git' || entry.name === 'build') {
      continue;
    }
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      walkFiles(full, predicate, acc);
    } else if (predicate(full)) {
      acc.push(full);
    }
  }
  return acc;
}

function stripStringsAndComments(code) {
  let out = '';
  let state = 'code';
  let esc = false;
  for (let i = 0; i < code.length; i++) {
    const ch = code[i];
    const next = code[i + 1];
    if (state === 'code') {
      if (ch === '/' && next === '/') {
        state = 'line_comment';
        i++;
      } else if (ch === '/' && next === '*') {
        state = 'block_comment';
        i++;
      } else if (ch === "'") {
        state = 'squote';
      } else if (ch === '"') {
        state = 'dquote';
      } else if (ch === '`') {
        state = 'template';
      } else {
        out += ch;
      }
    } else if (state === 'line_comment') {
      if (ch === '\n') {
        state = 'code';
        out += '\n';
      }
    } else if (state === 'block_comment') {
      if (ch === '*' && next === '/') {
        state = 'code';
        i++;
      }
    } else if (state === 'squote' || state === 'dquote') {
      if (esc) {
        esc = false;
      } else if (ch === '\\') {
        esc = true;
      } else if ((state === 'squote' && ch === "'") || (state === 'dquote' && ch === '"')) {
        state = 'code';
      }
    } else if (state === 'template') {
      if (esc) {
        esc = false;
      } else if (ch === '\\') {
        esc = true;
      } else if (ch === '`') {
        state = 'code';
      }
    }
  }
  return out;
}

function checkBalancedDelimiters(code, relPath) {
  const clean = stripStringsAndComments(code);
  const stack = [];
  const pairs = { '(': ')', '[': ']', '{': '}' };
  const closers = new Set([')', ']', '}']);
  for (let i = 0; i < clean.length; i++) {
    const ch = clean[i];
    if (pairs[ch]) {
      stack.push(pairs[ch]);
    } else if (closers.has(ch)) {
      const expected = stack.pop();
      assert.equal(ch, expected, `Unmatched '${ch}' in ${relPath}`);
    }
  }
  assert.equal(stack.length, 0, `Unclosed delimiters [${stack.join('')}] in ${relPath}`);
}

// ---------------------------------------------------------------------------
// Main test execution
// ---------------------------------------------------------------------------
const tmpDir = preparePureArkTsModules();

try {
  const models = await import(pathToFileURL(path.join(tmpDir, 'entry/src/main/ets/model/SignalModels.ts')).href);
  const convertersMod = await import(pathToFileURL(path.join(tmpDir, 'entry/src/main/ets/utils/SignalConverters.ts')).href);
  const reportMod = await import(pathToFileURL(path.join(tmpDir, 'entry/src/main/ets/utils/ReportFormatter.ts')).href);
  const themeMod = await import(pathToFileURL(path.join(tmpDir, 'entry/src/main/ets/theme/FreshTheme.ts')).href);

  const {
    SignalQuality,
    WifiBandFilter,
    GnssConstellation,
    createEmptySimSlot,
    createEmptyWifiState,
    createEmptyLocationState,
    createEmptyDeviceState,
    createDefaultSettings
  } = models;
  const { SignalConverters } = convertersMod;
  const { ReportFormatter } = reportMod;
  const { FreshTheme, LIGHT_PALETTE, DARK_PALETTE, CHANNEL_CURVE_COLORS, CHANNEL_CURVE_COLORS_DARK } = themeMod;

  // =========================================================================
  // Suite 1: Cellular Signal Grading & Carrier Recognition
  // =========================================================================
  suite('Suite 1: Cellular Signal Grading & Carrier Recognition', () => {
    test('RSRP, RSRQ, SINR, and WiFi RSSI grading & boundaries', () => {
      assert.equal(SignalConverters.gradeRsrp(-85), SignalQuality.EXCELLENT);
      assert.equal(SignalConverters.gradeRsrp(-86), SignalQuality.GOOD);
      assert.equal(SignalConverters.gradeRsrp(-100), SignalQuality.GOOD);
      assert.equal(SignalConverters.gradeRsrp(-112), SignalQuality.FAIR);
      assert.equal(SignalConverters.gradeRsrp(-113), SignalQuality.POOR);
      assert.equal(SignalConverters.gradeRsrp(-161), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeRsrp(-29), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeRsrp(null), SignalQuality.UNKNOWN);

      assert.equal(SignalConverters.gradeRsrq(-8), SignalQuality.EXCELLENT);
      assert.equal(SignalConverters.gradeRsrq(-12), SignalQuality.GOOD);
      assert.equal(SignalConverters.gradeRsrq(-16), SignalQuality.FAIR);
      assert.equal(SignalConverters.gradeRsrq(-18), SignalQuality.POOR);
      assert.equal(SignalConverters.gradeRsrq(1), SignalQuality.UNKNOWN);

      assert.equal(SignalConverters.gradeSinr(15), SignalQuality.EXCELLENT);
      assert.equal(SignalConverters.gradeSinr(8), SignalQuality.GOOD);
      assert.equal(SignalConverters.gradeSinr(0), SignalQuality.FAIR);
      assert.equal(SignalConverters.gradeSinr(-5), SignalQuality.POOR);
      assert.equal(SignalConverters.gradeSinr(51), SignalQuality.UNKNOWN);

      assert.equal(SignalConverters.gradeWifiRssi(-55), SignalQuality.EXCELLENT);
      assert.equal(SignalConverters.gradeWifiRssi(-68), SignalQuality.GOOD);
      assert.equal(SignalConverters.gradeWifiRssi(-80), SignalQuality.FAIR);
      assert.equal(SignalConverters.gradeWifiRssi(-85), SignalQuality.POOR);
      assert.equal(SignalConverters.gradeWifiRssi(-127), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeWifiRssi(0), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeWifiRssi(null), SignalQuality.UNKNOWN);
    });

    test('Quality labels, RSRP bars, and carrier brand recognition', () => {
      assert.equal(SignalConverters.qualityLabel(SignalQuality.EXCELLENT), '极佳');
      assert.equal(SignalConverters.qualityLabel(SignalQuality.GOOD), '良好');
      assert.equal(SignalConverters.qualityLabel(SignalQuality.FAIR), '一般');
      assert.equal(SignalConverters.qualityLabel(SignalQuality.POOR), '较差');
      assert.equal(SignalConverters.qualityLabel(SignalQuality.UNKNOWN), '未知');

      assert.equal(SignalConverters.rsrpToBars(null, 3), 3);
      assert.equal(SignalConverters.rsrpToBars(null, 9), 4);
      assert.equal(SignalConverters.rsrpToBars(null, -2), 0);
      assert.equal(SignalConverters.rsrpToBars(-80), 4);
      assert.equal(SignalConverters.rsrpToBars(-95), 3);
      assert.equal(SignalConverters.rsrpToBars(-108), 2);
      assert.equal(SignalConverters.rsrpToBars(-120), 1);
      assert.equal(SignalConverters.rsrpToBars(-130), 0);

      assert.equal(SignalConverters.carrierBrandTag('中国移动', '00'), '移动');
      assert.equal(SignalConverters.carrierBrandTag('CMCC', ''), '移动');
      assert.equal(SignalConverters.carrierBrandTag('中国联通', '01'), '联通');
      assert.equal(SignalConverters.carrierBrandTag('', '11'), '电信');
      assert.equal(SignalConverters.carrierBrandTag('中国广电', '15'), '广电');
      assert.equal(SignalConverters.carrierBrandTag('', '01', '460'), '联通');
      assert.equal(SignalConverters.carrierBrandTag('ForeignCarrier', '01', '440'), 'SIM');
      assert.equal(SignalConverters.carrierBrandTag('ForeignCarrier', '00', '234'), 'SIM');
      assert.equal(SignalConverters.carrierBrandTag('Unknown', '99'), 'SIM');
    });
  });

  // =========================================================================
  // Suite 2: WiFi Channels, IPv4, Grouping & 2.4G Recommender
  // =========================================================================
  suite('Suite 2: WiFi Channels, IPv4, AP Grouping & 2.4G Recommender', () => {
    test('2.4G / 5G / 6G frequency-to-channel and band classification', () => {
      assert.equal(SignalConverters.wifiFrequencyToChannel(null), null);
      assert.equal(SignalConverters.wifiFrequencyToChannel(0), null);
      assert.equal(SignalConverters.wifiFrequencyToChannel(2412), 1);
      assert.equal(SignalConverters.wifiFrequencyToChannel(2437), 6);
      assert.equal(SignalConverters.wifiFrequencyToChannel(2462), 11);
      assert.equal(SignalConverters.wifiFrequencyToChannel(2472), 13);
      assert.equal(SignalConverters.wifiFrequencyToChannel(2484), 14);
      assert.equal(SignalConverters.wifiFrequencyToChannel(5180), 36);
      assert.equal(SignalConverters.wifiFrequencyToChannel(5745), 149);
      assert.equal(SignalConverters.wifiFrequencyToChannel(5785), 157);
      assert.equal(SignalConverters.wifiFrequencyToChannel(5935), 2);
      assert.equal(SignalConverters.wifiFrequencyToChannel(5955), 1);
      assert.equal(SignalConverters.wifiFrequencyToChannel(6115), 33);
      assert.equal(SignalConverters.wifiFrequencyToChannel(3500), null);

      assert.equal(SignalConverters.wifiFrequencyToBand(2437), WifiBandFilter.BAND_24G);
      assert.equal(SignalConverters.wifiFrequencyToBand(5180), WifiBandFilter.BAND_5G);
      assert.equal(SignalConverters.wifiFrequencyToBand(6115), WifiBandFilter.BAND_6G);
      assert.equal(SignalConverters.wifiFrequencyToBand(900), WifiBandFilter.ALL);
    });

    test('intToIpv4 formats standard and edge IPv4 integers', () => {
      assert.equal(SignalConverters.intToIpv4(0), '-');
      assert.equal(SignalConverters.intToIpv4(0xc0a80227), '192.168.2.39');
      assert.equal(SignalConverters.intToIpv4(0x0a000001), '10.0.0.1');
      assert.equal(SignalConverters.intToIpv4(0xffffffff), '255.255.255.255');
    });

    test('recommendBest24GChannels picks least-congested non-overlapping channel', () => {
      assert.deepEqual(SignalConverters.recommendBest24GChannels([]), [1, 6, 11]);
      const mkAp = (ch, rssi, band = WifiBandFilter.BAND_24G) => ({
        ssid: `AP_${ch}`,
        bssid: `aa:bb:cc:dd:ee:${ch.toString().padStart(2, '0')}`,
        rssi,
        frequencyMhz: 2407 + ch * 5,
        channel: ch,
        bandwidthMhz: 20,
        wifiStandard: 6,
        band,
        securityLabel: 'WPA2-PSK'
      });

      // Only 5G APs -> all 2.4G channels free
      assert.deepEqual(SignalConverters.recommendBest24GChannels([mkAp(36, -50, WifiBandFilter.BAND_5G)]), [1, 6, 11]);

      // Heavy traffic on CH 1 and CH 6 -> CH 11 must win
      const rec11 = SignalConverters.recommendBest24GChannels([
        mkAp(1, -45),
        mkAp(1, -50),
        mkAp(6, -48),
        mkAp(6, -52)
      ]);
      assert.equal(rec11[0], 11);

      // Heavy traffic on CH 6 and CH 11 -> CH 1 must win
      const rec1 = SignalConverters.recommendBest24GChannels([
        mkAp(6, -42),
        mkAp(11, -46),
        mkAp(11, -51)
      ]);
      assert.equal(rec1[0], 1);

      // Heavy traffic on CH 1 and CH 11 -> CH 6 must win
      const rec6 = SignalConverters.recommendBest24GChannels([
        mkAp(1, -40),
        mkAp(11, -44)
      ]);
      assert.equal(rec6[0], 6);
    });

    test('groupWifiAccessPoints clusters mesh SSIDs, sorts by RSSI, and handles hidden SSIDs', () => {
      const aps = [
        { ssid: 'MeshNet', bssid: '11:22:33:44:55:02', rssi: -68, frequencyMhz: 5180, channel: 36, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: 'MeshNet', bssid: '11:22:33:44:55:01', rssi: -52, frequencyMhz: 5180, channel: 36, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: '   ', bssid: 'aa:bb:cc:dd:ee:ff', rssi: -45, frequencyMhz: 2462, channel: 11, bandwidthMhz: 20, wifiStandard: 4, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' }
      ];

      const unmasked = SignalConverters.groupWifiAccessPoints(aps, false);
      assert.equal(unmasked.length, 2);
      assert.equal(unmasked[0].ssidKey, '<隐藏网络>');
      assert.equal(unmasked[0].displayName, '<隐藏网络>');
      assert.equal(unmasked[1].ssidKey, 'MeshNet');
      assert.equal(unmasked[1].primaryAp.bssid, '11:22:33:44:55:01');
      assert.equal(unmasked[1].nodes.length, 2);

      const masked = SignalConverters.groupWifiAccessPoints(aps, true);
      assert.equal(masked[0].displayName, '<隐藏网络>');
      assert.equal(masked[1].displayName, 'Mes****t');

      const withNan = SignalConverters.groupWifiAccessPoints([
        { ssid: 'NanMesh', bssid: '22:22:22:22:22:01', rssi: Number.NaN, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'NanMesh', bssid: '22:22:22:22:22:02', rssi: -62, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'ValidAp', bssid: '33:33:33:33:33:01', rssi: -55, frequencyMhz: 5180, channel: 36, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA2' }
      ], false);
      assert.equal(withNan[0].ssidKey, 'ValidAp');
      assert.equal(withNan[1].primaryAp.rssi, -62, 'Finite RSSI must outrank NaN as primaryAp');
      assert.ok(Number.isNaN(withNan[1].nodes[1].rssi), 'NaN RSSI must sort to end of nodes');
    });
  });

  // =========================================================================
  // Suite 3: Privacy Masking, Coordinates, Compass & Time
  // =========================================================================
  suite('Suite 3: Privacy Masking, Coordinates, Compass & DateTime', () => {
    test('maskIfPrivate redacts MAC, IPv4, SSID/TAC and preserves placeholders', () => {
      assert.equal(SignalConverters.maskIfPrivate('192.168.2.39', false), '192.168.2.39');
      assert.equal(SignalConverters.maskIfPrivate('-', true), '-');
      assert.equal(SignalConverters.maskIfPrivate('', true), '');
      assert.equal(SignalConverters.maskIfPrivate('60:a3:e3:0d:7c:ec', true), '60:a3:**:**:ec');
      assert.equal(SignalConverters.maskIfPrivate('192.168.2.39', true), '192.168.*.*');
      assert.equal(SignalConverters.maskIfPrivate('ab', true, 2), '****');
      assert.equal(SignalConverters.maskIfPrivate('GZCYB-5G', true, 3), 'GZC****G');
      assert.equal(SignalConverters.maskIfPrivate('My.Home.WiFi.5G', true, 3), 'My.****G');
      assert.equal(SignalConverters.maskIfPrivate('999.168.1.1', true, 3), '999****1');
      assert.equal(SignalConverters.maskIfPrivate('Cafe, Bar & WiFi', true, 3), 'Caf****i');
      assert.equal(SignalConverters.maskIfPrivate('223.5.5.5, 119.29.29.29', true), '223.5.*.*, 119.29.*.*');
      assert.equal(SignalConverters.maskIfPrivate('2001:0db8:85a3:0000:0000:8a2e:0370:7334', true), '2001:**:**:34');
      assert.equal(SignalConverters.maskIfPrivate('fe80::1a2b:3c4d:5e6f', true), 'fe80:**:**:6f');
    });

    test('maskCoordinate redacts decimals while preserving hemisphere integer part', () => {
      assert.equal(SignalConverters.maskCoordinate(null, false), '-');
      assert.equal(SignalConverters.maskCoordinate(null, true), '-');
      assert.equal(SignalConverters.maskCoordinate(106.748801, false), '106.748801');
      assert.equal(SignalConverters.maskCoordinate(106.748801, true), '106.******');
      assert.equal(SignalConverters.maskCoordinate(-122.419416, true), '-122.******');
    });

    test('bearingToCompass normalizes 0-360, negative angles, and wrap-around', () => {
      assert.equal(SignalConverters.bearingToCompass(null), '-');
      assert.equal(SignalConverters.bearingToCompass(0), '0° 北');
      assert.equal(SignalConverters.bearingToCompass(45), '45° 东北');
      assert.equal(SignalConverters.bearingToCompass(90), '90° 东');
      assert.equal(SignalConverters.bearingToCompass(180), '180° 南');
      assert.equal(SignalConverters.bearingToCompass(270), '270° 西');
      assert.equal(SignalConverters.bearingToCompass(359), '359° 北');
      assert.equal(SignalConverters.bearingToCompass(359.9), '0° 北');
      assert.equal(SignalConverters.bearingToCompass(-90), '270° 西');
      assert.equal(SignalConverters.bearingToCompass(450), '90° 东');
    });

    test('formatTimeHms & formatDateTime produce zero-padded timestamps', () => {
      const ts = new Date(2026, 11, 18, 9, 5, 7).getTime();
      assert.equal(SignalConverters.formatTimeHms(ts), '09:05:07');
      assert.equal(SignalConverters.formatDateTime(ts), '2026-12-18 09:05:07');
      assert.equal(SignalConverters.formatTimeHms(Number.NaN), '-');
      assert.equal(SignalConverters.formatDateTime(Number.POSITIVE_INFINITY), '-');
    });
  });

  // =========================================================================
  // Suite 4: Model Default Factories & Production No-Demo Enforcement
  // =========================================================================
  suite('Suite 4: SignalModels Default Factories & Clean Production State', () => {
    test('Empty state factories return safe, non-mock production defaults', () => {
      const slot = createEmptySimSlot(0);
      assert.equal(slot.hasSim, false);
      assert.equal(slot.carrierName, '未插卡');
      assert.equal(slot.history.length, 0);
      assert.equal(slot.neighborCells.length, 0);

      const wifi = createEmptyWifiState();
      assert.equal(wifi.wifiEnabled, false);
      assert.equal(wifi.connected.isConnected, false);
      assert.equal(wifi.scanResults.length, 0);

      const loc = createEmptyLocationState();
      assert.equal(loc.coordinateType, 'WGS-84');
      assert.equal(loc.latitude, null);
      assert.equal(loc.longitude, null);
      assert.equal(loc.satellites.length, 0);

      const dev = createEmptyDeviceState();
      assert.equal(dev.hardware.storageTotalGb, 0);
      assert.equal(dev.hardware.brand, '-');

      const settings = createDefaultSettings();
      assert.equal(settings.refreshIntervalSec, 2);
      assert.equal(settings.darkMode, false);
      assert.equal(settings.privacyMaskEnabled, false);
      assert.equal(settings.isFrozen, false);
      assert.equal(settings.keepScreenOn, false);
      assert.equal('demoMode' in settings, false, 'Production AppSettings must not include demoMode');
    });

    test('Production app source contains zero DemoDataProvider or mock data files', () => {
      assert.equal(
        fs.existsSync(path.join(REPO_ROOT, 'entry/src/main/ets/utils/DemoDataProvider.ets')),
        false,
        'DemoDataProvider.ets must be removed for AppGallery production release'
      );
    });
  });

  // =========================================================================
  // Suite 5: Offline Diagnostic Report Formatter & Privacy Redaction
  // =========================================================================
  suite('Suite 5: Offline ReportFormatter & Privacy Redaction', () => {
    const buildTestSnapshot = () => {
      const slot1 = createEmptySimSlot(0);
      slot1.hasSim = true;
      slot1.carrierName = '中国移动';
      slot1.mcc = '460';
      slot1.mnc = '00';
      slot1.regStateLabel = '正常服务';
      slot1.servingCell = {
        ...slot1.servingCell,
        dataNetworkType: '5G NR',
        cellType: '5G NR SA',
        band: 'N41',
        arfcn: 504990,
        pci: 318,
        tac: 28419,
        rsrp: -90,
        rsrq: -10,
        sinr: 12.5
      };
      slot1.neighborCells = [
        { cellType: 'NR', band: 'N28', arfcn: 154570, pci: 89, rssi: null, rsrp: -97, rsrq: -12 }
      ];
      const slot2 = createEmptySimSlot(1);

      const wifi = createEmptyWifiState();
      wifi.wifiEnabled = true;
      wifi.connected = {
        ...wifi.connected,
        isConnected: true,
        ssid: 'Office-5G',
        bssid: '60:a3:e3:0d:7c:ec',
        rssi: -58,
        linkSpeedMbps: 866,
        frequencyMhz: 5180,
        channel: 36,
        bandwidthMhz: 80,
        wifiStandard: 6,
        wifiStandardName: '802.11AX (Wi-Fi 6)',
        securityType: 'WPA2-PSK',
        ipv4Address: '192.168.2.39',
        ipv6Address: 'fe80::1a2b:3c4d:5e6f',
        gatewayIp: '192.168.2.1',
        dnsServers: '192.168.2.1',
        subnetMask: '255.255.255.0'
      };
      wifi.scanResults = [
        {
          ssid: 'Office-5G',
          bssid: '60:a3:e3:0d:7c:ec',
          rssi: -58,
          frequencyMhz: 5180,
          channel: 36,
          bandwidthMhz: 80,
          wifiStandard: 6,
          band: WifiBandFilter.BAND_5G,
          securityLabel: 'WPA2-PSK'
        },
        {
          ssid: 'Legacy-AP',
          bssid: '60:a3:e3:0d:7c:ed',
          rssi: -70,
          frequencyMhz: 2412,
          channel: 1,
          bandwidthMhz: 20,
          wifiStandard: 0,
          band: WifiBandFilter.BAND_24G,
          securityLabel: 'WPA2-PSK'
        }
      ];

      const loc = createEmptyLocationState();
      loc.longitude = 106.748801;
      loc.latitude = 26.621604;
      loc.accuracyMeters = 4.5;
      loc.altitudeMeters = 1084.2;
      loc.bearingDeg = 346;
      loc.satellites = [
        { svid: 1, constellation: GnssConstellation.GPS, azimuthDeg: 140, elevationDeg: 48, cn0DbHz: 36, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
        { svid: 6, constellation: GnssConstellation.BEIDOU, azimuthDeg: 78, elevationDeg: 64, cn0DbHz: 42, carrierFrequencyMhz: 1561.1, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
        { svid: 14, constellation: GnssConstellation.GLONASS, azimuthDeg: 300, elevationDeg: 20, cn0DbHz: 25, carrierFrequencyMhz: 1602.0, hasAlmanac: true, hasEphemeris: false, usedInFix: false }
      ];

      const dev = createEmptyDeviceState();
      dev.hardware.brand = 'HUAWEI';
      dev.hardware.marketName = 'HUAWEI Mate 90 Pro';
      dev.hardware.model = 'MTL-AL00';
      dev.hardware.storageUsedGb = 128.5;
      dev.hardware.storageTotalGb = 512.0;
      dev.battery.status = '未充电';
      dev.battery.health = '良好';
      dev.battery.levelPercent = 82;
      dev.battery.voltageVolts = 4.05;
      dev.battery.temperatureCelsius = 28.0;
      dev.battery.nowCurrentMa = '-320 mA';
      dev.system.distributionOSVersion = '6.0.0';
      dev.system.sdkApiVersion = 20;
      dev.system.securityPatchTag = '2026-12-01';
      dev.system.bootloaderVersion = 'BL-1.2';
      dev.system.buildType = 'user';

      return { slots: [slot1, slot2], wifi, loc, dev };
    };

    test('Full report contains all 4 diagnostic sections and offline collection label', () => {
      const snap = buildTestSnapshot();
      const settings = { ...createDefaultSettings(), privacyMaskEnabled: false };

      const txt = ReportFormatter.buildFullTextReport(snap.slots, snap.wifi, snap.loc, snap.dev, settings, 1766048400000);
      assert.ok(txt.includes('数据模式: 本机硬件实时采集（纯离线）'));
      assert.ok(txt.includes('【一、蜂窝移动网络信号】'));
      assert.ok(txt.includes('【二、WiFi 无线信号】'));
      assert.ok(txt.includes('【三、位置与 GNSS 卫星】'));
      assert.ok(txt.includes('【四、设备与系统信息】'));
      assert.ok(txt.includes('中国移动'));
      assert.ok(txt.includes('Office-5G'));
      assert.ok(txt.includes('192.168.2.39'));
      assert.ok(txt.includes('fe80::1a2b:3c4d:5e6f'));
      assert.ok(txt.includes('60:a3:e3:0d:7c:ec'));
      assert.ok(txt.includes('估算距离: ≈'));
      assert.ok(txt.includes('定位模式: - | TTFF: - | HDOP/PDOP/VDOP: -/-/-'));
      assert.ok(txt.includes('RSSI=-'));
      assert.ok(!txt.includes('WiFi 0'), 'Unknown WiFi standard must format as 802.11, not WiFi 0');
      assert.ok(txt.includes('802.11)'));
      assert.ok(txt.includes('速度: -'));
      assert.ok(txt.includes('电流: -320 mA'));
      assert.ok(txt.includes('安全补丁: 2026-12-01'));
      assert.ok(txt.includes('Bootloader: BL-1.2'));
      assert.ok(txt.includes('构建类型: user'));
      assert.ok(txt.includes('参与定位 2 / 可见 3'));

      snap.loc.fixModeLabel = '3D 定位';
      snap.loc.ttffMs = 2400;
      snap.loc.hdop = 1.2;
      snap.loc.pdop = 2.1;
      snap.loc.vdop = 1.7;
      const gnssTxt = ReportFormatter.buildFullTextReport(snap.slots, snap.wifi, snap.loc, snap.dev, settings, 1766048400000);
      assert.ok(gnssTxt.includes('定位模式: 3D 定位 | TTFF: 2.4 s | HDOP/PDOP/VDOP: 1.2/2.1/1.7'));
    });

    test('Privacy mask redacts IP, gateway, BSSID, TAC, SSID, and coordinates in exported report', () => {
      const snap = buildTestSnapshot();
      const settings = { ...createDefaultSettings(), privacyMaskEnabled: true };

      const txt = ReportFormatter.buildFullTextReport(snap.slots, snap.wifi, snap.loc, snap.dev, settings, 1766048400000);
      assert.ok(txt.includes('已开启（敏感信息已脱敏）'));
      assert.ok(!txt.includes('192.168.2.39'), 'Raw IPv4 must be redacted');
      assert.ok(!txt.includes('fe80::1a2b:3c4d:5e6f'), 'Raw IPv6 must be redacted');
      assert.ok(!txt.includes('192.168.2.1'), 'Raw gateway/DNS must be redacted');
      assert.ok(!txt.includes('60:a3:e3:0d:7c:ec'), 'Raw BSSID must be redacted');
      assert.ok(!txt.includes('28419'), 'Raw TAC must be redacted');
      assert.ok(!txt.includes('MCC=460'), 'Raw MCC must be redacted when privacy mask is on');
      assert.ok(!txt.includes('MNC=00'), 'Raw MNC must be redacted when privacy mask is on');
      assert.ok(!txt.includes('106.748'), 'Raw longitude decimals must be redacted');
      assert.ok(!txt.includes('26.621'), 'Raw latitude decimals must be redacted');
      assert.ok(txt.includes('192.168.*.*'));
      assert.ok(txt.includes('60:a3:**:**:ec'));
      assert.ok(txt.includes('106.******'));

      const zeroVoltSnap = buildTestSnapshot();
      zeroVoltSnap.dev.battery.voltageVolts = 0;
      const zeroVoltTxt = ReportFormatter.buildFullTextReport(
        zeroVoltSnap.slots, zeroVoltSnap.wifi, zeroVoltSnap.loc, zeroVoltSnap.dev, settings, 1766048400000
      );
      assert.ok(!zeroVoltTxt.includes('0.00 V'), 'Unavailable battery voltage must format as -, not 0.00 V');
      assert.ok(zeroVoltTxt.includes(', -, 28.0 °C'));
    });

    test('Empty state report and buildFileName work cleanly without throwing', () => {
      const txt = ReportFormatter.buildFullTextReport(
        [createEmptySimSlot(0), createEmptySimSlot(1)],
        createEmptyWifiState(),
        createEmptyLocationState(),
        createEmptyDeviceState(),
        createDefaultSettings(),
        1766048400000
      );
      assert.ok(txt.includes('未检测到 SIM 卡'));
      assert.ok(txt.includes('当前未连接 WiFi'));
      assert.ok(txt.includes('参与定位 0 / 可见 0'));
      assert.ok(txt.includes('存储: -'));
      assert.ok(txt.includes('电池: 待采集'));
      assert.ok(txt.includes('(API -)'));

      const fn = ReportFormatter.buildFileName(new Date(2026, 11, 18, 14, 30, 5).getTime());
      assert.match(fn, /^SignalClear_20261218_143005\.txt$/);
    });
  });

  // =========================================================================
  // Suite 6: Theme Palettes & Visual Helpers
  // =========================================================================
  suite('Suite 6: FreshTheme Palettes & Color Helpers', () => {
    test('Light & dark palettes have valid hex colors and distinct modes', () => {
      assert.equal(FreshTheme.palette(false), LIGHT_PALETTE);
      assert.equal(FreshTheme.palette(true), DARK_PALETTE);
      assert.equal(LIGHT_PALETTE.isDark, false);
      assert.equal(DARK_PALETTE.isDark, true);
      assert.ok(CHANNEL_CURVE_COLORS.length >= 8);

      const hexRe = /^#[0-9A-Fa-f]{6}$/;
      for (const pal of [LIGHT_PALETTE, DARK_PALETTE]) {
        for (const [k, v] of Object.entries(pal)) {
          if (k === 'isDark') continue;
          assert.match(String(v), hexRe, `Invalid hex color ${k}=${v}`);
        }
      }
    });

    test('qualityFg, qualityBg, constellationColor, and hexToRgba behave consistently', () => {
      for (const dark of [false, true]) {
        const pal = FreshTheme.palette(dark);
        for (const q of Object.values(SignalQuality)) {
          assert.match(FreshTheme.qualityFg(pal, q), /^#[0-9A-Fa-f]{6}$/);
          assert.match(FreshTheme.qualityBg(pal, q), /^#[0-9A-Fa-f]{6}$/);
        }
        const constColors = new Set([
          FreshTheme.constellationColor(pal, GnssConstellation.GPS),
          FreshTheme.constellationColor(pal, GnssConstellation.BEIDOU),
          FreshTheme.constellationColor(pal, GnssConstellation.GLONASS),
          FreshTheme.constellationColor(pal, GnssConstellation.GALILEO),
          FreshTheme.constellationColor(pal, GnssConstellation.QZSS)
        ]);
        assert.equal(constColors.size, 5, 'All 5 major GNSS constellations should have distinct colors');
      }

      assert.equal(FreshTheme.hexToRgba('#0B7A70', 0.25), 'rgba(11, 122, 112, 0.25)');
      assert.equal(FreshTheme.hexToRgba('invalid', 0.5), 'rgba(11, 122, 112, 0.5)');
      assert.equal(FreshTheme.hexToRgba('#GGGGGG', 0.5), 'rgba(11, 122, 112, 0.5)');
      assert.equal(FreshTheme.hexToRgba('#0B7A70', -0.5), 'rgba(11, 122, 112, 0)');
      assert.equal(FreshTheme.hexToRgba('#0B7A70', 2), 'rgba(11, 122, 112, 1)');
      assert.equal(FreshTheme.hexToRgba('#0B7A70', Number.NaN), 'rgba(11, 122, 112, 1)');
      assert.ok(CHANNEL_CURVE_COLORS_DARK.length >= 8);
      assert.equal(FreshTheme.channelColors(false), CHANNEL_CURVE_COLORS);
      assert.equal(FreshTheme.channelColors(true), CHANNEL_CURVE_COLORS_DARK);
      for (const c of CHANNEL_CURVE_COLORS_DARK) {
        assert.match(String(c), /^#[0-9A-Fa-f]{6}$/);
      }

      // WCAG AA (>= 4.5:1) contrast gate for key text, status, channel labels, carrier badges & skyplot pairs
      const relLum = (hex) => {
        const clean = hex.replace('#', '');
        const vals = [0, 2, 4].map((i) => {
          const v = parseInt(clean.slice(i, i + 2), 16) / 255;
          return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        });
        return 0.2126 * vals[0] + 0.7152 * vals[1] + 0.0722 * vals[2];
      };
      const contrast = (a, b) => {
        const la = relLum(a);
        const lb = relLum(b);
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
      };
      for (const pal of [LIGHT_PALETTE, DARK_PALETTE]) {
        assert.ok(contrast(pal.textPrimary, pal.card) >= 4.5, 'textPrimary/card contrast');
        assert.ok(contrast(pal.textSecondary, pal.card) >= 4.5, 'textSecondary/card contrast');
        assert.ok(contrast(pal.textMuted, pal.card) >= 4.5, 'textMuted/card contrast');
        assert.ok(contrast(pal.textMuted, pal.subtleTile) >= 4.5, 'textMuted/subtleTile contrast');
        assert.ok(contrast(pal.primary, pal.card) >= 4.5, 'primary/card contrast');
        assert.ok(contrast(pal.primary, pal.primarySoft) >= 4.5, 'primary/primarySoft contrast');
        assert.ok(contrast(pal.onPrimary, pal.primary) >= 4.5, 'onPrimary/primary contrast');
        assert.ok(contrast(pal.secondary, pal.secondarySoft) >= 4.5, 'secondary/secondarySoft contrast');
        assert.ok(contrast(pal.excellent, pal.excellentBg) >= 4.5, 'excellent/excellentBg contrast');
        assert.ok(contrast(pal.good, pal.goodBg) >= 4.5, 'good/goodBg contrast');
        assert.ok(contrast(pal.fair, pal.fairBg) >= 4.5, 'fair/fairBg contrast');
        assert.ok(contrast(pal.poor, pal.poorBg) >= 4.5, 'poor/poorBg contrast');
        const dotInk = pal.isDark ? '#0B1517' : '#FFFFFF';
        for (const c of [GnssConstellation.GPS, GnssConstellation.BEIDOU, GnssConstellation.GLONASS, GnssConstellation.GALILEO, GnssConstellation.QZSS]) {
          assert.ok(contrast(dotInk, FreshTheme.constellationColor(pal, c)) >= 4.5, `skyplot ${c} contrast (dark=${pal.isDark})`);
          assert.ok(contrast(FreshTheme.constellationColor(pal, c), pal.card) >= 4.5, `constellation label ${c}/card contrast (dark=${pal.isDark})`);
        }
        assert.ok(contrast(pal.onPrimary, pal.excellent) >= 4.5, 'rating badge excellent contrast');
        assert.ok(contrast(pal.onPrimary, pal.fair) >= 4.5, 'rating badge fair contrast');
        assert.ok(contrast(pal.onPrimary, pal.poor) >= 4.5, 'rating badge poor contrast');
        assert.ok(contrast(pal.textSecondary, pal.subtleTile) >= 4.5, 'textSecondary/subtleTile contrast');
        for (const chHex of FreshTheme.channelColors(pal.isDark)) {
          assert.ok(contrast(chHex, pal.card) >= 4.5, `channel label ${chHex}/card contrast (dark=${pal.isDark})`);
        }
      }
      for (const [fg, bg] of [['#0369A1', '#E0F2FE'], ['#BE123C', '#FFF1F2'], ['#1D4ED8', '#EFF6FF'], ['#047857', '#ECFDF5']]) {
        assert.ok(contrast(fg, bg) >= 4.5, `carrier badge ${fg}/${bg} contrast`);
      }
      assert.ok(contrast('#0B7A70', '#FFFFFF') >= 4.5 && contrast('#527073', '#FFFFFF') >= 4.5, 'privacy_policy.html light AA contrast');

      // SignalConverters NaN / Infinity / multi-IP / colon-SSID guards
      assert.equal(SignalConverters.gradeRsrp(Number.NaN), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeRsrq(Number.NaN), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeSinr(Number.POSITIVE_INFINITY), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.gradeWifiRssi(Number.NaN), SignalQuality.UNKNOWN);
      assert.equal(SignalConverters.rsrpToBars(Number.NaN, Number.NaN), 0);
      assert.equal(SignalConverters.bearingToCompass(Number.NaN), '-');
      assert.equal(SignalConverters.maskCoordinate(Number.NaN, true), '-');
      assert.equal(SignalConverters.wifiFrequencyToChannel(Number.NaN), null);
      assert.equal(SignalConverters.wifiFrequencyToBand(Number.NaN), WifiBandFilter.ALL);
      assert.equal(SignalConverters.intToIpv4(Number.NaN), '-');
      assert.equal(SignalConverters.maskIfPrivate('192.168.1.1, 8.8.8.8', true), '192.168.*.*, 8.8.*.*');
      assert.equal(SignalConverters.maskIfPrivate('Room:301_HomeWifi', true, 3), 'Roo****i');
    });

    test('Offline analysis helpers: series stats, FSPL distance, channel rating, AP filter, GNSS bands, NMEA DOP & TTFF', () => {
      // summarizeSeries
      assert.equal(SignalConverters.summarizeSeries([]), null);
      assert.equal(SignalConverters.summarizeSeries([Number.NaN, Number.POSITIVE_INFINITY]), null);
      const stats = SignalConverters.summarizeSeries([-95, Number.NaN, -85, -90]);
      assert.equal(stats.min, -95);
      assert.equal(stats.avg, -90);
      assert.equal(stats.max, -85);

      // FSPL estimated distance
      assert.equal(SignalConverters.estimateWifiDistanceMeters(null, 5180), null);
      assert.equal(SignalConverters.estimateWifiDistanceMeters(-127, 2412), null);
      assert.equal(SignalConverters.estimateWifiDistanceMeters(0, 2412), null);
      assert.equal(SignalConverters.estimateWifiDistanceMeters(-50, 0), null);
      const d5g = SignalConverters.estimateWifiDistanceMeters(-58, 5180);
      assert.ok(d5g > 2.5 && d5g < 5.0, `Expected ~3.6m at -58dBm/5180MHz, got ${d5g}`);
      assert.equal(SignalConverters.formatEstimatedDistance(null), '-');
      assert.equal(SignalConverters.formatEstimatedDistance(0.5), '< 1m');
      assert.equal(SignalConverters.formatEstimatedDistance(3.24), '≈ 3.2m');
      assert.equal(SignalConverters.formatEstimatedDistance(24.7), '≈ 25m');
      assert.equal(SignalConverters.formatEstimatedDistance(150), '> 100m');

      // rateWifiChannels across ALL / 2.4G / 5G / 6G
      const sampleAps = [
        { ssid: 'Home-24', bssid: '11:11:11:11:11:01', rssi: -45, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'Neighbor-24', bssid: '11:11:11:11:11:02', rssi: -52, frequencyMhz: 2437, channel: 6, bandwidthMhz: 20, wifiStandard: 4, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'Office-5G', bssid: '22:22:22:22:22:01', rssi: -55, frequencyMhz: 5180, channel: 36, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: 'Lab-6G', bssid: '33:33:33:33:33:01', rssi: -60, frequencyMhz: 5955, channel: 1, bandwidthMhz: 160, wifiStandard: 7, band: WifiBandFilter.BAND_6G, securityLabel: 'WPA3' }
      ];
      const r24 = SignalConverters.rateWifiChannels(sampleAps, WifiBandFilter.ALL);
      assert.deepEqual(r24.map((x) => x.channel), [1, 6, 11]);
      assert.equal(r24[2].recommended, true, 'CH 11 must win on 2.4G when CH 1 & 6 are busy');
      assert.ok(r24[2].score > r24[0].score && r24[0].score >= 5 && r24[2].score <= 100);
      const r5 = SignalConverters.rateWifiChannels(sampleAps, WifiBandFilter.BAND_5G);
      assert.deepEqual(r5.map((x) => x.channel), [36, 44, 149, 157]);
      assert.ok(r5[0].score < r5[2].score && r5[2].recommended === true);
      const r6 = SignalConverters.rateWifiChannels(sampleAps, WifiBandFilter.BAND_6G);
      assert.deepEqual(r6.map((x) => x.channel), [1, 33, 65, 97]);
      assert.ok(r6[0].score < r6[1].score);
      assert.ok(r6.filter((x) => x.recommended).length <= 2, 'Tie recommendations cap at 2');

      // filterWifiAccessPoints (band, SSID, BSSID, ch36, exact channel, empty)
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.BAND_5G, '').length, 1);
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.ALL, 'office').length, 1);
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.ALL, '33:33').length, 1);
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.ALL, 'ch36').length, 1);
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.ALL, '36').length, 1);
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.BAND_24G, 'ch36').length, 0);
      assert.equal(SignalConverters.filterWifiAccessPoints(sampleAps, WifiBandFilter.ALL, 'nope').length, 0);

      // gnssBandLabel (incl. B2b/E5b vs G3 disambiguation!)
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GPS, null), '');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GPS, 1575.42), 'L1');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GPS, 1227.6), 'L2');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GPS, 1176.45), 'L5');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.BEIDOU, 1561.098), 'B1I');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.BEIDOU, 1575.42), 'B1C');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.BEIDOU, 1176.45), 'B2a');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.BEIDOU, 1207.14), 'B2b');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GALILEO, 1575.42), 'E1');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GALILEO, 1176.45), 'E5a');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GALILEO, 1207.14), 'E5b');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GLONASS, 1602.0), 'G1');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GLONASS, 1246.0), 'G2');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GLONASS, 1202.025), 'G3');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.QZSS, 1575.42), 'L1');
      assert.equal(SignalConverters.gnssBandLabel(GnssConstellation.GPS, 900.0), '');

      // verifyNmeaChecksum & parseNmeaFixInfo
      const nmeaSign = (body) => {
        let x = 0;
        for (let i = 1; i < body.length; i++) x ^= body.charCodeAt(i);
        return `${body}*${x.toString(16).toUpperCase().padStart(2, '0')}`;
      };
      const validGsa3d = nmeaSign('$GNGSA,A,3,01,06,11,,,,,,,,,,2.1,1.2,1.7,1');
      const validGsa2d = nmeaSign('$GPGSA,A,2,01,06,,,,,,,,,,,3.4,2.8,1.9');
      const validGsaNoFix = nmeaSign('$GPGSA,A,1,,,,,,,,,,,,,99.99,99.99,99.99');
      const validGga = nmeaSign('$GNGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,');
      assert.equal(SignalConverters.verifyNmeaChecksum(validGsa3d), true);
      assert.equal(SignalConverters.verifyNmeaChecksum(validGsa3d.slice(0, -1) + 'Z'), false);
      assert.equal(SignalConverters.verifyNmeaChecksum('$GNGGA,123'), true);
      assert.equal(SignalConverters.verifyNmeaChecksum('BADDATA'), false);
      assert.deepEqual(SignalConverters.parseNmeaFixInfo(validGsa3d), { fixModeLabel: '3D 定位', pdop: 2.1, hdop: 1.2, vdop: 1.7 });
      assert.deepEqual(SignalConverters.parseNmeaFixInfo(validGsa2d), { fixModeLabel: '2D 定位', pdop: 3.4, hdop: 2.8, vdop: 1.9 });
      assert.deepEqual(SignalConverters.parseNmeaFixInfo(validGsaNoFix), { fixModeLabel: '无定位', pdop: null, hdop: null, vdop: null });
      assert.deepEqual(SignalConverters.parseNmeaFixInfo(validGga), { fixModeLabel: '-', hdop: 0.9, pdop: null, vdop: null });
      assert.equal(SignalConverters.parseNmeaFixInfo(`${validGsa3d.slice(0, -2)}00`), null);

      // formatTtff
      assert.equal(SignalConverters.formatTtff(null), '-');
      assert.equal(SignalConverters.formatTtff(-10), '-');
      assert.equal(SignalConverters.formatTtff(Number.NaN), '-');
      assert.equal(SignalConverters.formatTtff(450), '450 ms');
      assert.equal(SignalConverters.formatTtff(1250), '1.3 s');
    });
  });

  // =========================================================================
  // Suite 7: HarmonyOS Project, Strict ArkTS & AppGallery Compliance Gate
  // =========================================================================
  suite('Suite 7: HarmonyOS Manifest, Assets, Strict ArkTS & AppGallery Gate', () => {
    test('All JSON and JSON5 config/resource files parse without syntax errors', () => {
      const jsonFiles = walkFiles(REPO_ROOT, (f) => f.endsWith('.json') || f.endsWith('.json5'));
      assert.ok(jsonFiles.length >= 16, `Expected >=16 JSON/JSON5 files, found ${jsonFiles.length}`);
      for (const f of jsonFiles) {
        const raw = fs.readFileSync(f, 'utf8');
        parseJson5Loose(raw);
      }
    });

    test('SDK config, stageMode, release obfuscation safety & zero third-party dependencies', () => {
      const rootBuild = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'build-profile.json5'), 'utf8'));
      const product = rootBuild.app.products[0];
      assert.equal(product.runtimeOS, 'HarmonyOS');
      assert.ok(product.compatibleSdkVersion, 'compatibleSdkVersion must be set');
      assert.ok(product.targetSdkVersion, 'targetSdkVersion must be set');
      const parseApi = (s) => Number((s.match(/\((\d+)\)/) || [])[1] || 0);
      assert.ok(parseApi(product.compatibleSdkVersion) <= parseApi(product.targetSdkVersion));
      assert.ok(rootBuild.app.buildModeSet.some((m) => m.name === 'release'));

      const entryBuild = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'entry/build-profile.json5'), 'utf8'));
      assert.equal(entryBuild.apiType, 'stageMode');
      const relOpt = entryBuild.buildOptionSet.find((b) => b.name === 'release');
      assert.ok(relOpt, 'release buildOptionSet must exist');
      assert.equal(relOpt.arkOptions.obfuscation.ruleOptions.enable, false);

      const rootPkg = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'oh-package.json5'), 'utf8'));
      const entryPkg = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'entry/oh-package.json5'), 'utf8'));
      assert.equal(Object.keys(rootPkg.dependencies || {}).length, 0, 'Root oh-package must have zero runtime dependencies');
      assert.equal(Object.keys(entryPkg.dependencies || {}).length, 0, 'Entry oh-package must have zero runtime dependencies');
    });

    test('Pure offline manifest compliance: zero INTERNET permission, phone-only scope, valid permission reasons', () => {
      const mod = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/module.json5'), 'utf8')).module;
      const permNames = (mod.requestPermissions || []).map((p) => p.name);
      assert.ok(!permNames.includes('ohos.permission.INTERNET'), 'HARD RULE: INTERNET permission must NOT be declared');
      assert.ok(!permNames.includes('ohos.permission.GET_WIFI_LOCAL_MAC'), 'Restricted system permission must NOT be declared');
      assert.deepEqual(mod.deviceTypes, ['phone']);

      for (const perm of mod.requestPermissions) {
        if (perm.name.includes('LOCATION')) {
          assert.ok(perm.reason && perm.reason.startsWith('$string:'), `${perm.name} must declare $string reason`);
          assert.ok(perm.usedScene && perm.usedScene.when === 'inuse', `${perm.name} must declare usedScene.when='inuse'`);
        }
      }
    });

    test('All $string, $color, $media, and $profile resource references resolve cleanly', () => {
      const appCfg = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'AppScope/app.json5'), 'utf8')).app;
      assert.match(appCfg.bundleName, /^[a-zA-Z][a-zA-Z0-9_]*(\.[a-zA-Z][a-zA-Z0-9_]*){2,}$/);
      assert.ok(appCfg.versionCode >= 1000000);
      assert.match(appCfg.versionName, /^\d+\.\d+\.\d+$/);

      const loadNames = (relJson, key) => {
        const obj = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, relJson), 'utf8'));
        return new Set((obj[key] || []).map((x) => x.name));
      };
      const appStrings = loadNames('AppScope/resources/base/element/string.json', 'string');
      const appStringsZh = loadNames('AppScope/resources/zh_CN/element/string.json', 'string');
      const appStringsEn = loadNames('AppScope/resources/en_US/element/string.json', 'string');
      const entryStrings = loadNames('entry/src/main/resources/base/element/string.json', 'string');
      const entryColors = loadNames('entry/src/main/resources/base/element/color.json', 'color');
      const listMedia = (relDir) =>
        new Set(fs.readdirSync(path.join(REPO_ROOT, relDir)).map((f) => f.replace(/\.[^.]+$/, '')));
      const appMedia = listMedia('AppScope/resources/base/media');
      const entryMedia = listMedia('entry/src/main/resources/base/media');

      assert.ok(appStrings.has(appCfg.label.replace('$string:', '')));
      assert.ok(appStringsZh.has(appCfg.label.replace('$string:', '')), 'AppScope zh_CN string.json must define app_name');
      assert.ok(appStringsEn.has(appCfg.label.replace('$string:', '')), 'AppScope en_US string.json must define app_name');
      assert.ok(appMedia.has(appCfg.icon.replace('$media:', '')));

      const mod = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/module.json5'), 'utf8')).module;
      const checkString = (ref) => assert.ok(entryStrings.has(ref.replace('$string:', '')), `Missing entry string: ${ref}`);
      checkString(mod.description);
      for (const p of mod.requestPermissions) {
        if (p.reason) checkString(p.reason);
      }
      const ability = mod.abilities[0];
      checkString(ability.description);
      checkString(ability.label);
      assert.ok(entryMedia.has(ability.icon.replace('$media:', '')));
      assert.ok(entryMedia.has(ability.startWindowIcon.replace('$media:', '')));
      assert.ok(entryColors.has(ability.startWindowBackground.replace('$color:', '')));
      assert.ok(fs.existsSync(path.join(REPO_ROOT, `entry/src/main/resources/base/profile/${mod.pages.replace('$profile:', '')}.json`)));
    });

    test('Release PNG icons match AppGallery 1024x1024 layered and 512x512 opaque store specs', () => {
      for (const rel of ['AppScope/resources/base/media/background.png', 'entry/src/main/resources/base/media/background.png']) {
        const info = inspectPng(path.join(REPO_ROOT, rel));
        assert.equal(info.width, 1024, `${rel} width`);
        assert.equal(info.height, 1024, `${rel} height`);
        assert.equal(info.minAlpha, 255, `${rel} must be fully opaque across all pixels`);
        assert.equal(info.maxAlpha, 255, `${rel} must be fully opaque across all pixels`);
      }
      for (const rel of ['AppScope/resources/base/media/foreground.png', 'entry/src/main/resources/base/media/foreground.png']) {
        const info = inspectPng(path.join(REPO_ROOT, rel));
        assert.equal(info.width, 1024, `${rel} width`);
        assert.equal(info.height, 1024, `${rel} height`);
        assert.equal(info.cornerAlpha, 0, `${rel} must have transparent background`);
        assert.equal(info.minAlpha, 0, `${rel} must contain transparent pixels`);
        assert.equal(info.maxAlpha, 255, `${rel} must contain opaque artwork pixels`);
      }
      const startIcon = inspectPng(path.join(REPO_ROOT, 'entry/src/main/resources/base/media/startIcon.png'));
      assert.equal(startIcon.width, 512);
      assert.equal(startIcon.height, 512);
      assert.equal(startIcon.minAlpha, 0, 'startIcon.png must have transparent background');
      assert.equal(startIcon.maxAlpha, 255, 'startIcon.png must have opaque artwork');

      const storeIcon1024 = inspectPng(path.join(REPO_ROOT, 'store_assets/app_icon_1024.png'));
      assert.equal(storeIcon1024.width, 1024);
      assert.equal(storeIcon1024.height, 1024);
      assert.equal(storeIcon1024.minAlpha, 255, 'AppGallery 1024px store icon must be full-bleed opaque square');
      assert.equal(storeIcon1024.maxAlpha, 255, 'AppGallery 1024px store icon must be full-bleed opaque square');

      const storeIcon512 = inspectPng(path.join(REPO_ROOT, 'store_assets/app_icon_512.png'));
      assert.equal(storeIcon512.width, 512);
      assert.equal(storeIcon512.height, 512);
      assert.equal(storeIcon512.minAlpha, 255, 'AppGallery 512px store icon must be full-bleed opaque square');
      assert.equal(storeIcon512.maxAlpha, 255, 'AppGallery 512px store icon must be full-bleed opaque square');
    });

    test('AppGallery first-launch privacy consent gate, release docs & .gitignore key protection', () => {
      const indexSrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
      assert.ok(indexSrc.includes("PersistentStorage.persistProp<boolean>('pref_privacyAccepted', false)"));
      assert.ok(indexSrc.includes('PrivacyPolicyOverlay()'));
      assert.ok(indexSrc.includes('declinePrivacyAndExit()'));
      assert.ok(indexSrc.includes('terminateSelf()'));
      assert.ok(indexSrc.includes('onBackPress(): boolean'));
      assert.ok(indexSrc.includes('if (!this.privacyAccepted || this.isSampling)'));

      const privacyMd = fs.readFileSync(path.join(REPO_ROOT, 'docs/PRIVACY_POLICY.md'), 'utf8');
      const privacyHtml = fs.readFileSync(path.join(REPO_ROOT, 'docs/privacy_policy.html'), 'utf8');
      const guideMd = fs.readFileSync(path.join(REPO_ROOT, 'docs/RELEASE_AND_APPGALLERY_GUIDE.md'), 'utf8');
      assert.ok(privacyMd.includes('ohos.permission.INTERNET'));
      assert.ok(privacyHtml.includes('<!DOCTYPE html>') && privacyHtml.includes('ohos.permission.INTERNET'));
      assert.ok(guideMd.includes('Build APP(s)') && guideMd.includes('store_assets/app_icon_1024.png'));

      const gitignore = fs.readFileSync(path.join(REPO_ROOT, '.gitignore'), 'utf8');
      for (const pat of ['*.p12', '*.cer', '*.csr', '*.p7b', '*.app', '*.hap']) {
        assert.ok(gitignore.includes(pat), `.gitignore missing ${pat}`);
      }
    });

    test('All .ets source files pass strict ArkTS syntax, delimiter, import, zero-demo & banned-pattern checks', () => {
      const etsFiles = walkFiles(path.join(REPO_ROOT, 'entry/src/main/ets'), (f) => f.endsWith('.ets'));
      assert.ok(etsFiles.length >= 20, `Expected >=20 .ets files, found ${etsFiles.length}`);

      for (const absPath of etsFiles) {
        const rel = path.relative(REPO_ROOT, absPath);
        const src = fs.readFileSync(absPath, 'utf8');
        checkBalancedDelimiters(src, rel);

        const codeOnly = stripStringsAndComments(src);
        assert.ok(!/private\s+@Builder/.test(codeOnly), `Banned 'private @Builder' in ${rel}`);
        assert.ok(!/\btxLinkSpeed\b(?!Mbps)/.test(codeOnly), `Banned non-existent WifiLinkedInfo.txLinkSpeed in ${rel}`);
        assert.ok(!/locationScenario\s*:\s*0x/.test(codeOnly), `Banned numeric locationScenario in ${rel}`);
        assert.ok(!/\bArray\.from\s*\(/.test(codeOnly), `Banned Array.from() in strict ArkTS: ${rel}`);
        assert.ok(!/\b(?:any|unknown)\b/.test(codeOnly), `Banned 'any'/'unknown' in strict ArkTS: ${rel}`);
        assert.ok(!/(?<![=!])==(?!=)|(?<!=)!=(?!=)/.test(codeOnly), `Banned loose equality '=='/'!=' in ${rel}`);
        assert.ok(!/\bObject\./.test(codeOnly), `Banned Object.* static call in strict ArkTS: ${rel}`);
        assert.ok(!/\bJSON\.parse\b/.test(codeOnly), `Banned JSON.parse in strict ArkTS: ${rel}`);
        assert.ok(!/\bfor\s*\([^)]*\bin\b/.test(codeOnly), `Banned for..in loop in strict ArkTS: ${rel}`);
        assert.ok(!/\bconsole\./.test(codeOnly), `Banned console.* call (use hilog) in ${rel}`);
        assert.ok(!/\.\.\.[A-Za-z_$\[]/.test(codeOnly), `Banned spread operator in strict ArkTS: ${rel}`);
        assert.ok(!/\b(?:var|delete)\s+/.test(codeOnly), `Banned 'var'/'delete' in strict ArkTS: ${rel}`);
        assert.ok(!/\bglobalThis\b/.test(codeOnly), `Banned globalThis in strict ArkTS: ${rel}`);
        assert.ok(!/[A-Za-z0-9_)\]]!(?![=])/.test(codeOnly), `Banned non-null assertion '!' in strict ArkTS: ${rel}`);
        assert.ok(!/\b(?:eval|new\s+Function)\b/.test(codeOnly), `Banned eval/new Function in ${rel}`);
        assert.ok(!/\brequire\s*\(/.test(codeOnly), `Banned CommonJS require() in ${rel}`);
        assert.ok(!/\b(?:const|let)\s*[\{\[]/.test(codeOnly), `Banned destructuring declaration in strict ArkTS: ${rel}`);
        assert.ok(!/^\s*import\s+['"]/m.test(src), `Banned side-effect import in ${rel}`);
        assert.ok(!/DemoDataProvider|demoMode|pref_demoMode/.test(src), `Banned demo/test code found in ${rel}`);

        // Verify all relative imports point to existing .ets files
        for (const m of src.matchAll(/from\s+['"](\.[^'"]+)['"]/g)) {
          const target = path.resolve(path.dirname(absPath), `${m[1]}.ets`);
          assert.ok(fs.existsSync(target), `Broken relative import '${m[1]}' in ${rel}`);
        }
      }
    });

    test('HarmonyOS UX hardening: system dark mode, dark splash, WiFi scan gate, canvas resize & plain permission reasons', () => {
      const abilitySrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/entryability/EntryAbility.ets'), 'utf8');
      assert.ok(abilitySrc.includes("on('environment'"), 'EntryAbility must subscribe to system environment updates');
      assert.ok(abilitySrc.includes("off('environment'"), 'EntryAbility must unregister environment listener in onDestroy');
      assert.ok(abilitySrc.includes("AppStorage.setOrCreate<boolean>('systemDarkMode'"), 'EntryAbility must publish systemDarkMode');
      assert.ok(abilitySrc.includes("config.colorMode !== undefined"), 'EntryAbility must ignore undefined colorMode updates');
      assert.ok(abilitySrc.includes("AppStorage.delete('mainWindow')"), 'EntryAbility must release mainWindow reference on destroy');

      const exporterSrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/utils/OfflineExporter.ets'), 'utf8');
      assert.ok((exporterSrc.match(/finally\s*\{\s*fileIo\.closeSync\(f\.fd\);/g) || []).length === 2, 'OfflineExporter must close file descriptors in finally blocks');

      const darkColorPath = path.join(REPO_ROOT, 'entry/src/main/resources/dark/element/color.json');
      assert.ok(fs.existsSync(darkColorPath), 'Dark mode start_window_background resource must exist');
      const darkColorObj = parseJson5Loose(fs.readFileSync(darkColorPath, 'utf8'));
      assert.ok(
        (darkColorObj.color || []).some((c) => c.name === 'start_window_background'),
        'dark/element/color.json must define start_window_background'
      );

      const wifiSrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/services/WifiCollector.ets'), 'utf8');
      assert.ok(
        wifiSrc.includes('if (!wifiEnabled || !canScanNearby)'),
        'WifiCollector must gate getScanInfoList behind location permission (canScanNearby)'
      );

      const indexSrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');
      assert.ok(
        indexSrc.includes('this.wifiCollector.collect(this.wifiState, this.hasLocationPermission)'),
        'Index must pass hasLocationPermission into WifiCollector.collect'
      );
      assert.ok(indexSrc.includes("PersistentStorage.persistProp<string>('pref_themeMode', 'system')"));
      assert.ok(!indexSrc.includes('pref_darkMode'), 'Redundant pref_darkMode key must stay removed');
      assert.ok(indexSrc.includes("@StorageProp('systemDarkMode')"));
      assert.ok(indexSrc.includes('withdrawPrivacyConsentAndExit()'), 'Index must support in-app privacy consent withdrawal');
      assert.ok(indexSrc.includes('.setColorMode('), 'Index must sync ApplicationContext colorMode for system sheets/controls');
      assert.ok(indexSrc.includes('minHeight: 48'), 'BottomTabButton must meet >=48vp touch target height');

      for (const docRel of ['docs/privacy_policy.html', 'docs/PRIVACY_POLICY.md']) {
        const docSrc = fs.readFileSync(path.join(REPO_ROOT, docRel), 'utf8');
        assert.ok(
          !/正式上架前|请填写您的联系邮箱|替换为您的真实/.test(docSrc),
          `Unfinished placeholder text found in ${docRel}`
        );
        assert.ok(docSrc.includes('撤回同意并退出'), `${docRel} must document in-app consent withdrawal`);
      }

      for (const canvasRel of [
        'entry/src/main/ets/components/SignalTrendCanvas.ets',
        'entry/src/main/ets/components/WifiChannelCanvas.ets',
        'entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets',
        'entry/src/main/ets/components/SatelliteBarChartCanvas.ets'
      ]) {
        const cSrc = fs.readFileSync(path.join(REPO_ROOT, canvasRel), 'utf8');
        assert.ok(cSrc.includes('.onAreaChange('), `${canvasRel} must handle area resize redraws`);
      }

      for (const strRel of [
        'entry/src/main/resources/base/element/string.json',
        'entry/src/main/resources/zh_CN/element/string.json',
        'entry/src/main/resources/en_US/element/string.json'
      ]) {
        const strObj = parseJson5Loose(fs.readFileSync(path.join(REPO_ROOT, strRel), 'utf8'));
        for (const item of strObj.string || []) {
          if (item.name.startsWith('perm_')) {
            assert.ok(
              !/WGS-84|GNSS|NMEA/.test(item.value),
              `Permission reason ${item.name} in ${strRel} should avoid technical acronyms: ${item.value}`
            );
          }
        }
      }
    });
  });
} finally {
  fs.rmSync(tmpDir, { recursive: true, force: true });
}

console.log('\n========================================');
if (failures.length === 0) {
  console.log(`UNIT & COMPLIANCE PASSED: ${passedTests}/${totalTests} checks passed (0 failed).`);
  console.log('========================================\n');
  const funcRes = spawnSync(
    process.execPath,
    ['--experimental-transform-types', '--no-warnings', path.join(__dirname, 'run_functional_and_hierarchy_tests.mjs')],
    { stdio: 'inherit', cwd: REPO_ROOT }
  );
  process.exit(funcRes.status ?? 1);
} else {
  console.error(`TEST FAILURES: ${failures.length}/${totalTests} failed.`);
  console.log('========================================\n');
  process.exit(1);
}
