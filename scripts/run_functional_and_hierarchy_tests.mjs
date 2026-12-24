#!/usr/bin/env node
/**
 * SignalClear (清讯信号) — Functional Runtime, UI Hierarchy, Layering & Canvas Test Suite
 * Executes real production ArkTS services/ability/canvas draw paths in an isolated temp dir
 * using lightweight in-memory HarmonyOS @kit.* stubs (zero changes to production code).
 *
 * Run standalone: node scripts/run_functional_and_hierarchy_tests.mjs
 */

import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..');

if (!process.execArgv.includes('--experimental-transform-types')) {
  const res = spawnSync(
    process.execPath,
    ['--experimental-transform-types', '--no-warnings', __filename, ...process.argv.slice(2)],
    { stdio: 'inherit', cwd: REPO_ROOT }
  );
  process.exit(res.status ?? 1);
}

let total = 0;
let passed = 0;
const failures = [];

function suite(title, fn) {
  console.log(`\n━━ ${title} ━━`);
  return fn();
}

async function test(name, fn) {
  total++;
  try {
    await fn();
    passed++;
    console.log(`  ✓ ${name}`);
  } catch (err) {
    failures.push({ name, err });
    console.error(`  ✗ ${name}`);
    console.error(`    ${err instanceof Error ? err.stack || err.message : String(err)}`);
  }
}

// ---------------------------------------------------------------------------
// Global HarmonyOS AppStorage stub
// ---------------------------------------------------------------------------
const storageMap = new Map();
globalThis.AppStorage = {
  get(key) {
    return storageMap.get(key);
  },
  setOrCreate(key, val) {
    storageMap.set(key, val);
  },
  delete(key) {
    storageMap.delete(key);
  }
};

// ---------------------------------------------------------------------------
// Controllable mock state for @kit.* modules
// ---------------------------------------------------------------------------
const mocks = {
  reset() {
    storageMap.clear();
    this.hilog = [];
    this.envListener = null;
    this.envCallbackId = 7;
    this.envOffCalls = [];
    this.windowProps = null;
    this.loadedPage = null;

    this.cellular = {
      defaultDataSlot: 0,
      hasSim: [false, false],
      spn: ['', ''],
      plmn: ['', ''],
      netState: [{}, {}],
      signals: [[], []],
      throwOn: {}
    };

    this.wifi = {
      enabled: false,
      connected: false,
      scanCalls: 0,
      linkedCalls: 0,
      scanList: [],
      linkedInfo: {},
      ipInfo: {},
      ipv6Info: {},
      throwOn: {}
    };

    this.loc = {
      enabled: true,
      lastLoc: null,
      throwLastLoc: false,
      listeners: { locationChange: [], satelliteStatusChange: [], nmeaMessage: [] }
    };

    this.dev = {
      display: { width: 1260, height: 2720, densityDPI: 480, xDPI: 453, yDPI: 453, refreshRate: 120 },
      totalBytes: 512 * 1024 * 1024 * 1024,
      freeBytes: 300 * 1024 * 1024 * 1024,
      battery: {
        chargingStatus: 2,
        technology: 'Li-ion',
        healthStatus: 1,
        pluggedType: 0,
        batterySOC: 78,
        voltage: 4050000,
        batteryTemperature: 285,
        nowCurrent: -320
      },
      deviceInfo: {
        brand: 'HUAWEI',
        manufacture: 'HUAWEI',
        marketName: 'Mate 60 Pro',
        productModel: 'ALN-AL00',
        hardwareModel: 'Kirin',
        abiList: 'arm64-v8a',
        displayVersion: '7.0.0',
        productSeries: 'ALN',
        softwareModel: 'ALN-AL00',
        deviceType: 'phone',
        distributionOSName: 'HarmonyOS',
        distributionOSVersion: '7.0.0',
        osFullName: 'HarmonyOS 7.0.0',
        sdkApiVersion: 26,
        firstApiVersion: 12,
        osReleaseType: 'Release',
        securityPatchTag: '2026-12-01',
        bootloaderVersion: 'v1',
        buildType: 'user'
      },
      throwBattery: false
    };

    this.exp = {
      pasteData: null,
      throwPaste: false,
      pickerUris: ['file://docs/Report.txt'],
      throwPicker: false,
      openFdSeq: 100,
      written: [],
      closedFds: [],
      throwWrite: false
    };
  }
};
globalThis.__HM_MOCKS__ = mocks;

