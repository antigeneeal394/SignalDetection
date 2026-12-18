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
    'entry/src/main/ets/utils/DemoDataProvider.ets',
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

function inspectPng(absPath) {
  const buf = fs.readFileSync(absPath);
  const sig = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  assert.ok(buf.subarray(0, 8).equals(sig), `Invalid PNG signature: ${absPath}`);
  let offset = 8;
  let width = 0;
  let height = 0;
  let bitDepth = 0;
  let colorType = 0;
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
    } else if (type === 'IDAT') {
      idatChunks.push(data);
    }
    offset += 12 + length;
  }
  let cornerAlpha = 255;
  if (colorType === 6 && idatChunks.length > 0) {
    const raw = zlib.inflateSync(Buffer.concat(idatChunks));
    // Row 0 starts with filter byte (0), then pixel (0,0) RGBA
    cornerAlpha = raw[4];
  }
  return { width, height, bitDepth, colorType, cornerAlpha };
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
  const demoMod = await import(pathToFileURL(path.join(tmpDir, 'entry/src/main/ets/utils/DemoDataProvider.ts')).href);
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
  const { DemoDataProvider } = demoMod;
  const { ReportFormatter } = reportMod;
  const { FreshTheme, LIGHT_PALETTE, DARK_PALETTE, CHANNEL_CURVE_COLORS } = themeMod;

  // =========================================================================
  // Suite 1: Cellular RF & Signal Grading
  // =========================================================================
  suite('Suite 1: Cellular RF Conversion & Signal Grading', () => {
    test('LTE EARFCN maps accurately to Chinese & global bands', () => {
      assert.equal(SignalConverters.lteEarfcnToBand(null), '-');
      assert.equal(SignalConverters.lteEarfcnToBand(-1), '-');
      assert.equal(SignalConverters.lteEarfcnToBand(0), 'B1');
      assert.equal(SignalConverters.lteEarfcnToBand(599), 'B1');
      assert.equal(SignalConverters.lteEarfcnToBand(600), 'B2');
      assert.equal(SignalConverters.lteEarfcnToBand(1300), 'B3');
      assert.equal(SignalConverters.lteEarfcnToBand(2000), 'B4');
      assert.equal(SignalConverters.lteEarfcnToBand(2452), 'B5');
      assert.equal(SignalConverters.lteEarfcnToBand(3100), 'B7');
      assert.equal(SignalConverters.lteEarfcnToBand(3685), 'B8');
      assert.equal(SignalConverters.lteEarfcnToBand(9400), 'B28');
      assert.equal(SignalConverters.lteEarfcnToBand(38000), 'B38');
      assert.equal(SignalConverters.lteEarfcnToBand(38400), 'B39');
      assert.equal(SignalConverters.lteEarfcnToBand(38950), 'B40');
      assert.equal(SignalConverters.lteEarfcnToBand(40620), 'B41');
      assert.equal(SignalConverters.lteEarfcnToBand(55000), 'LTE');
    });

    test('5G NR ARFCN maps accurately to N1/N3/N5/N8/N28/N41/N78/N79/N77', () => {
      assert.equal(SignalConverters.nrArfcnToBand(null), '-');
      assert.equal(SignalConverters.nrArfcnToBand(-5), '-');
      assert.equal(SignalConverters.nrArfcnToBand(428000), 'N1');
      assert.equal(SignalConverters.nrArfcnToBand(368000), 'N3');
      assert.equal(SignalConverters.nrArfcnToBand(175000), 'N5');
      assert.equal(SignalConverters.nrArfcnToBand(188000), 'N8');
      assert.equal(SignalConverters.nrArfcnToBand(154570), 'N28');
      assert.equal(SignalConverters.nrArfcnToBand(504990), 'N41');
      assert.equal(SignalConverters.nrArfcnToBand(633984), 'N78');
      assert.equal(SignalConverters.nrArfcnToBand(720000), 'N79');
      assert.equal(SignalConverters.nrArfcnToBand(665000), 'N77');
      assert.equal(SignalConverters.nrArfcnToBand(950000), 'NR');
    });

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
        centerChannel: ch,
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
        { ssid: 'MeshNet', bssid: '11:22:33:44:55:02', rssi: -68, frequencyMhz: 5180, channel: 36, centerChannel: 42, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: 'MeshNet', bssid: '11:22:33:44:55:01', rssi: -52, frequencyMhz: 5180, channel: 36, centerChannel: 42, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: '   ', bssid: 'aa:bb:cc:dd:ee:ff', rssi: -45, frequencyMhz: 2462, channel: 11, centerChannel: 11, bandwidthMhz: 20, wifiStandard: 4, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' }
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
      assert.equal(SignalConverters.bearingToCompass(-90), '270° 西');
      assert.equal(SignalConverters.bearingToCompass(450), '90° 东');
    });

    test('formatTimeHms & formatDateTime produce zero-padded timestamps', () => {
      const ts = new Date(2026, 11, 18, 9, 5, 7).getTime();
      assert.equal(SignalConverters.formatTimeHms(ts), '09:05:07');
      assert.equal(SignalConverters.formatDateTime(ts), '2026-12-18 09:05:07');
      assert.equal(SignalConverters.constellationShort(GnssConstellation.BEIDOU), 'BDS');
    });
  });

  // =========================================================================
  // Suite 4: DemoDataProvider Sliding Windows & Device Fallback
  // =========================================================================
  suite('Suite 4: Demo Telemetry, Sliding Windows & Device Fallback', () => {
    test('Empty state factories return safe defaults', () => {
      const slot = createEmptySimSlot(0);
      assert.equal(slot.hasSim, false);
      assert.equal(slot.history.length, 0);
      assert.equal(createEmptyWifiState().connected.isConnected, false);
      assert.equal(createEmptyLocationState().coordinateType, 'WGS-84');
      assert.equal(createEmptyDeviceState().hardware.storageTotalGb, 0);
      const settings = createDefaultSettings();
      assert.equal(settings.refreshIntervalSec, 2);
      assert.equal(settings.demoMode, false);
      assert.equal(settings.privacyMaskEnabled, false);
    });

    test('Cellular demo provider seeds 19 points and caps sliding history at 32', () => {
      let slots = [createEmptySimSlot(0), createEmptySimSlot(1)];
      slots = DemoDataProvider.buildSimSlots(1, slots);
      assert.equal(slots.length, 2);
      assert.equal(slots[0].history.length, 19);
      assert.equal(slots[1].history.length, 19);
      assert.equal(slots[0].carrierName, '中国移动');
      assert.equal(slots[1].carrierName, '中国电信');

      for (let t = 2; t <= 45; t++) {
        slots = DemoDataProvider.buildSimSlots(t, slots);
      }
      assert.equal(slots[0].history.length, 32);
      assert.equal(slots[1].history.length, 32);
      assert.ok(slots[0].servingCell.rsrp >= -118 && slots[0].servingCell.rsrp <= -68);
      assert.ok(slots[0].neighborCells.length >= 5);
    });

    test('WiFi & GNSS demo providers maintain sorted scans, valid 32-point history, and 5 constellations', () => {
      let wifi = createEmptyWifiState();
      wifi = DemoDataProvider.buildWifi(1, wifi);
      assert.equal(wifi.history.length, 19);
      for (let t = 2; t <= 45; t++) {
        wifi = DemoDataProvider.buildWifi(t, wifi);
      }
      assert.equal(wifi.history.length, 32);
      for (let i = 1; i < wifi.scanResults.length; i++) {
        assert.ok(wifi.scanResults[i - 1].rssi >= wifi.scanResults[i].rssi, 'Scan results must be sorted by RSSI desc');
      }

      const loc = DemoDataProvider.buildLocation(3);
      assert.equal(loc.satellites.length, 14);
      const constellations = new Set(loc.satellites.map((s) => s.constellation));
      assert.ok(constellations.has(GnssConstellation.GPS));
      assert.ok(constellations.has(GnssConstellation.BEIDOU));
      assert.ok(constellations.has(GnssConstellation.GLONASS));
      assert.ok(constellations.has(GnssConstellation.GALILEO));
      assert.ok(constellations.has(GnssConstellation.QZSS));
      for (const sat of loc.satellites) {
        assert.ok(sat.azimuthDeg >= 0 && sat.azimuthDeg <= 360);
        assert.ok(sat.elevationDeg >= 0 && sat.elevationDeg <= 90);
      }
      assert.ok(loc.nmeaLogs.length >= 4);
      assert.ok(loc.nmeaLogs.every((n) => n.sentence.startsWith('$')));
    });

    test('buildDeviceFallback falls back on empty hardware and preserves real hardware', () => {
      const emptyDev = createEmptyDeviceState();
      const fb = DemoDataProvider.buildDeviceFallback(emptyDev);
      assert.equal(fb.hardware.brand, 'HUAWEI');
      assert.ok(fb.hardware.storageTotalGb > 100);

      const realDev = createEmptyDeviceState();
      realDev.hardware.brand = 'HUAWEI';
      realDev.hardware.marketName = 'HUAWEI Mate 90 Pro';
      realDev.hardware.storageTotalGb = 512;
      const kept = DemoDataProvider.buildDeviceFallback(realDev);
      assert.equal(kept.hardware.marketName, 'HUAWEI Mate 90 Pro');
    });
  });

  // =========================================================================
  // Suite 5: Offline Diagnostic Report Formatter & Privacy Redaction
  // =========================================================================
  suite('Suite 5: Offline ReportFormatter & Privacy Redaction', () => {
    test('Full demo report contains all 4 diagnostic sections', () => {
      const slots = DemoDataProvider.buildSimSlots(1, [createEmptySimSlot(0), createEmptySimSlot(1)]);
      const wifi = DemoDataProvider.buildWifi(1, createEmptyWifiState());
      const loc = DemoDataProvider.buildLocation(1);
      const dev = DemoDataProvider.buildDeviceFallback(createEmptyDeviceState());
      const settings = { ...createDefaultSettings(), demoMode: true, privacyMaskEnabled: false };

      const txt = ReportFormatter.buildFullTextReport(slots, wifi, loc, dev, settings, 1766048400000);
      assert.ok(txt.includes('【一、蜂窝移动网络信号】'));
      assert.ok(txt.includes('【二、WiFi 无线信号】'));
      assert.ok(txt.includes('【三、位置与 GNSS 卫星】'));
      assert.ok(txt.includes('【四、设备与系统信息】'));
      assert.ok(txt.includes('中国移动'));
      assert.ok(txt.includes('GZCYB-5G'));
      assert.ok(txt.includes('192.168.2.39'));
      assert.ok(txt.includes('60:a3:e3:0d:7c:ec'));
      assert.ok(txt.includes('参与定位 10 / 可见 14'));
    });

    test('Privacy mask redacts IP, gateway, BSSID, TAC, SSID, and coordinates in exported report', () => {
      const slots = DemoDataProvider.buildSimSlots(1, [createEmptySimSlot(0), createEmptySimSlot(1)]);
      const wifi = DemoDataProvider.buildWifi(1, createEmptyWifiState());
      const loc = DemoDataProvider.buildLocation(1);
      const dev = DemoDataProvider.buildDeviceFallback(createEmptyDeviceState());
      const settings = { ...createDefaultSettings(), demoMode: true, privacyMaskEnabled: true };

      const txt = ReportFormatter.buildFullTextReport(slots, wifi, loc, dev, settings, 1766048400000);
      assert.ok(txt.includes('已开启（敏感信息已脱敏）'));
      assert.ok(!txt.includes('192.168.2.39'), 'Raw IPv4 must be redacted');
      assert.ok(!txt.includes('192.168.2.1'), 'Raw gateway/DNS must be redacted');
      assert.ok(!txt.includes('60:a3:e3:0d:7c:ec'), 'Raw BSSID must be redacted');
      assert.ok(!txt.includes('28419'), 'Raw TAC must be redacted');
      assert.ok(!txt.includes('106.748'), 'Raw longitude decimals must be redacted');
      assert.ok(!txt.includes('26.621'), 'Raw latitude decimals must be redacted');
      assert.ok(txt.includes('192.168.*.*'));
      assert.ok(txt.includes('60:a3:**:**:ec'));
      assert.ok(txt.includes('106.******'));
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

      assert.equal(FreshTheme.hexToRgba('#0D9488', 0.25), 'rgba(13, 148, 136, 0.25)');
      assert.equal(FreshTheme.hexToRgba('invalid', 0.5), 'rgba(13, 148, 136, 0.5)');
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
      const entryStrings = loadNames('entry/src/main/resources/base/element/string.json', 'string');
      const entryColors = loadNames('entry/src/main/resources/base/element/color.json', 'color');
      const listMedia = (relDir) =>
        new Set(fs.readdirSync(path.join(REPO_ROOT, relDir)).map((f) => f.replace(/\.[^.]+$/, '')));
      const appMedia = listMedia('AppScope/resources/base/media');
      const entryMedia = listMedia('entry/src/main/resources/base/media');

      assert.ok(appStrings.has(appCfg.label.replace('$string:', '')));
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
        assert.equal(info.cornerAlpha, 255, `${rel} must be opaque`);
      }
      for (const rel of ['AppScope/resources/base/media/foreground.png', 'entry/src/main/resources/base/media/foreground.png']) {
        const info = inspectPng(path.join(REPO_ROOT, rel));
        assert.equal(info.width, 1024, `${rel} width`);
        assert.equal(info.height, 1024, `${rel} height`);
        assert.equal(info.cornerAlpha, 0, `${rel} must have transparent background`);
      }
      const startIcon = inspectPng(path.join(REPO_ROOT, 'entry/src/main/resources/base/media/startIcon.png'));
      assert.equal(startIcon.width, 512);
      assert.equal(startIcon.height, 512);

      const storeIcon = inspectPng(path.join(REPO_ROOT, 'store_assets/app_icon_512.png'));
      assert.equal(storeIcon.width, 512);
      assert.equal(storeIcon.height, 512);
      assert.equal(storeIcon.cornerAlpha, 255, 'AppGallery store icon must be full-bleed opaque square');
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
      assert.ok(guideMd.includes('Build APP(s)') && guideMd.includes('store_assets/app_icon_512.png'));

      const gitignore = fs.readFileSync(path.join(REPO_ROOT, '.gitignore'), 'utf8');
      for (const pat of ['*.p12', '*.cer', '*.csr', '*.p7b', '*.app', '*.hap']) {
        assert.ok(gitignore.includes(pat), `.gitignore missing ${pat}`);
      }
    });

    test('All .ets source files pass strict ArkTS syntax, delimiter, import & banned-pattern checks', () => {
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
        assert.ok(!/:\s*any\b/.test(codeOnly), `Banned explicit 'any' type in ${rel}`);

        // Verify all relative imports point to existing .ets files
        for (const m of src.matchAll(/from\s+['"](\.[^'"]+)['"]/g)) {
          const target = path.resolve(path.dirname(absPath), `${m[1]}.ets`);
          assert.ok(fs.existsSync(target), `Broken relative import '${m[1]}' in ${rel}`);
        }
      }
    });
  });
} finally {
  fs.rmSync(tmpDir, { recursive: true, force: true });
}

console.log('\n========================================');
if (failures.length === 0) {
  console.log(`ALL TESTS PASSED: ${passedTests}/${totalTests} checks passed (0 failed).`);
  console.log('========================================\n');
  process.exit(0);
} else {
  console.error(`TEST FAILURES: ${failures.length}/${totalTests} failed.`);
  console.log('========================================\n');
  process.exit(1);
}