// ---------------------------------------------------------------------------
// Stage real .ets modules + @kit.* stubs into isolated temp dir
// ---------------------------------------------------------------------------
function stageModulesWithMocks() {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'signalclear-func-'));
  const kitsDir = path.join(tmpDir, 'kits');
  fs.mkdirSync(kitsDir, { recursive: true });

  fs.writeFileSync(path.join(kitsDir, 'ability.ts'), `
export class UIAbility {
  context: any = {};
}
export const AbilityConstant = { MemoryLevel: { MEMORY_LEVEL_MODERATE: 0 } };
export const ConfigurationConstant = {
  ColorMode: { COLOR_MODE_NOT_SET: -1, COLOR_MODE_DARK: 0, COLOR_MODE_LIGHT: 1 }
};
export class Configuration {}
export class Want {}
export class EnvironmentCallback {}
export class common {}
`);

  fs.writeFileSync(path.join(kitsDir, 'arkui.ts'), `
export const display = {
  getDefaultDisplaySync() {
    return globalThis.__HM_MOCKS__.dev.display;
  }
};
export const window = {};
`);

  fs.writeFileSync(path.join(kitsDir, 'basic.ts'), `
export const deviceInfo = new Proxy({}, {
  get(_t, prop) { return globalThis.__HM_MOCKS__.dev.deviceInfo[prop]; }
});
export const batteryInfo = new Proxy({}, {
  get(_t, prop) {
    if (globalThis.__HM_MOCKS__.dev.throwBattery) throw new Error('battery fail');
    return globalThis.__HM_MOCKS__.dev.battery[prop];
  }
});
export const pasteboard = {
  MIMETYPE_TEXT_PLAIN: 'text/plain',
  createData(mime: string, text: string) { return { mime, text }; },
  getSystemPasteboard() {
    return {
      async setData(data: any) {
        if (globalThis.__HM_MOCKS__.exp.throwPaste) throw new Error('paste fail');
        globalThis.__HM_MOCKS__.exp.pasteData = data;
      }
    };
  }
};
export class BusinessError extends Error {}
`);

  fs.writeFileSync(path.join(kitsDir, 'perf.ts'), `
export const hilog = {
  info(...args: any[]) { globalThis.__HM_MOCKS__.hilog.push(['info', ...args]); },
  warn(...args: any[]) { globalThis.__HM_MOCKS__.hilog.push(['warn', ...args]); },
  error(...args: any[]) { globalThis.__HM_MOCKS__.hilog.push(['error', ...args]); }
};
`);

  fs.writeFileSync(path.join(kitsDir, 'telephony.ts'), `
const m = () => globalThis.__HM_MOCKS__.cellular;
export const data = {
  async getDefaultCellularDataSlotId() {
    if (m().throwOn.defaultSlot) throw new Error('data fail');
    return m().defaultDataSlot;
  }
};
export const sim = {
  async hasSimCard(slot: number) {
    if (m().throwOn.hasSim) throw new Error('hasSim fail');
    return m().hasSim[slot];
  },
  async isSimActive(slot: number) { return m().hasSim[slot]; },
  async getSimSpn(slot: number) { return m().spn[slot]; },
  async getSimOperatorNumeric(slot: number) { return m().plmn[slot]; }
};
export const radio = {
  async getPrimarySlotId() { return m().defaultDataSlot; },
  async getNetworkState(slot: number) {
    if (m().throwOn.netState) throw new Error('netState fail');
    return m().netState[slot];
  },
  async getSignalInformation(slot: number) {
    if (m().throwOn.signals) throw new Error('signals fail');
    return m().signals[slot];
  }
};
`);

  fs.writeFileSync(path.join(kitsDir, 'connectivity.ts'), `
const w = () => globalThis.__HM_MOCKS__.wifi;
export const wifiManager = {
  isWifiActive() { return w().enabled; },
  isConnected() { return w().connected; },
  getScanInfoList() {
    w().scanCalls++;
    if (w().throwOn.scan) throw new Error('scan fail');
    return w().scanList;
  },
  async getLinkedInfo() {
    w().linkedCalls++;
    if (w().throwOn.linked) throw new Error('linked fail');
    return w().linkedInfo;
  },
  getIpInfo() { return w().ipInfo; },
  getIpv6Info() { return w().ipv6Info; }
};
`);

  fs.writeFileSync(path.join(kitsDir, 'location.ts'), `
const l = () => globalThis.__HM_MOCKS__.loc;
export const geoLocationManager = {
  UserActivityScenario: { NAVIGATION: 1 },
  isLocationEnabled() { return l().enabled; },
  getLastLocation() {
    if (l().throwLastLoc || !l().lastLoc) throw new Error('no last loc');
    return l().lastLoc;
  },
  on(event: string, arg1: any, arg2?: any) {
    const cb = arg2 ?? arg1;
    l().listeners[event].push(cb);
  },
  off(event: string, cb: any) {
    l().listeners[event] = l().listeners[event].filter((fn: any) => fn !== cb);
  }
};
`);

  fs.writeFileSync(path.join(kitsDir, 'file.ts'), `
export const statfs = {
  getTotalSizeSync() { return globalThis.__HM_MOCKS__.dev.totalBytes; },
  getFreeSizeSync() { return globalThis.__HM_MOCKS__.dev.freeBytes; }
};
export const fileIo = {
  OpenMode: { CREATE: 1, READ_WRITE: 2, TRUNC: 4 },
  openSync(pathStr: string) {
    const fd = ++globalThis.__HM_MOCKS__.exp.openFdSeq;
    return { fd, path: pathStr };
  },
  writeSync(fd: number, text: string) {
    if (globalThis.__HM_MOCKS__.exp.throwWrite) throw new Error('disk full');
    globalThis.__HM_MOCKS__.exp.written.push({ fd, text });
  },
  closeSync(fd: number) {
    globalThis.__HM_MOCKS__.exp.closedFds.push(fd);
  }
};
export const picker = {
  DocumentSaveOptions: class { newFileNames: string[] = []; fileSuffixChoices: string[] = []; },
  DocumentViewPicker: class {
    async save() {
      if (globalThis.__HM_MOCKS__.exp.throwPicker) throw new Error('picker error');
      return globalThis.__HM_MOCKS__.exp.pickerUris;
    }
  }
};
`);

  const kitMap = {
    '@kit.AbilityKit': 'ability.ts',
    '@kit.ArkUI': 'arkui.ts',
    '@kit.BasicServicesKit': 'basic.ts',
    '@kit.PerformanceAnalysisKit': 'perf.ts',
    '@kit.TelephonyKit': 'telephony.ts',
    '@kit.ConnectivityKit': 'connectivity.ts',
    '@kit.LocationKit': 'location.ts',
    '@kit.CoreFileKit': 'file.ts'
  };

  const etsToStage = [
    'entry/src/main/ets/model/SignalModels.ets',
    'entry/src/main/ets/utils/SignalConverters.ets',
    'entry/src/main/ets/utils/ReportFormatter.ets',
    'entry/src/main/ets/utils/OfflineExporter.ets',
    'entry/src/main/ets/theme/FreshTheme.ets',
    'entry/src/main/ets/services/CellularCollector.ets',
    'entry/src/main/ets/services/WifiCollector.ets',
    'entry/src/main/ets/services/LocationGnssCollector.ets',
    'entry/src/main/ets/services/DeviceInfoCollector.ets',
    'entry/src/main/ets/entryability/EntryAbility.ets'
  ];

  // Collect interface/type names across staged modules so Node type-stripping uses `import type`
  const typeOnlyNames = new Set(['LocationUpdateHandler']);
  const rawMap = new Map();
  for (const rel of etsToStage) {
    const src = fs.readFileSync(path.join(REPO_ROOT, rel), 'utf8');
    rawMap.set(rel, src);
    for (const m of src.matchAll(/export\s+interface\s+([A-Za-z0-9_]+)/g)) {
      typeOnlyNames.add(m[1]);
    }
  }
  const kitTypeOnly = new Set(['Permissions', 'PermissionRequestResult', 'EnvironmentCallback', 'Configuration', 'Want', 'BusinessError', 'common', 'window']);

  for (const rel of etsToStage) {
    let code = rawMap.get(rel);
    const outPath = path.join(tmpDir, rel.replace(/\.ets$/, '.ts'));
    fs.mkdirSync(path.dirname(outPath), { recursive: true });
    const relToKits = path.relative(path.dirname(outPath), kitsDir).replace(/\\/g, '/');

    code = code.replace(/import\s*\{([\s\S]*?)\}\s*from\s*['"]([^'"]+)['"];/g, (_m, spec, mod) => {
      const names = spec.split(',').map((s) => s.trim()).filter(Boolean);
      if (kitMap[mod]) {
        const target = `${relToKits}/${kitMap[mod]}`;
        const tNames = names.filter((n) => kitTypeOnly.has(n));
        const vNames = names.filter((n) => !kitTypeOnly.has(n));
        const parts = [];
        if (tNames.length) parts.push(`import type { ${tNames.join(', ')} } from '${target}';`);
        if (vNames.length) parts.push(`import { ${vNames.join(', ')} } from '${target}';`);
        return parts.join('\n');
      }
      const target = mod.endsWith('.ts') ? mod : `${mod}.ts`;
      const tNames = names.filter((n) => typeOnlyNames.has(n));
      const vNames = names.filter((n) => !typeOnlyNames.has(n));
      const parts = [];
      if (tNames.length) parts.push(`import type { ${tNames.join(', ')} } from '${target}';`);
      if (vNames.length) parts.push(`import { ${vNames.join(', ')} } from '${target}';`);
      return parts.join('\n');
    });

    fs.writeFileSync(outPath, code, 'utf8');
  }

  return tmpDir;
}

// Helper: build a mock CanvasRenderingContext2D that validates numeric inputs (no NaN/Infinity!)
function createMockCanvasCtx(width = 360, height = 200) {
  const ops = [];
  const checkNums = (op, vals) => {
    for (const v of vals) {
      if (typeof v === 'number' && !Number.isFinite(v)) {
        throw new Error(`Non-finite canvas value in ${op}: ${v}`);
      }
    }
    ops.push(op);
  };
  return {
    width,
    height,
    font: '',
    fillStyle: '',
    strokeStyle: '',
    lineWidth: 1,
    lineCap: '',
    lineJoin: '',
    textAlign: '',
    textBaseline: '',
    ops,
    save() { ops.push('save'); },
    restore() { ops.push('restore'); },
    clearRect(x, y, w, h) { checkNums('clearRect', [x, y, w, h]); },
    beginPath() { ops.push('beginPath'); },
    closePath() { ops.push('closePath'); },
    moveTo(x, y) { checkNums('moveTo', [x, y]); },
    lineTo(x, y) { checkNums('lineTo', [x, y]); },
    bezierCurveTo(a, b, c, d, e, f) { checkNums('bezierCurveTo', [a, b, c, d, e, f]); },
    arc(x, y, r, s, e) { checkNums('arc', [x, y, r, s, e]); },
    setLineDash() { ops.push('setLineDash'); },
    stroke() { ops.push('stroke'); },
    fill() { ops.push('fill'); },
    fillText(txt, x, y) {
      assert.equal(typeof txt, 'string');
      checkNums('fillText', [x, y]);
    },
    createLinearGradient(x0, y0, x1, y1) {
      checkNums('createLinearGradient', [x0, y0, x1, y1]);
      return { addColorStop() {} };
    }
  };
}

// Helper: execute extracted `draw()` body from ArkTS Canvas struct against mock ctx
function runCanvasDraw(relPath, stateProps, width, height) {
  let src = fs.readFileSync(path.join(REPO_ROOT, relPath), 'utf8');
  const startIdx = src.indexOf('export struct ');
  assert.ok(startIdx >= 0, `struct not found in ${relPath}`);
  const buildIdx = src.indexOf('\n  build() {', startIdx);
  let body = src.slice(src.indexOf('{', startIdx) + 1, buildIdx);
  // Convert ArkTS struct fields/methods into a plain JS object via TS stripping
  const lines = body
    .split('\n')
    .filter((ln) => !ln.trim().startsWith('@Prop') && !ln.trim().startsWith('private settings:') && !ln.trim().startsWith('private ctx:') && !ln.trim().startsWith('private isReady:'))
    .map((ln) => ln.replace(/^\s*private\s+/, '  '));
  const classCode = `
import { FreshTheme, CHANNEL_CURVE_COLORS } from './entry/src/main/ets/theme/FreshTheme.ts';
import { SignalConverters } from './entry/src/main/ets/utils/SignalConverters.ts';
import { WifiBandFilter } from './entry/src/main/ets/model/SignalModels.ts';
import type { WifiAccessPoint, SatelliteInfo } from './entry/src/main/ets/model/SignalModels.ts';
import type { FreshPalette } from './entry/src/main/ets/theme/FreshTheme.ts';
export class CanvasRunner {
  ctx: any;
  isReady: boolean = true;
  accessPoints: any[] = [];
  bandFilter: any = WifiBandFilter.ALL;
  privacyMask: boolean = false;
  darkMode: boolean = false;
  values: number[] = [];
  minValue: number = -125;
  maxValue: number = -60;
  gridLevels: number[] = [-65, -90, -115];
  unit: string = 'dBm';
  accentColor: string = '#0D9488';
  satellites: any[] = [];
  run() { this.draw(); }
${lines.join('\n')}
}
`;
  const tempFile = path.join(stagedDir, `canvas_${path.basename(relPath, '.ets')}.ts`);
  fs.writeFileSync(tempFile, classCode, 'utf8');
  return import(pathToFileURL(tempFile).href).then((mod) => {
    const runner = new mod.CanvasRunner();
    Object.assign(runner, stateProps);
    runner.ctx = createMockCanvasCtx(width, height);
    runner.run();
    return runner.ctx.ops;
  });
}

const stagedDir = stageModulesWithMocks();

try {
  const models = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/model/SignalModels.ts')).href);
  const AbilityMod = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/entryability/EntryAbility.ts')).href);
  const { CellularCollector } = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/services/CellularCollector.ts')).href);
  const { WifiCollector } = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/services/WifiCollector.ts')).href);
  const { LocationGnssCollector } = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/services/LocationGnssCollector.ts')).href);
  const { DeviceInfoCollector } = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/services/DeviceInfoCollector.ts')).href);
  const { OfflineExporter } = await import(pathToFileURL(path.join(stagedDir, 'entry/src/main/ets/utils/OfflineExporter.ts')).href);

  const { createEmptySimSlot, createEmptyWifiState, createEmptyLocationState, createEmptyDeviceState, createDefaultSettings, WifiBandFilter, GnssConstellation } = models;

  // =========================================================================
  // Suite 8: Functional Runtime Tests (Services + Ability + Exporter)
  // =========================================================================
  await suite('Suite 8: Functional Runtime Tests (Mocked HarmonyOS @kit.*)', async () => {
    await test('EntryAbility lifecycle: dark mode init, config guard, bar colors, unregister & window release', async () => {
      mocks.reset();
      const ability = new AbilityMod.default();
      ability.context = {
        filesDir: '/data/storage/files',
        config: { colorMode: 0 }, // DARK
        getApplicationContext() {
          return {
            on(type, cb) {
              assert.equal(type, 'environment');
              mocks.envListener = cb;
              return mocks.envCallbackId;
            },
            async off(type, id) {
              mocks.envOffCalls.push([type, id]);
            }
          };
        }
      };

      ability.onCreate({}, {});
      assert.equal(storageMap.get('appFilesDir'), '/data/storage/files');
      assert.equal(storageMap.get('systemDarkMode'), true);
      assert.ok(mocks.envListener !== null);

      // Ignore undefined & COLOR_MODE_NOT_SET (-1)
      mocks.envListener.onConfigurationUpdated({});
      assert.equal(storageMap.get('systemDarkMode'), true);
      mocks.envListener.onConfigurationUpdated({ colorMode: -1 });
      assert.equal(storageMap.get('systemDarkMode'), true);
      // Real switch to light (1) -> dark (0)
      mocks.envListener.onConfigurationUpdated({ colorMode: 1 });
      assert.equal(storageMap.get('systemDarkMode'), false);
      mocks.envListener.onConfigurationUpdated({ colorMode: 0 });
      assert.equal(storageMap.get('systemDarkMode'), true);

      // Window stage lifecycle
      const fakeWin = {
        async setWindowSystemBarProperties(props) { mocks.windowProps = props; }
      };
      ability.onWindowStageCreate({
        async getMainWindow() { return fakeWin; },
        loadContent(page, cb) { mocks.loadedPage = page; cb({ code: 0 }); }
      });
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(storageMap.get('mainWindow'), fakeWin);
      assert.equal(mocks.loadedPage, 'pages/Index');
      assert.equal(mocks.windowProps.statusBarColor, '#122124'); // dark card

      ability.onWindowStageDestroy();
      assert.equal(storageMap.get('mainWindow'), undefined, 'mainWindow must be deleted on destroy');

      ability.onDestroy();
      assert.deepEqual(mocks.envOffCalls, [['environment', 7]]);
    });

    await test('CellularCollector: empty slots, dual-SIM parsing, fallback & invalid dBm filter', async () => {
      mocks.reset();
      const collector = new CellularCollector();

      // Empty slots
      let slots = await collector.collectSlots([createEmptySimSlot(0), createEmptySimSlot(1)]);
      assert.equal(slots.length, 2);
      assert.equal(slots[0].hasSim, false);
      assert.equal(slots[1].hasSim, false);

      // Dual SIM with slot 1 default data
      mocks.cellular.defaultDataSlot = 1;
      mocks.cellular.hasSim = [true, true];
      mocks.cellular.spn = ['中国移动', 'CMCC'];
      mocks.cellular.plmn = ['46000', '46011'];
      mocks.cellular.netState = [
        { longOperatorName: '中国移动 5G', isRoaming: false, regState: 1, cfgTech: 12, nsaState: 6, isCaActive: true },
        { shortOperatorName: '中国电信', plmnNumeric: '46011', isRoaming: true, regState: 1, cfgTech: 9, nsaState: 2, isCaActive: false }
      ];
      mocks.cellular.signals = [
        [{ signalType: 6, signalLevel: 4, dBm: -88 }],
        [{ signalType: 5, signalLevel: 2, dBm: 0 }] // invalid dBm must be ignored
      ];

      slots = await collector.collectSlots(slots);
      assert.equal(slots[0].isDefaultData, false);
      assert.equal(slots[0].carrierName, '中国移动 5G');
      assert.equal(slots[0].mcc, '460');
      assert.equal(slots[0].mnc, '00');
      assert.equal(slots[0].servingCell.dataNetworkType, '5G NR');
      assert.equal(slots[0].servingCell.nsaStatus, '5G SA');
      assert.equal(slots[0].servingCell.isCaActive, true);
      assert.equal(slots[0].servingCell.rsrp, -88);
      assert.equal(slots[0].servingCell.apiRestrictedHint, true);
      assert.equal(slots[0].history.length, 1);

      assert.equal(slots[1].isDefaultData, true);
      assert.equal(slots[1].isRoaming, true);
      assert.equal(slots[1].servingCell.rsrp, null, 'Invalid dBm 0 must be filtered out');
      assert.equal(slots[1].history.length, 0);

      // Cap history at 32
      let cur = slots;
      for (let i = 0; i < 36; i++) {
        cur = await collector.collectSlots(cur);
      }
      assert.equal(cur[0].history.length, 32);

      // Error resilience
      mocks.cellular.throwOn.defaultSlot = true;
      mocks.cellular.throwOn.netState = true;
      mocks.cellular.throwOn.signals = true;
      const safe = await collector.collectSlots(cur);
      assert.equal(safe.length, 2);
    });

    await test('WifiCollector: STRICT permission gate blocks getScanInfoList before location grant', async () => {
      mocks.reset();
      const collector = new WifiCollector();
      const prev = createEmptyWifiState();

      // WiFi OFF
      let state = await collector.collect(prev, true);
      assert.equal(state.wifiEnabled, false);
      assert.equal(state.connected.ssid, 'WiFi 已关闭');
      assert.equal(mocks.wifi.scanCalls, 0);
      assert.equal(mocks.wifi.linkedCalls, 0);

      // WiFi ON, NO location permission -> MUST NOT call getScanInfoList!
      mocks.wifi.enabled = true;
      mocks.wifi.connected = true;
      mocks.wifi.linkedInfo = {
        ssid: 'Home-5G', bssid: 'aa:bb:cc:dd:ee:01', rssi: -52, linkSpeed: 1200,
        frequency: 5180, channelWidth: 2, wifiStandard: 6, ipAddress: 0xc0a8010a
      };
      mocks.wifi.ipInfo = {
        ipAddress: 0xc0a8010a, gateway: 0xc0a80101, netmask: 0xffffff00,
        primaryDns: 0xc0a80101, secondDns: 0xc0a80101 // duplicate DNS must dedupe
      };
      mocks.wifi.ipv6Info = { linkIpv6Address: 'fe80::1' };
      mocks.wifi.scanList = [
        { ssid: 'WeakAP', bssid: '11:11:11:11:11:11', rssi: -80, frequency: 2437, channelWidth: 0, supportedWifiCategory: 1, securityType: 3, capabilities: '' },
        { ssid: 'BadFreq', bssid: '22:22:22:22:22:22', rssi: -40, frequency: 3500, channelWidth: 0, supportedWifiCategory: 1, securityType: 3, capabilities: '' },
        { ssid: 'Home-5G', bssid: 'AA:BB:CC:DD:EE:01', rssi: -52, frequency: 5180, channelWidth: 2, supportedWifiCategory: 2, securityType: 4, capabilities: '' }
      ];

      state = await collector.collect(prev, false);
      assert.equal(mocks.wifi.scanCalls, 0, 'CRITICAL: getScanInfoList MUST NOT run without location permission');
      assert.equal(state.scanResults.length, 0);
      assert.equal(state.connected.isConnected, true);
      assert.equal(state.connected.ipv4Address, '192.168.1.10');
      assert.equal(state.connected.dnsServers, '192.168.1.1');
      assert.equal(state.connected.ipv6Address, 'fe80::1');
      assert.equal(state.connected.channel, 36);
      assert.equal(state.connected.bandwidthMhz, 80);

      // Permission granted -> scans, filters invalid freq, sorts by RSSI, matches securityType
      state = await collector.collect(state, true);
      assert.equal(mocks.wifi.scanCalls, 1);
      assert.equal(state.scanResults.length, 2);
      assert.equal(state.scanResults[0].ssid, 'Home-5G');
      assert.equal(state.scanResults[1].ssid, 'WeakAP');
      assert.equal(state.connected.securityType, 'WPA3-SAE');

      // Cap history at 32
      for (let i = 0; i < 36; i++) {
        state = await collector.collect(state, true);
      }
      assert.equal(state.history.length, 32);
    });

    await test('LocationGnssCollector: idempotent start/stop, satellite bitmasks & NMEA cap/clear', async () => {
      mocks.reset();
      let latest = null;
      const collector = new LocationGnssCollector((st) => { latest = st; });

      mocks.loc.lastLoc = { longitude: 116.397, latitude: 39.908, accuracy: 5.2, altitude: 43, direction: 90, speed: 1.5, timeStamp: 1700000000000 };
      collector.start();
      collector.start(); // must be idempotent
      assert.equal(mocks.loc.listeners.locationChange.length, 1);
      assert.equal(mocks.loc.listeners.satelliteStatusChange.length, 1);
      assert.equal(mocks.loc.listeners.nmeaMessage.length, 1);
      assert.equal(latest.latitude, 39.908);

      // Satellite bitmasks: 0b0111 = ephemeris(1) + almanac(2) + usedInFix(4), 0b0010 = almanac only
      mocks.loc.listeners.satelliteStatusChange[0]({
        satellitesNumber: 3,
        satelliteIds: [210, 5, 195],
        carrierToNoiseDensitys: [24, 38, 18],
        altitudes: [30, 60, 45],
        azimuths: [100, 200, 50],
        carrierFrequencies: [1561098000, 1575420000, 0],
        satelliteConstellation: [5, 1, 4], // BDS, GPS, QZSS
        satelliteAdditionalInfo: [0b0010, 0b0111, 0b0000]
      });
      assert.equal(latest.satellites.length, 3);
      // Sorted: usedInFix first (GPS #5)
      assert.equal(latest.satellites[0].svid, 5);
      assert.equal(latest.satellites[0].usedInFix, true);
      assert.equal(latest.satellites[0].hasEphemeris, true);
      assert.equal(latest.satellites[0].hasAlmanac, true);
      assert.equal(latest.satellites[1].constellation, GnssConstellation.BEIDOU);
      assert.equal(latest.satellites[1].hasAlmanac, true);
      assert.equal(latest.satellites[1].hasEphemeris, false);
      assert.equal(latest.satellites[1].usedInFix, false);
      assert.equal(latest.satellites[2].carrierFrequencyMhz, null);

      // NMEA blank trim, cap at 120, and clearNmea keeps satellites/fix
      mocks.loc.listeners.nmeaMessage[0]('   ');
      assert.equal(latest.nmeaLogs.length, 0);
      for (let i = 0; i < 130; i++) {
        mocks.loc.listeners.nmeaMessage[0](`$GNGGA,${i}`);
      }
      assert.equal(latest.nmeaLogs.length, 120);
      assert.equal(latest.nmeaLogs[119].sentence, '$GNGGA,129');

      collector.clearNmea();
      assert.equal(latest.nmeaLogs.length, 0);
      assert.equal(latest.satellites.length, 3);
      assert.equal(latest.latitude, 39.908);

      collector.stop();
      assert.equal(mocks.loc.listeners.locationChange.length, 0);
      assert.equal(mocks.loc.listeners.satelliteStatusChange.length, 0);
      assert.equal(mocks.loc.listeners.nmeaMessage.length, 0);
    });

    await test('DeviceInfoCollector: voltage normalization, storage clamping & battery fallback', async () => {
      mocks.reset();
      const collector = new DeviceInfoCollector();

      let dev = collector.collect('/data/files');
      assert.equal(dev.hardware.brand, 'HUAWEI');
      assert.equal(dev.hardware.storageTotalGb, 512);
      assert.equal(dev.hardware.storageUsedGb, 212);
      assert.equal(dev.battery.voltageVolts, 4.05); // µV -> V
      assert.equal(dev.battery.temperatureCelsius, 28.5);
      assert.equal(dev.battery.status, '放电中');
      assert.equal(dev.battery.health, '良好');
      assert.equal(dev.system.sdkApiVersion, 26);

      // mV normalization & empty filesDir
      mocks.dev.battery.voltage = 4200;
      dev = collector.collect('');
      assert.equal(dev.battery.voltageVolts, 4.2);
      assert.equal(dev.hardware.storageTotalGb, 0);

      // Exception fallback
      mocks.dev.throwBattery = true;
      dev = collector.collect('/data/files');
      assert.equal(dev.battery.status, '-');
    });

    await test('OfflineExporter: pasteboard, picker cancel/success, fallback & guaranteed FD close', async () => {
      mocks.reset();
      const okPaste = await OfflineExporter.copyToPasteboard('report text');
      assert.equal(okPaste.success, true);
      assert.equal(mocks.exp.pasteData.text, 'report text');

      mocks.exp.throwPaste = true;
      const failPaste = await OfflineExporter.copyToPasteboard('x');
      assert.equal(failPaste.success, false);

      // Picker cancel
      mocks.exp.pickerUris = [];
      const cancelRes = await OfflineExporter.saveWithPicker({ filesDir: '/tmp' }, 'abc');
      assert.equal(cancelRes.success, false);
      assert.equal(cancelRes.message, '已取消保存');

      // Picker success closes FD
      mocks.exp.pickerUris = ['file://out.txt'];
      const saveOk = await OfflineExporter.saveWithPicker({ filesDir: '/tmp' }, 'hello');
      assert.equal(saveOk.success, true);
      assert.equal(mocks.exp.closedFds.length, 1);

      // Write failure in picker closes FD AND falls back to sandbox (closing second FD)
      mocks.exp.closedFds = [];
      mocks.exp.throwWrite = true;
      const saveFail = await OfflineExporter.saveWithPicker({ filesDir: '/tmp' }, 'hello');
      assert.equal(saveFail.success, false);
      assert.equal(mocks.exp.closedFds.length, 2, 'Both picker FD and sandbox fallback FD must close on writeSync throw');

      // Sandbox success
      mocks.exp.throwWrite = false;
      mocks.exp.closedFds = [];
      const sbOk = OfflineExporter.saveToSandbox('/tmp', 'ok');
      assert.equal(sbOk.success, true);
      assert.equal(mocks.exp.closedFds.length, 1);
    });
  });

  // =========================================================================
  // Suite 9: UI Hierarchy, Layering, Back-Press Precedence & Canvas Runtime
  // =========================================================================
  await suite('Suite 9: UI Hierarchy, Layering (Z-Order), Back-Press & Canvas Draw Tests', async () => {
    const indexSrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');

    await test('Root Stack Z-order: main Column < bindSheet < MetricGuideOverlay < PrivacyPolicyOverlay', async () => {
      const buildSrc = indexSrc.slice(indexSrc.indexOf('\n  build() {'));
      const colPos = buildSrc.indexOf('Column() {');
      const settingsSheetPos = buildSrc.indexOf('this.SettingsSheetBuilder()');
      const nmeaSheetPos = buildSrc.indexOf('this.NmeaSheetBuilder()');
      const guidePos = buildSrc.indexOf('this.MetricGuideOverlay()');
      const privacyPos = buildSrc.indexOf('this.PrivacyPolicyOverlay()');

      assert.ok(colPos > 0 && settingsSheetPos > colPos && nmeaSheetPos > settingsSheetPos);
      assert.ok(guidePos > nmeaSheetPos, 'MetricGuideOverlay must sit above main UI and sheets');
      assert.ok(privacyPos > guidePos, 'PrivacyPolicyOverlay must be topmost layer in Stack');

      // Bottom tab switching covers all 4 AppTab values cleanly
      assert.ok(buildSrc.includes('this.activeTab === AppTab.CELLULAR'));
      assert.ok(buildSrc.includes('this.activeTab === AppTab.WIFI'));
      assert.ok(buildSrc.includes('this.activeTab === AppTab.LOCATION'));
      assert.ok(buildSrc.includes('else {'));
    });

    await test('onBackPress precedence blocks consent bypass and closes top overlay first', async () => {
      const m = indexSrc.match(/onBackPress\(\): boolean \{([\s\S]*?)\n  \}/);
      assert.ok(m, 'onBackPress method must exist');
      const fn = new Function(m[1]);

      // Unaccepted privacy gate consumes back press and stays visible
      const s1 = { showPrivacyDialog: true, privacyAccepted: false, showMetricGuide: true };
      assert.equal(fn.call(s1), true);
      assert.equal(s1.showPrivacyDialog, true);
      assert.equal(s1.showMetricGuide, true);

      // Accepted privacy dialog closes before MetricGuideOverlay
      const s2 = { showPrivacyDialog: true, privacyAccepted: true, showMetricGuide: true };
      assert.equal(fn.call(s2), true);
      assert.equal(s2.showPrivacyDialog, false);
      assert.equal(s2.showMetricGuide, true);

      // MetricGuideOverlay closes next
      assert.equal(fn.call(s2), true);
      assert.equal(s2.showMetricGuide, false);

      // Root page yields back press to OS
      assert.equal(fn.call(s2), false);
    });

    await test('Nested scroll safety, dialog maxHeight bounds, sheet clearance & all 13 card headers', async () => {
      assert.ok(indexSrc.includes('NestedScrollMode.SELF_FIRST'), 'NMEA inner Scroll must declare nestedScroll(SELF_FIRST)');
      assert.ok((indexSrc.match(/\.constraintSize\(\{ maxHeight: '86%' \}\)/g) || []).length === 2, 'Both overlay cards must bound maxHeight to 86%');
      assert.ok((indexSrc.match(/\.flexShrink\(1\)\s*\n\s*\.width\('100%'\)/g) || []).length >= 2, 'Both overlay inner Scrolls must flexShrink(1)');
      assert.ok(indexSrc.includes('padding({ right: 52 })') && indexSrc.includes('padding({ right: 56 })'), 'bindSheet titles must clear native close button');

      // Check every FreshSectionTitle invocation across all 4 view tabs has layoutWeight(1)
      let totalTitles = 0;
      for (const rel of [
        'entry/src/main/ets/components/CellularView.ets',
        'entry/src/main/ets/components/WifiView.ets',
        'entry/src/main/ets/components/LocationView.ets',
        'entry/src/main/ets/components/DeviceView.ets'
      ]) {
        const src = fs.readFileSync(path.join(REPO_ROOT, rel), 'utf8');
        for (const m of src.matchAll(/FreshSectionTitle\(\{[\s\S]*?\}\)\s*([\s\S]{0,40})/g)) {
          totalTitles++;
          assert.ok(m[1].includes('.layoutWeight(1)'), `FreshSectionTitle missing .layoutWeight(1) in ${rel}`);
        }
      }
      assert.equal(totalTitles, 13, `Expected 13 FreshSectionTitle card headers across 4 tabs, found ${totalTitles}`);
    });

    await test('All 3 Canvas components draw cleanly across edge cases (0x0, empty, 1pt, 35pts, dark/light, privacy)', async () => {
      // SignalTrendCanvas
      let ops = await runCanvasDraw('entry/src/main/ets/components/SignalTrendCanvas.ets', { values: [] }, 0, 0);
      assert.equal(ops.length, 0);
      ops = await runCanvasDraw('entry/src/main/ets/components/SignalTrendCanvas.ets', { values: [] }, 320, 140);
      assert.ok(ops.includes('fillText'));
      ops = await runCanvasDraw('entry/src/main/ets/components/SignalTrendCanvas.ets', { values: [-90], darkMode: true }, 320, 140);
      assert.ok(ops.includes('arc'));
      const manyPts = Array.from({ length: 35 }, (_, i) => -110 + (i % 25));
      ops = await runCanvasDraw('entry/src/main/ets/components/SignalTrendCanvas.ets', { values: manyPts, darkMode: false }, 320, 140);
      assert.ok(ops.includes('bezierCurveTo'));

      // WifiChannelCanvas
      const aps = [
        { ssid: 'Alpha', bssid: '11:22:33:44:55:01', rssi: -48, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'Alpha', bssid: '11:22:33:44:55:02', rssi: -55, frequencyMhz: 2412, channel: 1, bandwidthMhz: 40, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'Beta-5G-LongNetworkName', bssid: 'aa:bb:cc:dd:ee:01', rssi: -62, frequencyMhz: 5180, channel: 36, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: '', bssid: 'aa:bb:cc:dd:ee:02', rssi: -71, frequencyMhz: 6115, channel: 33, bandwidthMhz: 160, wifiStandard: 7, band: WifiBandFilter.BAND_6G, securityLabel: 'WPA3' }
      ];
      for (const band of [WifiBandFilter.ALL, WifiBandFilter.BAND_24G, WifiBandFilter.BAND_5G, WifiBandFilter.BAND_6G]) {
        for (const dark of [false, true]) {
          for (const mask of [false, true]) {
            const wOps = await runCanvasDraw('entry/src/main/ets/components/WifiChannelCanvas.ets', {
              accessPoints: aps, bandFilter: band, darkMode: dark, privacyMask: mask
            }, 340, 205);
            assert.ok(wOps.includes('clearRect'));
            assert.ok(wOps.includes('bezierCurveTo'));
          }
        }
      }
      const emptyWifiOps = await runCanvasDraw('entry/src/main/ets/components/WifiChannelCanvas.ets', {
        accessPoints: [], bandFilter: WifiBandFilter.BAND_6G
      }, 340, 205);
      assert.ok(emptyWifiOps.includes('fillText'));

      // SatelliteSkyPlotCanvas
      const sats = [
        { svid: 1, constellation: GnssConstellation.GPS, azimuthDeg: 0, elevationDeg: 90, cn0DbHz: 40, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
        { svid: 206, constellation: GnssConstellation.BEIDOU, azimuthDeg: 135, elevationDeg: 35, cn0DbHz: 32, carrierFrequencyMhz: 1561.1, hasAlmanac: true, hasEphemeris: true, usedInFix: false },
        { svid: 72, constellation: GnssConstellation.GLONASS, azimuthDeg: 270, elevationDeg: 0, cn0DbHz: 20, carrierFrequencyMhz: null, hasAlmanac: false, hasEphemeris: false, usedInFix: false }
      ];
      const satOpsLight = await runCanvasDraw('entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets', { satellites: sats, darkMode: false }, 250, 250);
      const satOpsDark = await runCanvasDraw('entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets', { satellites: sats, darkMode: true }, 250, 250);
      assert.ok(satOpsLight.includes('fillText') && satOpsDark.includes('fillText'));
    });
  });
} finally {
  fs.rmSync(stagedDir, { recursive: true, force: true });
}

console.log('\n========================================');
if (failures.length === 0) {
  console.log(`FUNCTIONAL & HIERARCHY TESTS PASSED: ${passed}/${total} passed (0 failed).`);
  console.log('========================================\n');
  process.exit(0);
} else {
  console.error(`FUNCTIONAL & HIERARCHY FAILURES: ${failures.length}/${total} failed.`);
  console.log('========================================\n');
  process.exit(1);
}
