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
  async getPrimarySlotId() {
    if (m().throwOn.primarySlot) throw new Error('primary slot fail');
    return m().defaultDataSlot;
  },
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
  const typeOnlyNames = new Set(['LocationUpdateHandler', 'NmeaFixInfo', 'SeriesStats', 'ChannelRating']);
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
    rect(x, y, w, h) { checkNums('rect', [x, y, w, h]); },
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
      if (!ops.textCalls) ops.textCalls = [];
      ops.textCalls.push({ txt, x, y });
    },
    createLinearGradient(x0, y0, x1, y1) {
      checkNums('createLinearGradient', [x0, y0, x1, y1]);
      return { addColorStop() {} };
    }
  };
}

// Helper: instantiate extracted ArkTS Canvas struct against mock ctx
function createCanvasRunner(relPath, stateProps, width, height) {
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
import { FreshTheme } from './entry/src/main/ets/theme/FreshTheme.ts';
import { SignalConverters } from './entry/src/main/ets/utils/SignalConverters.ts';
import { GnssConstellation, WifiBandFilter } from './entry/src/main/ets/model/SignalModels.ts';
import type { WifiAccessPoint, SatelliteInfo } from './entry/src/main/ets/model/SignalModels.ts';
import type { FreshPalette } from './entry/src/main/ets/theme/FreshTheme.ts';
export class CanvasRunner {
  ctx: any;
  isReady: boolean = true;
  isVisible: boolean = true;
  accessPoints: any[] = [];
  bandFilter: any = WifiBandFilter.ALL;
  privacyMask: boolean = false;
  darkMode: boolean = false;
  values: number[] = [];
  minValue: number = -125;
  maxValue: number = -60;
  gridLevels: number[] = [-65, -90, -115];
  unit: string = 'dBm';
  accentColor: string = '#0B7A70';
  refreshIntervalSec: number = 2;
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
    return runner;
  });
}

function runCanvasDraw(relPath, stateProps, width, height) {
  return createCanvasRunner(relPath, stateProps, width, height).then((runner) => {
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
      // Manual theme override must NOT pollute systemDarkMode
      storageMap.set('pref_themeMode', 'dark');
      mocks.envListener.onConfigurationUpdated({ colorMode: 1 });
      assert.equal(storageMap.get('systemDarkMode'), true, 'App-driven override must not overwrite systemDarkMode');
      storageMap.set('pref_themeMode', 'system');

      // Window stage lifecycle (including persisted keepScreenOn)
      let keepScreenOnArg = false;
      storageMap.set('pref_keepScreenOn', true);
      const fakeWin = {
        async setWindowSystemBarProperties(props) { mocks.windowProps = props; },
        async setWindowKeepScreenOn(enable) { keepScreenOnArg = enable; }
      };
      ability.onWindowStageCreate({
        async getMainWindow() { return fakeWin; },
        loadContent(page, cb) { mocks.loadedPage = page; cb({ code: 0 }); }
      });
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(storageMap.get('mainWindow'), fakeWin);
      assert.equal(mocks.loadedPage, 'pages/Index');
      assert.equal(mocks.windowProps.statusBarColor, '#122124'); // dark card
      assert.equal(keepScreenOnArg, true, 'EntryAbility must apply persisted pref_keepScreenOn when mainWindow resolves');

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

      // Error resilience & -1 default data slot fallback (must NOT falsely mark slot 0 as main card)
      mocks.cellular.throwOn.defaultSlot = true;
      mocks.cellular.throwOn.primarySlot = true;
      mocks.cellular.throwOn.netState = true;
      mocks.cellular.throwOn.signals = true;
      const safe = await collector.collectSlots(cur);
      assert.equal(safe.length, 2);
      assert.equal(safe[0].isDefaultData, false, 'Failed default slot lookup must fallback to -1');
      assert.equal(safe[1].isDefaultData, false);
      assert.equal(safe[0].regStateLabel, '未注册', 'Failed getNetworkState must NOT fabricate 正常服务');

      // Multi-entry signals array: prefer valid 5G NR entry over invalid index-0 LTE entry
      mocks.cellular.throwOn.netState = false;
      mocks.cellular.throwOn.signals = false;
      mocks.cellular.signals = [
        [{ signalType: 5, signalLevel: 1, dBm: 0 }, { signalType: 6, signalLevel: 9, dBm: -92 }],
        []
      ];
      const multi = await collector.collectSlots(cur);
      assert.equal(multi[0].servingCell.cellType, '5G NR');
      assert.equal(multi[0].servingCell.rsrp, -92);
      assert.equal(multi[0].servingCell.signalLevel, 4, 'signalLevel must clamp to [0, 4]');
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
        { ssid: 'BadRssi', bssid: '33:33:33:33:33:33', rssi: -127, frequency: 2412, channelWidth: 0, supportedWifiCategory: 1, securityType: 3, capabilities: '' },
        { ssid: 'Home-5G', bssid: 'AA:BB:CC:DD:EE:01', rssi: -52, frequency: 5180, channelWidth: 2, supportedWifiCategory: 2, securityType: 4, capabilities: '' }
      ];

      state = await collector.collect(prev, false);
      assert.equal(mocks.wifi.scanCalls, 0, 'CRITICAL: getScanInfoList MUST NOT run without location permission');
      assert.equal(state.scanResults.length, 0);
      assert.equal(state.connected.isConnected, true);
      assert.equal(state.connected.securityType, '-', 'Must not guess WPA2 / WPA3 without scan match');
      assert.equal(state.connected.ipv4Address, '192.168.1.10');
      assert.equal(state.connected.dnsServers, '192.168.1.1');
      assert.equal(state.connected.ipv6Address, 'fe80::1');
      assert.equal(state.connected.channel, 36);
      assert.equal(state.connected.bandwidthMhz, 80);

      // Permission granted -> scans, filters invalid freq & -127 RSSI, sorts by RSSI, matches securityType
      state = await collector.collect(state, true);
      assert.equal(mocks.wifi.scanCalls, 1);
      assert.equal(state.scanResults.length, 2);
      assert.equal(state.scanResults[0].ssid, 'Home-5G');
      assert.equal(state.scanResults[0].wifiStandard, 6);
      assert.equal(state.scanResults[1].ssid, 'WeakAP');
      assert.equal(state.scanResults[1].wifiStandard, 0, 'Unknown supportedWifiCategory on 2.4G must NOT fabricate Wi-Fi 4');
      assert.equal(state.connected.securityType, 'WPA3-SAE');

      // WifiStandard=7 is 802.11AD (WiGig), NOT Wi-Fi 7!
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, wifiStandard: 7 };
      const adState = await collector.collect(state, false);
      assert.equal(adState.connected.wifiStandard, 0);
      assert.equal(adState.connected.wifiStandardName, '802.11AD (WiGig)');

      // When matched scan AP has Wi-Fi 7 category (4) and linked.wifiStandard=0, upgrade to Wi-Fi 7
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, wifiStandard: 0 };
      mocks.wifi.scanList = [
        { ssid: 'Home-5G', bssid: 'AA:BB:CC:DD:EE:01', rssi: -52, frequency: 5180, channelWidth: 3, supportedWifiCategory: 4, securityType: 4, capabilities: '' }
      ];
      const w7State = await collector.collect(state, true);
      assert.equal(w7State.connected.wifiStandard, 7);
      assert.equal(w7State.connected.wifiStandardName, '802.11BE (Wi-Fi 7)');

      // Cap history at 32
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, wifiStandard: 6 };
      for (let i = 0; i < 36; i++) {
        state = await collector.collect(state, true);
      }
      assert.equal(state.history.length, 32);

      // Switching BSSID resets history to just the new AP sample
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, bssid: 'ff:ee:dd:cc:bb:aa', rssi: -60 };
      const switched = await collector.collect(state, false);
      assert.equal(switched.history.length, 1, 'BSSID change must clear old router RSSI history');

      // Invalid RSSI sentinel (-127) must sanitize to null and NOT append to history
      const prevHistLen = state.history.length;
      state.history = [{ timestampMs: 1, rssi: -55 }];
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, bssid: 'aa:bb:cc:dd:ee:01', rssi: -127 };
      state = await collector.collect(state, false);
      assert.equal(state.connected.rssi, null, 'RSSI -127 sentinel must sanitize to null');
      assert.equal(state.history.length, 1, 'Invalid RSSI must not pollute trend history');
      assert.ok(prevHistLen === 32);

      // Placeholder BSSID must NOT match scan APs or retain history across SSID changes
      mocks.wifi.scanList = [
        { ssid: 'Other', bssid: '00:00:00:00:00:00', rssi: -55, frequency: 5180, channelWidth: 2, supportedWifiCategory: 2, securityType: 1, capabilities: '' }
      ];
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, ssid: 'NetA', bssid: '00:00:00:00:00:00', rssi: -55 };
      const netA = await collector.collect(createEmptyWifiState(), true);
      assert.equal(netA.connected.securityType, '-', 'Placeholder zero MAC must not match scan securityType');
      assert.equal(netA.history.length, 1);
      mocks.wifi.linkedInfo = { ...mocks.wifi.linkedInfo, ssid: 'NetB', bssid: '00:00:00:00:00:00', rssi: -62 };
      const netB = await collector.collect(netA, false);
      assert.equal(netB.history.length, 1, 'Switching SSID with placeholder BSSID must reset RSSI history');

      // Disconnecting clears stale history
      mocks.wifi.connected = false;
      const offState = await collector.collect(state, false);
      assert.equal(offState.history.length, 0, 'Disconnected WiFi must clear stale history');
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
      assert.equal(latest.ttffMs, null, 'Cached getLastLocation must NOT set ttffMs');

      // NaN coordinates must be rejected; negative accuracy/speed & NaN altitude/direction must sanitize to null
      mocks.loc.listeners.locationChange[0]({ longitude: Number.NaN, latitude: 39.9, accuracy: 3, altitude: 10, direction: 0, speed: 0, timeStamp: 1700000000001 });
      assert.equal(latest.longitude, 116.397, 'NaN longitude must be ignored');
      mocks.loc.listeners.locationChange[0]({ longitude: 116.4, latitude: 39.91, accuracy: -5, altitude: Number.NaN, direction: Number.POSITIVE_INFINITY, speed: -2, timeStamp: 1700000000002 });
      assert.equal(latest.longitude, 116.4);
      assert.equal(latest.accuracyMeters, null);
      assert.equal(latest.altitudeMeters, null);
      assert.equal(latest.bearingDeg, null);
      assert.equal(latest.speedMps, null);
      assert.ok(typeof latest.ttffMs === 'number' && latest.ttffMs >= 0, 'First live locationChange must set ttffMs >= 0');
      const recordedTtff = latest.ttffMs;
      // Restore original fix for remaining assertions
      mocks.loc.listeners.locationChange[0](mocks.loc.lastLoc);
      assert.equal(latest.ttffMs, recordedTtff, 'Subsequent live fixes must keep original TTFF');

      // Satellite bitmasks: 0b0111 = ephemeris(1) + almanac(2) + usedInFix(4), 0b0010 = almanac only
      // Strong cn0 (38) WITHOUT bit 4 MUST have usedInFix=false (never fabricated!)
      mocks.loc.listeners.satelliteStatusChange[0]({
        satellitesNumber: 3,
        satelliteIds: [210, 5, 195],
        carrierToNoiseDensitys: [24, 38, 38],
        altitudes: [120, 60, Number.NaN],
        azimuths: [100, 200, -10],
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
      assert.equal(latest.satellites[1].elevationDeg, 90, 'Elevation must clamp to [-90, 90]');
      assert.equal(latest.satellites[1].hasAlmanac, true);
      assert.equal(latest.satellites[1].hasEphemeris, false);
      assert.equal(latest.satellites[1].usedInFix, false);
      assert.equal(latest.satellites[2].usedInFix, false, 'High cn0 without usedInFix bit must NOT fabricate usedInFix=true');
      assert.equal(latest.satellites[2].elevationDeg, 0);
      assert.equal(latest.satellites[2].azimuthDeg, 350);
      assert.equal(latest.satellites[2].carrierFrequencyMhz, null);

      // NMEA blank trim, checksum-verified DOP/fixMode parsing, cap at 120, and clearNmea keeps satellites/fix/DOP/TTFF
      const nmeaSign = (body) => {
        let x = 0;
        for (let i = 1; i < body.length; i++) x ^= body.charCodeAt(i);
        return `${body}*${x.toString(16).toUpperCase().padStart(2, '0')}`;
      };
      mocks.loc.listeners.nmeaMessage[0]('   ');
      assert.equal(latest.nmeaLogs.length, 0);
      mocks.loc.listeners.nmeaMessage[0](nmeaSign('$GNGSA,A,3,01,06,11,,,,,,,,,,2.3,1.4,1.8,1'));
      assert.equal(latest.fixModeLabel, '3D 定位');
      assert.equal(latest.pdop, 2.3);
      assert.equal(latest.hdop, 1.4);
      assert.equal(latest.vdop, 1.8);
      // Bad checksum must be logged in nmeaLogs without overwriting DOP/fixMode
      mocks.loc.listeners.nmeaMessage[0]('$GNGSA,A,1,,,,,,,,,,,,,9.9,9.9,9.9*00');
      assert.equal(latest.fixModeLabel, '3D 定位', 'Corrupted NMEA checksum must not overwrite fixModeLabel');
      assert.equal(latest.hdop, 1.4, 'Corrupted NMEA checksum must not overwrite HDOP');
      // Valid GGA updates HDOP only, preserving PDOP/VDOP/fixModeLabel
      mocks.loc.listeners.nmeaMessage[0](nmeaSign('$GPGGA,123519,4807.038,N,01131.000,E,1,08,0.9,545.4,M,46.9,M,,'));
      assert.equal(latest.hdop, 0.9);
      assert.equal(latest.pdop, 2.3);
      assert.equal(latest.vdop, 1.8);
      assert.equal(latest.fixModeLabel, '3D 定位');
      for (let i = 0; i < 130; i++) {
        mocks.loc.listeners.nmeaMessage[0](`$GNGGA,${i}`);
      }
      assert.equal(latest.nmeaLogs.length, 120);
      assert.equal(latest.nmeaLogs[119].sentence, '$GNGGA,129');

      collector.clearNmea();
      assert.equal(latest.nmeaLogs.length, 0);
      assert.equal(latest.satellites.length, 3);
      assert.equal(latest.latitude, 39.908);
      assert.equal(latest.fixModeLabel, '3D 定位');
      assert.equal(latest.hdop, 0.9);
      assert.equal(latest.pdop, 2.3);
      assert.equal(latest.vdop, 1.8);
      assert.equal(latest.ttffMs, recordedTtff);

      // Fallback SVID inference when satelliteConstellation is undefined
      mocks.loc.listeners.satelliteStatusChange[0]({
        satellitesNumber: 2,
        satelliteIds: [133, 999],
        carrierToNoiseDensitys: [25, 20],
        altitudes: [40, 30],
        azimuths: [180, 90],
        carrierFrequencies: [1575420000, 0]
      });
      assert.equal(latest.satellites.length, 2);
      const sbasSat = latest.satellites.find((s) => s.svid === 133);
      const otherSat = latest.satellites.find((s) => s.svid === 999);
      assert.equal(sbasSat.constellation, GnssConstellation.SBAS, 'SVID 120-158 must infer SBAS');
      assert.equal(otherSat.constellation, GnssConstellation.OTHER, 'Unknown SVID must infer OTHER, not GPS');

      // refreshLocationServiceEnabled propagates system Location switch toggles
      mocks.loc.enabled = false;
      collector.refreshLocationServiceEnabled();
      assert.equal(latest.locationServiceEnabled, false);
      mocks.loc.enabled = true;
      collector.refreshLocationServiceEnabled();
      assert.equal(latest.locationServiceEnabled, true);

      // Cold start with system Location OFF and no cached fix must emit locationServiceEnabled=false in start()
      let coldLatest = null;
      const coldCollector = new LocationGnssCollector((st) => { coldLatest = st; });
      mocks.loc.enabled = false;
      mocks.loc.lastLoc = null;
      coldCollector.start();
      assert.ok(coldLatest !== null, 'start() must emit initial locationServiceEnabled state even without cached fix');
      assert.equal(coldLatest.locationServiceEnabled, false, 'Cold start with Location OFF must emit false');
      assert.equal(coldLatest.ttffMs, null);
      coldCollector.stop();

      // Resume after toggling Location ON with no cached fix must also emit true and measure fresh TTFF
      mocks.loc.enabled = true;
      coldCollector.start();
      assert.equal(coldLatest.locationServiceEnabled, true, 'Resume with Location ON must emit true');
      mocks.loc.listeners.locationChange[mocks.loc.listeners.locationChange.length - 1]({
        longitude: 120.1, latitude: 30.2, accuracy: 6, altitude: 10, direction: 0, speed: 0, timeStamp: Date.now()
      });
      assert.ok(typeof coldLatest.ttffMs === 'number' && coldLatest.ttffMs >= 0, 'Restarted collector must still record TTFF on first live fix');
      coldCollector.stop();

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
      assert.equal(dev.battery.status, '充电禁用');
      assert.equal(dev.battery.health, '良好');
      assert.equal(dev.system.sdkApiVersion, 26);

      // SOC clamping (>100 -> 100, <0 -> 0, NaN -> 0) & NaN display/storage/battery/sdk guards
      const prevTech = mocks.dev.battery.technology;
      mocks.dev.battery.technology = '';
      mocks.dev.battery.batterySOC = 120;
      const highSoc = collector.collect('/data/files');
      assert.equal(highSoc.battery.levelPercent, 100);
      assert.equal(highSoc.battery.technology, '-');
      mocks.dev.battery.technology = prevTech;
      mocks.dev.battery.batterySOC = -5;
      assert.equal(collector.collect('/data/files').battery.levelPercent, 0);
      mocks.dev.battery.batterySOC = Number.NaN;
      mocks.dev.battery.voltage = -1;
      mocks.dev.battery.batteryTemperature = Number.NaN;
      mocks.dev.battery.nowCurrent = Number.NaN;
      mocks.dev.display = { width: 0, height: 0, densityDPI: 0, xDPI: 0, yDPI: 0, refreshRate: 0 };
      mocks.dev.totalBytes = Number.NaN;
      mocks.dev.deviceInfo.sdkApiVersion = Number.NaN;
      const sanitized = collector.collect('/data/files');
      assert.equal(sanitized.battery.levelPercent, 0);
      assert.equal(sanitized.battery.voltageVolts, 0);
      assert.equal(sanitized.battery.temperatureCelsius, 0);
      assert.equal(sanitized.battery.nowCurrentMa, '-');
      assert.equal(sanitized.hardware.screenResolution, '-');
      assert.equal(sanitized.hardware.maxRefreshRateHz, '-');
      assert.equal(sanitized.hardware.storageTotalGb, 0);
      assert.equal(sanitized.system.sdkApiVersion, 0);
      mocks.dev.battery.batterySOC = 78;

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

      // Persistent animated Tabs cover all 4 AppTab values cleanly without destroy/rebuild
      assert.ok(buildSrc.includes('Tabs({ barPosition: BarPosition.End, index: $$this.tabsIndex, controller: this.tabsController })'));
      assert.equal((buildSrc.match(/TabContent\(\)\s*\{/g) || []).length, 4, 'Tabs must contain exactly 4 TabContent views');
      assert.ok(buildSrc.includes('.barHeight(0)') && buildSrc.includes('.scrollable(false)') && buildSrc.includes('.animationDuration(200)'));
      assert.ok(buildSrc.includes('.clip(true)'), 'Tabs must clip horizontal slide transitions');
      assert.ok(buildSrc.includes('.onAnimationStart('), 'Tabs must sync activeTab in onAnimationStart');
      assert.ok(buildSrc.includes('isActive: this.activeTab === AppTab.CELLULAR'));
      assert.ok(buildSrc.includes('isActive: this.activeTab === AppTab.WIFI'));
      assert.ok(buildSrc.includes('isActive: this.activeTab === AppTab.LOCATION'));
      assert.ok(buildSrc.includes('CellularView({') && buildSrc.includes('WifiView({') && buildSrc.includes('LocationView({') && buildSrc.includes('DeviceView({'));
      assert.ok(buildSrc.includes('this.activeTab === AppTab.CELLULAR'));
      assert.ok(buildSrc.includes('this.activeTab === AppTab.WIFI'));
      assert.ok(buildSrc.includes('this.activeTab === AppTab.LOCATION'));
      assert.ok(buildSrc.includes('this.activeTab === AppTab.DEVICE'));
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
      assert.ok((indexSrc.match(/\.constraintSize\(\{ maxWidth: 460, maxHeight: '86%' \}\)/g) || []).length === 2, 'Both overlay cards must bound maxWidth to 460 and maxHeight to 86%');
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

    await test('All 4 Canvas components draw cleanly across edge cases (0x0, empty, 1pt, 35pts, dark/light, privacy)', async () => {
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
      ops = await runCanvasDraw('entry/src/main/ets/components/SignalTrendCanvas.ets', { values: [Number.NaN, -88, Number.POSITIVE_INFINITY, -92], darkMode: false }, 320, 140);
      assert.ok(ops.includes('bezierCurveTo'));

      // WifiChannelCanvas
      const aps = [
        { ssid: 'Alpha', bssid: '11:22:33:44:55:01', rssi: -48, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'Alpha', bssid: '11:22:33:44:55:02', rssi: -55, frequencyMhz: 2412, channel: 1, bandwidthMhz: 40, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'NanRssi', bssid: '11:22:33:44:55:03', rssi: Number.NaN, frequencyMhz: 2437, channel: 6, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' },
        { ssid: 'Beta-5G-LongNetworkName', bssid: 'aa:bb:cc:dd:ee:01', rssi: -62, frequencyMhz: 5180, channel: 36, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA3' },
        { ssid: 'SixG-Ch1', bssid: 'aa:bb:cc:dd:ee:03', rssi: -58, frequencyMhz: 5955, channel: 1, bandwidthMhz: 160, wifiStandard: 7, band: WifiBandFilter.BAND_6G, securityLabel: 'WPA3' },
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

      // Dense >9-channel axis: verify X-axis tick labels maintain >=30px spacing (minTickGap)
      const denseAps = [];
      for (let ch = 1; ch <= 13; ch++) {
        denseAps.push({
          ssid: `CH${ch}`, bssid: `11:22:33:44:55:${String(ch).padStart(2, '0')}`,
          rssi: -50 - ch, frequencyMhz: 2407 + ch * 5, channel: ch, bandwidthMhz: 20,
          wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2'
        });
      }
      const denseOps = await runCanvasDraw('entry/src/main/ets/components/WifiChannelCanvas.ets', {
        accessPoints: denseAps, bandFilter: WifiBandFilter.BAND_24G, darkMode: false, privacyMask: false
      }, 340, 205);
      const maxY = Math.max(...(denseOps.textCalls || []).map((t) => t.y));
      const xTicks = (denseOps.textCalls || []).filter((t) => t.y === maxY).sort((a, b) => a.x - b.x);
      assert.ok(xTicks.length >= 2 && xTicks.length <= 10, `Unexpected dense X-axis tick count: ${xTicks.length}`);
      for (let i = 1; i < xTicks.length; i++) {
        assert.ok(xTicks[i].x - xTicks[i - 1].x >= 30, `X-axis ticks overlap: ${xTicks[i - 1].txt}@${xTicks[i - 1].x} vs ${xTicks[i].txt}@${xTicks[i].x}`);
      }

      // Stacked strong AP clusters on CH1 must NOT overlap labels at the top ceiling (y=12)
      const stackedAps = [];
      for (let k = 0; k < 6; k++) {
        stackedAps.push({
          ssid: `Strong-${k}`, bssid: `22:33:44:55:66:${String(k).padStart(2, '0')}`,
          rssi: -34 - k, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20,
          wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2'
        });
      }
      const stackedOps = await runCanvasDraw('entry/src/main/ets/components/WifiChannelCanvas.ets', {
        accessPoints: stackedAps, bandFilter: WifiBandFilter.BAND_24G, darkMode: false, privacyMask: false
      }, 340, 205);
      const apLabels = (stackedOps.textCalls || []).filter((t) => t.txt.startsWith('Strong-'));
      assert.ok(apLabels.length >= 1 && apLabels.length < 6, `Expected ceiling-colliding labels to be skipped, got ${apLabels.length}`);
      for (let i = 0; i < apLabels.length; i++) {
        for (let j = i + 1; j < apLabels.length; j++) {
          const overlap = Math.abs(apLabels[i].x - apLabels[j].x) < 46 && Math.abs(apLabels[i].y - apLabels[j].y) < 12;
          assert.ok(!overlap, `Stacked AP labels overlap: ${apLabels[i].txt}@(${apLabels[i].x},${apLabels[i].y}) vs ${apLabels[j].txt}@(${apLabels[j].x},${apLabels[j].y})`);
        }
      }

      // SatelliteSkyPlotCanvas (covers all 7 GnssConstellation variants incl. QZSS, SBAS & OTHER)
      const sats = [
        { svid: 1, constellation: GnssConstellation.GPS, azimuthDeg: 0, elevationDeg: 90, cn0DbHz: 40, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
        { svid: 206, constellation: GnssConstellation.BEIDOU, azimuthDeg: 135, elevationDeg: 35, cn0DbHz: 32, carrierFrequencyMhz: 1561.1, hasAlmanac: true, hasEphemeris: true, usedInFix: false },
        { svid: 72, constellation: GnssConstellation.GLONASS, azimuthDeg: 270, elevationDeg: 0, cn0DbHz: 20, carrierFrequencyMhz: null, hasAlmanac: false, hasEphemeris: false, usedInFix: false },
        { svid: 11, constellation: GnssConstellation.GALILEO, azimuthDeg: 45, elevationDeg: 60, cn0DbHz: 36, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
        { svid: 193, constellation: GnssConstellation.QZSS, azimuthDeg: 90, elevationDeg: 50, cn0DbHz: 30, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
        { svid: 133, constellation: GnssConstellation.SBAS, azimuthDeg: 180, elevationDeg: 45, cn0DbHz: 28, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: false, usedInFix: false },
        { svid: 99, constellation: GnssConstellation.OTHER, azimuthDeg: 315, elevationDeg: 25, cn0DbHz: 24, carrierFrequencyMhz: null, hasAlmanac: false, hasEphemeris: false, usedInFix: false }
      ];
      const satOpsLight = await runCanvasDraw('entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets', { satellites: sats, darkMode: false }, 250, 250);
      const satOpsDark = await runCanvasDraw('entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets', { satellites: sats, darkMode: true }, 250, 250);
      assert.ok(satOpsLight.includes('fillText') && satOpsDark.includes('fillText'));

      // SatelliteBarChartCanvas (0x0, empty, 1 sat, 30 sats incl. NaN, dark/light, widths 200/320/480)
      let barOps = await runCanvasDraw('entry/src/main/ets/components/SatelliteBarChartCanvas.ets', { satellites: [] }, 0, 0);
      assert.equal(barOps.length, 0);
      barOps = await runCanvasDraw('entry/src/main/ets/components/SatelliteBarChartCanvas.ets', { satellites: [] }, 320, 190);
      assert.ok(barOps.includes('fillText'));
      barOps = await runCanvasDraw('entry/src/main/ets/components/SatelliteBarChartCanvas.ets', { satellites: [sats[0]], darkMode: true }, 320, 190);
      assert.ok(barOps.includes('rect') && barOps.includes('fill'));
      const manySats = [];
      for (let i = 0; i < 30; i++) {
        manySats.push({
          svid: 1 + i,
          constellation: i % 3 === 0 ? GnssConstellation.GPS : (i % 3 === 1 ? GnssConstellation.BEIDOU : GnssConstellation.GALILEO),
          azimuthDeg: (i * 23) % 360,
          elevationDeg: 10 + (i * 7) % 75,
          cn0DbHz: i === 5 ? Number.NaN : 18 + (i % 30),
          carrierFrequencyMhz: 1575.42,
          hasAlmanac: true,
          hasEphemeris: true,
          usedInFix: i % 2 === 0
        });
      }
      for (const w of [200, 320, 480]) {
        for (const dark of [false, true]) {
          barOps = await runCanvasDraw('entry/src/main/ets/components/SatelliteBarChartCanvas.ets', { satellites: manySats, darkMode: dark }, w, 190);
          assert.ok(barOps.includes('rect') && barOps.includes('stroke') && barOps.includes('fillText'));
        }
      }
    });

    await test('All 4 Canvas components skip draw while invisible and flush deferred redraw on return', async () => {
      const cases = [
        ['entry/src/main/ets/components/SignalTrendCanvas.ets', { values: [-90, -85], isVisible: false }, 320, 140],
        ['entry/src/main/ets/components/WifiChannelCanvas.ets', {
          accessPoints: [{ ssid: 'Test', bssid: '11:22:33:44:55:01', rssi: -52, frequencyMhz: 2412, channel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2' }],
          bandFilter: WifiBandFilter.BAND_24G,
          isVisible: false
        }, 340, 205],
        ['entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets', {
          satellites: [{ svid: 1, constellation: GnssConstellation.GPS, azimuthDeg: 90, elevationDeg: 45, cn0DbHz: 35, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true }],
          isVisible: false
        }, 250, 250],
        ['entry/src/main/ets/components/SatelliteBarChartCanvas.ets', {
          satellites: [{ svid: 1, constellation: GnssConstellation.GPS, azimuthDeg: 90, elevationDeg: 45, cn0DbHz: 35, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true }],
          isVisible: false
        }, 320, 190]
      ];
      for (const [rel, props, w, h] of cases) {
        const runner = await createCanvasRunner(rel, props, w, h);
        runner.onRedrawNeeded();
        assert.equal(runner.ctx.ops.length, 0, `${rel} must not draw while isVisible=false`);
        assert.equal(runner.needsRedraw, true, `${rel} must mark needsRedraw=true while invisible`);
        // Calling onVisibilityChanged while still hidden must stay idle
        runner.onVisibilityChanged();
        assert.equal(runner.ctx.ops.length, 0, `${rel} must stay idle until isVisible becomes true`);
        // Returning to visible flushes the deferred draw exactly once
        runner.isVisible = true;
        runner.onVisibilityChanged();
        assert.equal(runner.needsRedraw, false, `${rel} must clear needsRedraw after deferred draw`);
        assert.ok(runner.ctx.ops.length > 0, `${rel} must execute deferred draw on becoming visible`);
      }
    });
  });

  // =========================================================================
  // Suite 10: Index.ets State Machine Logic & Exhaustive Regression Guards
  // =========================================================================
  await suite('Suite 10: Index.ets Runtime Logic, ForEach Reactivity, Accessibility & Doc Sync', async () => {
    const indexSrc = fs.readFileSync(path.join(REPO_ROOT, 'entry/src/main/ets/pages/Index.ets'), 'utf8');

    const loadIndexHarness = async () => {
      const startMarker = 'struct Index {';
      const builderMarker = '\n  @Builder\n  SettingsSheetBuilder()';
      const startIdx = indexSrc.indexOf(startMarker);
      const endIdx = indexSrc.indexOf(builderMarker, startIdx);
      assert.ok(startIdx >= 0 && endIdx > startIdx, 'Could not slice Index methods');
      const body = indexSrc
        .slice(startIdx + startMarker.length, endIdx)
        .replace(/^\s*@State\s+/gm, '  ')
        .replace(/^\s*@StorageProp\([^)]*\)\s*@Watch\([^)]*\)\s*/gm, '  ')
        .replace(/^\s*private\s+/gm, '  ')
        .replace(/\s+as\s+common\.UIAbilityContext/g, '');

      const harnessCode = `
import { FreshTheme } from './entry/src/main/ets/theme/FreshTheme.ts';
import { createEmptySimSlot, createEmptyWifiState, createEmptyLocationState, createEmptyDeviceState, createDefaultSettings } from './entry/src/main/ets/model/SignalModels.ts';
import { OfflineExporter } from './entry/src/main/ets/utils/OfflineExporter.ts';
import { SignalConverters } from './entry/src/main/ets/utils/SignalConverters.ts';
import { ConfigurationConstant } from './kits/ability.ts';
const AppTab = { CELLULAR: 0, WIFI: 1, LOCATION: 2, DEVICE: 3 };
const CellularMetricType = { RSRP: 'RSRP' };
const WifiBandFilter = { ALL: 'ALL' };
const WifiListMode = { AP: 'AP' };
const LocationChartMode = { SKYPLOT: 'SKY', BAR: 'BAR' };
class TabsController {
  changeIndex(i: number) {
    globalThis.__INDEX_TEST__.tabChanges = (globalThis.__INDEX_TEST__.tabChanges || []).concat([i]);
  }
}
const PersistentStorage = { persistProp(_k: string, _v: any) {} };
const bundleManager = { BundleFlag: { GET_BUNDLE_INFO_WITH_APPLICATION: 1 }, getBundleInfoForSelfSync() { return { appInfo: { accessTokenId: 1 } }; } };
const abilityAccessCtrl = {
  GrantStatus: { PERMISSION_GRANTED: 0, PERMISSION_DENIED: -1 },
  createAtManager() { return globalThis.__INDEX_TEST__.atManager; }
};
class CellularCollector { async collectSlots(prev: any) { return globalThis.__INDEX_TEST__.collectSlots(prev); } }
class WifiCollector { async collect(prev: any, perm: boolean) { return globalThis.__INDEX_TEST__.collectWifi(prev, perm); } }
class DeviceInfoCollector { collect(dir: string) { return globalThis.__INDEX_TEST__.collectDevice(dir); } }
class LocationGnssCollector {
  cb: any;
  constructor(cb: any) { this.cb = cb; globalThis.__INDEX_TEST__.locCollectorCreated++; }
  start() { globalThis.__INDEX_TEST__.locStartCalls++; }
  stop() { globalThis.__INDEX_TEST__.locStopCalls++; }
  clearNmea() { globalThis.__INDEX_TEST__.locClearCalls++; }
  refreshLocationServiceEnabled() { globalThis.__INDEX_TEST__.locRefreshCalls = (globalThis.__INDEX_TEST__.locRefreshCalls || 0) + 1; }
}
export class IndexHarness {
  getUIContext() {
    return {
      getHostContext: () => globalThis.__INDEX_TEST__.ctx,
      getPromptAction: () => ({ showToast: (o: any) => globalThis.__INDEX_TEST__.toasts.push(o.message) })
    };
  }
${body}
}
`;
      const outPath = path.join(stagedDir, 'index_harness.ts');
      fs.writeFileSync(outPath, harnessCode, 'utf8');
      const mod = await import(pathToFileURL(outPath).href);
      return mod.IndexHarness;
    };

    const IndexHarness = await loadIndexHarness();

    await test('Index.ets privacy flow, sampleAllOnce gating, mid-flight withdrawal & permission branches', async () => {
      mocks.reset();
      const t = globalThis.__INDEX_TEST__ = {
        toasts: [],
        colorModes: [],
        terminated: 0,
        locCollectorCreated: 0,
        locStartCalls: 0,
        locStopCalls: 0,
        locClearCalls: 0,
        ctx: {
          filesDir: '/data/files',
          config: { colorMode: 1 }, // LIGHT
          getApplicationContext: () => ({ setColorMode: (m) => t.colorModes.push(m) }),
          terminateSelf: async () => { t.terminated++; }
        },
        atManager: {
          checkAccessTokenSync: () => -1,
          requestPermissionsFromUser: async () => ({ authResults: [-1, -1], dialogShownResults: [true, true] }),
          requestPermissionOnSetting: async () => [0, 0]
        },
        collectSlots: async (prev) => prev.map((s) => ({ ...s, carrierName: 'Synced' })),
        collectWifi: async (prev) => ({ ...prev, wifiEnabled: true }),
        collectDevice: () => createEmptyDeviceState()
      };

      const app = new IndexHarness();
      app.loadPersistedPreferences();
      assert.equal(app.privacyAccepted, false);
      assert.equal(app.showPrivacyDialog, true);

      // Must NOT sample before consent
      await app.sampleAllOnce();
      assert.equal(app.simSlots[0].carrierName, '未插卡');

      // Accept privacy -> creates collector, starts polling, samples
      app.acceptPrivacyPolicy();
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(app.privacyAccepted, true);
      assert.equal(app.showPrivacyDialog, false);
      assert.equal(t.locCollectorCreated, 1);
      assert.equal(app.simSlots[0].carrierName, 'Synced');

      // Frozen mode blocks state mutation
      app.toggleFreeze();
      t.collectSlots = async (prev) => prev.map((s) => ({ ...s, carrierName: 'WhileFrozen' }));
      await app.sampleAllOnce();
      assert.equal(app.simSlots[0].carrierName, 'Synced', 'Frozen state must not overwrite UI snapshot');
      app.toggleFreeze();

      // Re-entrancy guard blocks overlapping sampleAllOnce
      app.isSampling = true;
      await app.sampleAllOnce();
      assert.equal(app.simSlots[0].carrierName, 'Synced');
      app.isSampling = false;

      // Mid-flight withdrawal clears in-memory state and discards async snapshot
      let releaseSlots;
      t.collectSlots = () => new Promise((res) => { releaseSlots = res; });
      const prevWithdrawStops = t.locStopCalls;
      const pendingSample = app.sampleAllOnce();
      app.showSettingsSheet = true;
      app.showNmeaSheet = true;
      app.showMetricGuide = true;
      app.wifiSearchQuery = 'Office';
      app.withdrawPrivacyConsentAndExit();
      releaseSlots([createEmptySimSlot(0), createEmptySimSlot(1)].map((s) => ({ ...s, carrierName: 'LeakedAfterWithdraw' })));
      await pendingSample;
      assert.equal(app.privacyAccepted, false);
      assert.equal(app.hasLocationPermission, false);
      assert.equal(app.wifiSearchQuery, '', 'withdrawPrivacyConsentAndExit must clear wifiSearchQuery');
      assert.equal(app.showSettingsSheet, false);
      assert.equal(app.showNmeaSheet, false);
      assert.equal(app.showMetricGuide, false);
      assert.equal(app.showPrivacyDialog, true);
      assert.equal(t.locStopCalls, prevWithdrawStops + 1, 'withdrawPrivacyConsentAndExit must stop locationCollector');
      assert.equal(app.locationCollector, null, 'withdrawPrivacyConsentAndExit must discard collector instance');
      assert.equal(t.terminated, 1);
      assert.equal(storageMap.get('pref_privacyAccepted'), false);
      assert.equal(app.simSlots[0].carrierName, '未插卡', 'Withdrawal must clear in-memory data and discard async snapshot');

      // Permission request ignored when privacy not accepted
      await app.requestLocationPermission();
      assert.equal(app.hasLocationPermission, false);

      // Re-accept & flush initial async sampleAllOnce before fault-isolation checks
      t.collectSlots = async (prev) => prev;
      app.acceptPrivacyPolicy();
      await new Promise((r) => setTimeout(r, 0));
      // Fault isolation: WiFi rejection must NOT drop Cellular update, and vice versa
      t.collectSlots = async (prev) => prev.map((s) => ({ ...s, carrierName: 'CellOk' }));
      t.collectWifi = async () => { throw new Error('wifi boom'); };
      await app.sampleAllOnce();
      assert.equal(app.simSlots[0].carrierName, 'CellOk', 'WiFi failure must not block cellular state update');
      t.collectSlots = async () => { throw new Error('cell boom'); };
      t.collectWifi = async (prev) => ({ ...prev, wifiEnabled: true });
      await app.sampleAllOnce();
      assert.equal(app.wifiState.wifiEnabled, true, 'Cellular failure must not block WiFi state update');
      t.collectSlots = async (prev) => prev;
      t.collectWifi = async (prev) => prev;
      const prevDenyStops = t.locStopCalls;
      await app.requestLocationPermission();
      assert.equal(app.hasLocationPermission, false);
      assert.ok(t.locStopCalls > prevDenyStops);

      // dialogShown=false -> falls back to requestPermissionOnSetting -> granted
      t.atManager.requestPermissionsFromUser = async () => ({ authResults: [-1, -1], dialogShownResults: [false, false] });
      await app.requestLocationPermission();
      assert.equal(app.hasLocationPermission, true);
      assert.ok(t.locStartCalls >= 1);

      // Revoking location permission in System Settings must stop locationCollector immediately
      const prevStops = t.locStopCalls;
      t.atManager.checkAccessTokenSync = () => -1;
      app.checkLocationPermission();
      assert.equal(app.hasLocationPermission, false);
      assert.equal(t.locStopCalls, prevStops + 1, 'Revoked permission must call locationCollector.stop()');

      // Cleanup polling timer
      app.stopPollingTimer();
    });

    await test('Index.ets theme switching (system revert), toggles, refresh interval, coordinates & NMEA actions', async () => {
      mocks.reset();
      const t = globalThis.__INDEX_TEST__ = {
        toasts: [],
        colorModes: [],
        themeModeAtSetColor: [],
        terminated: 0,
        locCollectorCreated: 0,
        locStartCalls: 0,
        locStopCalls: 0,
        locClearCalls: 0,
        ctx: {
          filesDir: '/data/files',
          config: { colorMode: 1 }, // LIGHT
          getApplicationContext: () => ({
            setColorMode: (m) => {
              t.colorModes.push(m);
              t.themeModeAtSetColor.push(storageMap.get('pref_themeMode'));
            }
          }),
          terminateSelf: async () => { t.terminated++; }
        },
        atManager: { checkAccessTokenSync: () => -1 },
        collectSlots: async (prev) => prev,
        collectWifi: async (prev) => prev,
        collectDevice: () => createEmptyDeviceState()
      };

      const app = new IndexHarness();
      app.loadPersistedPreferences();
      app.privacyAccepted = true;
      app.locationCollector = {
        start() {},
        stop() {},
        clearNmea() { t.locClearCalls++; },
        refreshLocationServiceEnabled() { t.locRefreshCalls = (t.locRefreshCalls || 0) + 1; }
      };

      // Force dark -> then revert to system while system config is LIGHT (must NOT stick on stale dark!)
      app.setThemeMode('dark');
      assert.equal(app.themeMode, 'dark');
      assert.equal(app.settings.darkMode, true);
      assert.equal(storageMap.get('pref_themeMode'), 'dark');
      storageMap.set('systemDarkMode', true); // simulate stale cached flag
      t.ctx.config.colorMode = 1; // actual system colorMode is LIGHT
      app.setThemeMode('system');
      assert.equal(app.themeMode, 'system');
      assert.equal(storageMap.get('pref_themeMode'), 'system');
      assert.equal(storageMap.get('systemDarkMode'), false, 'Reverting to system must refresh AppStorage systemDarkMode from ctx.config.colorMode');
      assert.equal(app.settings.darkMode, false);

      // toggleDarkMode, togglePrivacyMask, updateRefreshInterval
      t.themeModeAtSetColor = [];
      app.toggleDarkMode();
      assert.equal(app.themeMode, 'dark');
      assert.equal(app.settings.darkMode, true);
      assert.equal(t.themeModeAtSetColor[0], 'dark', 'toggleDarkMode must persist pref_themeMode before invoking setColorMode');
      app.togglePrivacyMask();
      assert.equal(app.settings.privacyMaskEnabled, true);
      app.updateRefreshInterval(5);
      assert.equal(app.settings.refreshIntervalSec, 5);

      // onPageShow must reapply keepScreenOn to mainWindow and refresh locationServiceEnabled
      const keepCalls = [];
      storageMap.set('mainWindow', {
        async setWindowSystemBarProperties() {},
        async setWindowKeepScreenOn(enable) { keepCalls.push(enable); }
      });
      app.settings = { ...app.settings, keepScreenOn: true };
      app.onPageShow();
      assert.deepEqual(keepCalls, [true], 'onPageShow must reapply keepScreenOn to mainWindow');
      assert.equal(t.locRefreshCalls, 1, 'onPageShow must refresh locationServiceEnabled');
      storageMap.delete('mainWindow');
      app.stopPollingTimer();

      // Coordinates copy respects privacyMaskEnabled
      await app.handleCopyCoordinates();
      assert.equal(mocks.exp.pasteData, null);
      app.locationState = { ...createEmptyLocationState(), longitude: 116.3971234, latitude: 39.9085678 };
      await app.handleCopyCoordinates();
      assert.equal(mocks.exp.pasteData.text, '116.******, 39.******');
      app.togglePrivacyMask();
      await app.handleCopyCoordinates();
      assert.equal(mocks.exp.pasteData.text, '116.397123, 39.908568');

      // NMEA copy & clear
      mocks.exp.pasteData = null;
      await app.handleCopyNmea();
      assert.equal(mocks.exp.pasteData, null);
      app.locationState = {
        ...app.locationState,
        hdop: 1.1,
        pdop: 2.2,
        vdop: 1.6,
        fixModeLabel: '3D 定位',
        ttffMs: 1800,
        nmeaLogs: [
          { timestampMs: 1000, sentence: '$GNGGA,1' },
          { timestampMs: 1000, sentence: '$GNRMC,2' }
        ]
      };
      await app.handleCopyNmea();
      assert.equal(mocks.exp.pasteData.text, '$GNGGA,1\n$GNRMC,2');
      app.handleClearNmea();
      assert.equal(app.locationState.nmeaLogs.length, 0);
      assert.equal(app.locationState.hdop, 1.1);
      assert.equal(app.locationState.pdop, 2.2);
      assert.equal(app.locationState.vdop, 1.6);
      assert.equal(app.locationState.fixModeLabel, '3D 定位');
      assert.equal(app.locationState.ttffMs, 1800);
      assert.equal(t.locClearCalls, 1);

      // Smoothness runtime: switchTab, NMEA background deferral + immediate flush, visible coalescing, deviceState diffing
      t.tabChanges = [];
      app.switchTab(0);
      assert.deepEqual(t.tabChanges, [], 'Same-tab switch must not invoke changeIndex');
      app.switchTab(1);
      assert.equal(app.activeTab, 1);
      assert.deepEqual(t.tabChanges, [1]);
      assert.equal(app.tabFromIndex(2), 2);
      assert.equal(app.tabFromIndex(3), 3);
      assert.equal(app.tabFromIndex(99), 0);

      // While on WiFi tab, NMEA-only updates defer into pendingLocationState without mutating locationState
      app.applyIncomingLocation({ ...app.locationState, nmeaLogs: [{ timestampMs: 2000, sentence: '$GNRMC,BG' }] });
      assert.equal(app.locationState.nmeaLogs.length, 0, 'Background NMEA-only burst must not churn UI state');
      assert.ok(app.pendingLocationState !== null);
      // Coordinate change flushes immediately even on background tab
      app.applyIncomingLocation({ ...app.locationState, latitude: 31.23, longitude: 121.47, nmeaLogs: [{ timestampMs: 2001, sentence: '$GNRMC,FIX' }] });
      assert.equal(app.locationState.latitude, 31.23);
      assert.equal(app.locationState.nmeaLogs.length, 1);
      // Defer again, then switch to LOCATION tab -> must flush immediately
      app.applyIncomingLocation({ ...app.locationState, nmeaLogs: [{ timestampMs: 2002, sentence: '$GNRMC,A' }, { timestampMs: 2003, sentence: '$GNRMC,B' }] });
      assert.equal(app.locationState.nmeaLogs.length, 1);
      app.switchTab(2);
      assert.equal(app.locationState.nmeaLogs.length, 2, 'Switching to LOCATION tab must flush pending NMEA snapshot');
      // Rapid visible NMEA-only updates coalesce into a single 250ms trailing flush
      app.applyIncomingLocation({ ...app.locationState, nmeaLogs: [{ timestampMs: 2004, sentence: '$GNRMC,C' }] });
      assert.equal(app.locationState.nmeaLogs.length, 2, 'Visible NMEA burst within 250ms should coalesce');
      await new Promise((r) => setTimeout(r, 280));
      assert.equal(app.locationState.nmeaLogs.length, 1, 'Trailing timer must flush coalesced NMEA snapshot');
      app.stopPendingLocationTimer();

      // hasDeviceStateChanged skips redundant deviceState assignment inside sampleAllOnce
      const origDev = app.deviceState;
      t.collectDevice = () => createEmptyDeviceState();
      await app.sampleAllOnce();
      assert.equal(app.deviceState, origDev, 'Unchanged device snapshot must preserve object reference');
      const changedDev = createEmptyDeviceState();
      changedDev.battery.levelPercent = 66;
      t.collectDevice = () => changedDev;
      await app.sampleAllOnce();
      assert.equal(app.deviceState.battery.levelPercent, 66);

      // Multi-screen responsive helpers (320vp compact, 360vp standard, 412vp Pro, 760vp foldable, 840x360 landscape)
      app.windowWidthVp = 320;
      app.windowHeightVp = 568;
      assert.equal(app.isCompactWidth(), true);
      assert.equal(app.nmeaScrollMaxHeight(), 239);
      app.windowWidthVp = 349;
      assert.equal(app.isCompactWidth(), true);
      app.windowWidthVp = 350;
      assert.equal(app.isCompactWidth(), false);
      app.windowWidthVp = 360;
      app.windowHeightVp = 780;
      assert.equal(app.isCompactWidth(), false);
      assert.equal(app.nmeaScrollMaxHeight(), 260);
      app.windowWidthVp = 840;
      app.windowHeightVp = 360;
      assert.equal(app.isCompactWidth(), false);
      assert.equal(app.nmeaScrollMaxHeight(), 151);
      app.windowWidthVp = 320;
      app.windowHeightVp = 240;
      assert.equal(app.nmeaScrollMaxHeight(), 120);
    });

    await test('Exhaustive static guards: ForEach keys, FlexWrap pills, minHeight buttons, skyplot dark ink & doc sync', async () => {
      const read = (rel) => fs.readFileSync(path.join(REPO_ROOT, rel), 'utf8');
      const abilitySrc = read('entry/src/main/ets/entryability/EntryAbility.ets');
      const freshSrc = read('entry/src/main/ets/components/FreshComponents.ets');
      const cellSrc = read('entry/src/main/ets/components/CellularView.ets');
      const wifiSrc = read('entry/src/main/ets/components/WifiView.ets');
      const locSrc = read('entry/src/main/ets/components/LocationView.ets');
      const devSrc = read('entry/src/main/ets/components/DeviceView.ets');
      const skySrc = read('entry/src/main/ets/components/SatelliteSkyPlotCanvas.ets');
      const barSrc = read('entry/src/main/ets/components/SatelliteBarChartCanvas.ets');
      const chSrc = read('entry/src/main/ets/components/WifiChannelCanvas.ets');
      const trendSrc = read('entry/src/main/ets/components/SignalTrendCanvas.ets');
      const privacyHtml = read('docs/privacy_policy.html');
      const guideSrc = read('docs/RELEASE_AND_APPGALLERY_GUIDE.md');
      const appJson = fs.readFileSync(path.join(REPO_ROOT, 'AppScope/app.json5'), 'utf8');

      // EntryAbility ignores app-driven setColorMode override callbacks
      assert.ok(abilitySrc.includes("AppStorage.get<string>('pref_themeMode') ?? 'system'"));

      // Smoothness, press feedback, spring scrolling & persistent GNSS Canvas guards
      for (const [name, src] of [['Index', indexSrc], ['FreshComponents', freshSrc], ['CellularView', cellSrc], ['WifiView', wifiSrc], ['LocationView', locSrc]]) {
        assert.ok(src.includes('.stateStyles({') && src.includes('pressed:'), `${name} must declare pressed stateStyles feedback`);
      }
      for (const [name, src] of [['Index', indexSrc], ['CellularView', cellSrc], ['WifiView', wifiSrc], ['LocationView', locSrc], ['DeviceView', devSrc]]) {
        assert.ok(src.includes('.edgeEffect(EdgeEffect.Spring)'), `${name} Scroll must use EdgeEffect.Spring`);
      }
      assert.ok(indexSrc.includes('TransitionEffect.OPACITY.animation('), 'Overlays must animate fade/scale transitions');
      assert.ok(indexSrc.includes('const slotsPromise: Promise<SimSlotState[]>'), 'sampleAllOnce must run cellular and WiFi concurrently');
      assert.ok(locSrc.includes('Visibility.Visible : Visibility.None'), 'LocationView must keep both GNSS Canvas views mounted');
      assert.ok(!/\.visibility\([\s\S]{0,80}\.(opacity|animation)\(/.test(locSrc), 'LocationView must not mix opacity/animation with Visibility.None');
      assert.ok(devSrc.includes('Progress({ value:') && devSrc.includes('enableSmoothEffect: true'), 'DeviceView storage bar must use native Progress with enableSmoothEffect');
      assert.ok(wifiSrc.includes('Progress({ value:') && wifiSrc.includes('enableSmoothEffect: true'), 'WifiView channel rating bars must use native Progress with enableSmoothEffect');
      assert.ok(cellSrc.includes('isVisible: this.isActive'), 'CellularView must gate SignalTrendCanvas visibility');
      assert.ok((wifiSrc.match(/isVisible: this\.isActive/g) || []).length === 2, 'WifiView must gate both Canvas views by isActive');
      assert.ok(locSrc.includes('isVisible: this.isActive && this.chartMode === LocationChartMode.SKYPLOT'));
      assert.ok(locSrc.includes('isVisible: this.isActive && this.chartMode === LocationChartMode.BAR'));
      for (const [name, src] of [['SignalTrendCanvas', trendSrc], ['WifiChannelCanvas', chSrc], ['SatelliteSkyPlotCanvas', skySrc], ['SatelliteBarChartCanvas', barSrc]]) {
        assert.ok(src.includes('onVisibilityChanged') && src.includes('needsRedraw') && src.includes('requestDraw()'), `${name} must defer draws while invisible`);
      }
      assert.ok(indexSrc.includes("id('metricGuideCard')") && indexSrc.includes("id('metricGuideOverlay')"), 'MetricGuideOverlay must declare stable IDs');
      assert.ok(indexSrc.includes("id('privacyPolicyCard')") && indexSrc.includes("id('privacyPolicyOverlay')"), 'PrivacyPolicyOverlay must declare stable IDs');
      assert.ok(indexSrc.includes('@State tabsIndex: number = 0;') && !indexSrc.includes('this.tabsIndex ='), 'tabsIndex must only be updated by Tabs $$ binding, never manually');
      assert.ok(/SettingsSheetBuilder\(\), \{[\s\S]{0,80}dragBar: false/.test(indexSrc), 'Single-detent SettingsSheetBuilder must set dragBar: false');
      assert.ok(/NmeaSheetBuilder\(\), \{[\s\S]{0,100}dragBar: true/.test(indexSrc), 'Multi-detent NmeaSheetBuilder must keep dragBar: true');

      // Dynamic & darkMode-aware ForEach keys
      assert.ok(cellSrc.includes('this.selectedSimSlot === slot.slotIndex}_${this.darkMode'));
      assert.ok(cellSrc.includes('nc.rsrp}_${nc.rsrq}_${nc.rssi}_${this.darkMode'));
      assert.ok(wifiSrc.includes('band_${b}_${this.bandFilter === b}_${this.darkMode}'));
      assert.ok(wifiSrc.includes('cr_${item.band}_${item.channel}_${item.score}_${item.recommended}_${item.apCount}_${this.darkMode}'));
      assert.ok(wifiSrc.includes('${ap.band}_${ap.wifiStandard}_${ap.frequencyMhz}'));
      assert.ok(wifiSrc.includes('${node.bssid}_${node.wifiStandard}_${node.frequencyMhz}'));
      assert.ok(wifiSrc.includes('grp.nodes.map('));
      assert.ok(locSrc.includes('item.used}_${item.total}_${this.darkMode'));
      assert.ok(locSrc.includes('sat.carrierFrequencyMhz !== null ? sat.carrierFrequencyMhz.toFixed(1)'));
      assert.ok(indexSrc.includes('sec_${sec}_${this.settings.refreshIntervalSec === sec}_${this.settings.darkMode}'));
      assert.ok(indexSrc.includes('theme_${mode}_${this.themeMode === mode}_${this.settings.darkMode}'));
      assert.ok(indexSrc.includes('entry.sentence.slice(-6)}_${this.settings.darkMode}'));

      // New non-redundant offline features wired across views
      assert.ok(cellSrc.includes('this.trendSummaryText()'));
      assert.ok(wifiSrc.includes('this.trendSummaryText()'));
      assert.ok(wifiSrc.includes('TextInput({ text: this.searchQuery'));
      assert.ok(wifiSrc.includes('SignalConverters.rateWifiChannels'));
      assert.ok(wifiSrc.includes('SignalConverters.filterWifiAccessPoints'));
      assert.ok(wifiSrc.includes('this.distanceText('));
      assert.ok(locSrc.includes('SatelliteBarChartCanvas({'));
      assert.ok(locSrc.includes('SignalConverters.gnssBandLabel('));
      assert.ok(locSrc.includes('SignalConverters.formatTtff('));
      assert.ok(barSrc.includes('FreshTheme.constellationColor'));
      assert.ok(indexSrc.includes('searchQuery: this.wifiSearchQuery'));
      assert.ok(indexSrc.includes('chartMode: this.locationChartMode'));

      // Large-font badge sizing (no fixed circle clipping)
      assert.ok(indexSrc.includes('constraintSize({ minWidth: this.compact ? 36 : 38, minHeight: this.compact ? 36 : 38 })'));
      assert.ok(indexSrc.includes('onAreaChange((_oldArea: Area, newArea: Area) => {'));
      assert.equal((indexSrc.match(/\.constraintSize\(\{ maxWidth: 680 \}\)/g) || []).length, 2, 'Top and bottom bars must cap content to 680vp on wide/landscape screens');
      assert.equal((indexSrc.match(/\.constraintSize\(\{ maxWidth: 640 \}\)/g) || []).length, 2, 'Settings and NMEA sheets must cap content to 640vp');
      assert.ok(indexSrc.includes('constraintSize({ minHeight: 120, maxHeight: this.nmeaScrollMaxHeight() })'), 'NMEA inner Scroll must adapt to viewport height');
      assert.equal((indexSrc.match(/isCompact: this\.isCompactWidth\(\)/g) || []).length, 4, 'All 4 tab views must receive isCompact');
      for (const [name, src] of [['CellularView', cellSrc], ['WifiView', wifiSrc], ['LocationView', locSrc], ['DeviceView', devSrc]]) {
        assert.ok(src.includes('@Prop isCompact: boolean = false;'), `${name} must declare isCompact prop`);
        assert.ok(src.includes('.constraintSize({ maxWidth: 640 })'), `${name} must center cards within 640vp maxWidth`);
        assert.ok(src.includes('this.isCompact ? 12 : 16'), `${name} must tighten padding on compact <350vp phones`);
        assert.ok(!src.includes('.padding(16)'), `${name} must not leave fixed .padding(16) cards`);
      }
      assert.ok(wifiSrc.includes("Text('◄━━━━►')") && wifiSrc.includes('Column({ space: 2 })'), 'WifiView must keep compact topology arrow and stacked DHCP mini-pills');
      assert.ok(wifiSrc.indexOf("Text('优')") > wifiSrc.indexOf('Progress({ value: item.score'), 'WifiView recommended badge must sit below Progress to avoid 320vp horizontal squeeze');
      assert.ok(wifiSrc.includes('constraintSize({ minWidth: 22, minHeight: 22 })'));

      // FlexWrap on SettingsSheetBuilder, WifiView band/action chips, and LocationView satellite filters
      const settingsSrc = indexSrc.slice(indexSrc.indexOf('SettingsSheetBuilder()'), indexSrc.indexOf('NmeaSheetBuilder()'));
      assert.equal((settingsSrc.match(/Flex\(\{ wrap: FlexWrap\.Wrap \}\)/g) || []).length, 2);
      assert.equal((wifiSrc.match(/Flex\(\{ wrap: FlexWrap\.Wrap \}\)/g) || []).length, 2);
      assert.equal((locSrc.match(/Flex\(\{ wrap: FlexWrap\.Wrap \}\)/g) || []).length, 2);

      // SignalTrendCanvas dynamic refreshIntervalSec & wiring
      assert.ok(trendSrc.includes('refreshIntervalSec: number = 2'));
      assert.ok(trendSrc.includes('Number.isFinite(this.values[i])'));
      assert.ok(cellSrc.includes('refreshIntervalSec: this.refreshIntervalSec'));
      assert.ok(wifiSrc.includes('refreshIntervalSec: this.refreshIntervalSec'));
      assert.ok(indexSrc.includes('refreshIntervalSec: this.settings.refreshIntervalSec'));

      // DeviceView unavailable/health/SDK version/storage guards
      assert.ok(devSrc.includes("if (this.device.battery.status === '-') return this.palette().textMuted"));
      assert.ok(devSrc.includes("this.device.system.sdkApiVersion > 0 ? `${this.device.system.sdkApiVersion}` : '-'"));
      assert.ok(devSrc.includes("this.device.battery.status === '-' ? '待采集'"));
      assert.ok(devSrc.includes('this.device.hardware.storageTotalGb > 0'));
      assert.ok(devSrc.includes("this.device.battery.status !== '-' && this.device.battery.voltageVolts > 0"));
      assert.ok(devSrc.includes("if (this.device.battery.status === '充电禁用') return this.palette().fair"));
      assert.ok(devSrc.includes("if (this.device.battery.status === '充电禁用') return this.palette().fairBg"));
      assert.ok(devSrc.includes("if (this.device.battery.status === '充电中' || this.device.battery.status === '已充满') return this.palette().excellentBg"));
      assert.ok(devSrc.includes('constraintSize({ minWidth: 42, minHeight: 42 })'));
      assert.ok(cellSrc.includes('constraintSize({ minWidth: 48, minHeight: 48 })'));
      assert.ok(cellSrc.includes('this.currentSlot().mcc'));
      assert.ok(wifiSrc.includes('constraintSize({ minWidth: 36, minHeight: 36 })'));
      assert.ok(locSrc.includes('GnssConstellation.SBAS, GnssConstellation.OTHER'));
      assert.ok(chSrc.includes('minTickGap'));
      assert.ok(indexSrc.includes('if (v !== this.settings.keepScreenOn)'));

      // CellularView avoids '- · CA'
      assert.ok(cellSrc.includes(": 'CA')"));

      // In-app PrivacyPolicyOverlay includes developer/contact/withdrawal info
      assert.ok(indexSrc.includes('4. 您的权利与联系方式') && indexSrc.includes('github.com/antigeneeal394/SignalDetection/issues'));

      // Zero fixed .height(38|40|42|44|46) directly on Button(...) calls
      for (const rel of [
        'entry/src/main/ets/pages/Index.ets',
        'entry/src/main/ets/components/CellularView.ets',
        'entry/src/main/ets/components/WifiView.ets',
        'entry/src/main/ets/components/LocationView.ets',
        'entry/src/main/ets/components/DeviceView.ets'
      ]) {
        const src = read(rel);
        for (const m of src.matchAll(/Button\([^)]*\)([\s\S]{0,180}?)\.onClick\(/g)) {
          assert.ok(!/\.height\((38|40|42|44|46)\)/.test(m[1]), `Button with fixed height found in ${rel}: ${m[0].slice(0, 80)}`);
        }
      }

      // Dark-mode skyplot contrast, NaN guard, 3-digit SVID radius & responsive aspectRatio(1)
      assert.ok(skySrc.includes("this.darkMode ? '#0B1517' : '#FFFFFF'"));
      assert.ok(skySrc.includes('Number.isFinite(sat.elevationDeg)'));
      assert.ok(skySrc.includes('sat.svid >= 100'));
      assert.ok(skySrc.includes('.aspectRatio(1)'));

      // WifiChannelCanvas separates 2.4G/5G/6G slots and clamps bezier control points
      assert.ok(!chSrc.includes('CHANNEL_CURVE_COLORS'));
      assert.ok(chSrc.includes('FreshTheme.channelColors(this.darkMode)'));
      assert.ok(chSrc.includes('Number.isFinite(ap.rssi)'));
      assert.ok(chSrc.includes('6G-${ch}') && chSrc.includes('clampX('));

      // Privacy HTML supports dark mode, AA light tokens, and clickable issues link
      assert.ok(privacyHtml.includes('prefers-color-scheme: dark'));
      assert.ok(privacyHtml.includes('--primary: #0B7A70') && privacyHtml.includes('--muted: #527073'));
      assert.ok(privacyHtml.includes('<a href="https://github.com/antigeneeal394/SignalDetection/issues"'));

      // Release guide & cross-file version sync matches AppScope/app.json5 versionCode/versionName
      const vcMatch = appJson.match(/"versionCode"\s*:\s*(\d+)/);
      const vnMatch = appJson.match(/"versionName"\s*:\s*"([^"]+)"/);
      assert.ok(vcMatch && vnMatch, 'versionCode and versionName must exist in AppScope/app.json5');
      const entryOhPkg = read('entry/oh-package.json5');
      assert.ok(entryOhPkg.includes(`"version": "${vnMatch[1]}"`), `entry/oh-package.json5 must match versionName ${vnMatch[1]}`);
      assert.ok(indexSrc.includes(`SignalClear v${vnMatch[1]}`), `Index.ets must match versionName ${vnMatch[1]}`);
      assert.ok(privacyHtml.includes(`v${vnMatch[1]}`), `docs/privacy_policy.html must match versionName ${vnMatch[1]}`);
      assert.ok(guideSrc.includes(`"versionCode": ${vcMatch[1]}`), `RELEASE_AND_APPGALLERY_GUIDE.md must match versionCode ${vcMatch[1]}`);
      assert.ok(guideSrc.includes(`"versionName": "${vnMatch[1]}"`), `RELEASE_AND_APPGALLERY_GUIDE.md must match versionName ${vnMatch[1]}`);
      assert.ok(guideSrc.includes(`新版本特性（v${vnMatch[1]}）`), `RELEASE_AND_APPGALLERY_GUIDE.md release notes must match v${vnMatch[1]}`);
      assert.ok(!guideSrc.includes('Mate 90 Pro'), 'RELEASE_AND_APPGALLERY_GUIDE.md must not hardcode Mate 90 Pro');
      assert.ok(guideSrc.includes('已发布') && guideSrc.includes('撤回同意并退出'));
      assert.ok(guideSrc.includes('其他大致位置信息') && guideSrc.includes('其他精确位置信息'), 'RELEASE_AND_APPGALLERY_GUIDE.md must document required location privacy labels');

      // Hierarchy nestedScroll on Settings sheet root, NMEA sheet root, and NMEA inner Scroll
      assert.equal((indexSrc.match(/scrollForward:\s*NestedScrollMode\.SELF_FIRST/g) || []).length, 3, 'All 3 Scroll containers inside bindSheets must declare NestedScrollMode.SELF_FIRST');
      assert.equal((indexSrc.match(/\.accessibilityText\(/g) || []).length, 2, 'TopActionPill and BottomTabButton must declare accessibilityText');
      assert.equal((indexSrc.slice(indexSrc.indexOf('\n  build() {')).match(/a11yText:/g) || []).length, 4, 'All 4 TopActionPill calls in build() must pass a11yText');
      assert.ok(wifiSrc.includes('.enterKeyType(EnterKeyType.Search)'), 'WifiView search TextInput must use EnterKeyType.Search');
      assert.ok(wifiSrc.includes('.maxLength(64)'), 'WifiView search TextInput must cap pasted query length');
      assert.ok(wifiSrc.includes(".accessibilityText('清空搜索关键词')"), 'WifiView clear search button must declare accessibilityText');

      // Deep UI adaptation guards: top-aligned tab Scrolls, aligned channel ratings, compact headers, overlay scrollbars, privacy row, and X-axis maxLines
      for (const [name, src] of [['CellularView', cellSrc], ['WifiView', wifiSrc], ['LocationView', locSrc], ['DeviceView', devSrc]]) {
        assert.ok(src.includes('.align(Alignment.Top)\n    .scrollBar(BarState.Off)'), `${name} root Scroll must anchor content to Alignment.Top`);
      }
      assert.ok(wifiSrc.includes('.visibility(item.recommended ? Visibility.Visible : Visibility.Hidden)'), 'WifiView 优 badge must reserve equal height across all 4 channel tiles');
      assert.ok(wifiSrc.includes('.alignItems(VerticalAlign.Top)'), 'WifiView channelRatings Row must align tiles to VerticalAlign.Top');
      assert.ok(cellSrc.includes("Text('BAND').fontSize(this.isCompact ? 10 : 11)"), 'CellularView neighbor table headers must shrink to 10fp on compact widths');
      assert.ok(locSrc.includes("Text('频段/MHz').fontSize(this.isCompact ? 10 : 11)"), 'LocationView satellite table headers must shrink to 10fp on compact widths');
      assert.equal((trendSrc.match(/\.maxLines\(1\)/g) || []).length >= 4, true, 'SignalTrendCanvas X-axis tick labels must declare maxLines(1)');
      assert.equal((indexSrc.match(/\.scrollBar\(BarState\.Auto\)\s*\n\s*\.edgeEffect\(EdgeEffect\.Spring\)/g) || []).length, 2, 'Both overlay inner Scrolls must show BarState.Auto with EdgeEffect.Spring');
      assert.ok(settingsSrc.includes("Text('隐私声明与权限使用说明')") && settingsSrc.includes('.layoutWeight(1)') && settingsSrc.includes('.maxLines(2)') && settingsSrc.includes('.flexShrink(0)'), 'Settings privacy row must prevent overlap under compact widths and large fonts');
      assert.equal((cellSrc.match(/\.textOverflow\(\{ overflow: TextOverflow\.Ellipsis \}\)/g) || []).length >= 10, true, 'CellularView must keep ellipsis guards on selector/slot/table texts');
      assert.ok(indexSrc.slice(indexSrc.indexOf('struct BottomTabButton'), indexSrc.indexOf('@Entry')).includes('.maxLines(1)\n        .textOverflow({ overflow: TextOverflow.Ellipsis })'), 'BottomTabButton label must guard against wrapping');
      const cellCollectorSrc = read('entry/src/main/ets/services/CellularCollector.ets');
      assert.ok(cellCollectorSrc.includes('await Promise.all([') && cellCollectorSrc.includes("dataNetType !== '未知'"), 'CellularCollector must poll both SIM slots concurrently and avoid overwriting cellType with 未知');
      assert.ok(cellSrc.includes('out.slice(out.length - 30)') && wifiSrc.includes('out.slice(out.length - 30)'), 'CellularView and WifiView must align trend summary series to the 30 plotted points');
      assert.ok(/\.onAnimationStart\([\s\S]{0,180}flushPendingLocationState\(\)/.test(indexSrc), 'onAnimationStart must flush pendingLocationState before showing LOCATION tab');
      assert.ok(devSrc.includes('.flexShrink(0)') && locSrc.includes('.flexShrink(0)') && wifiSrc.includes('.flexShrink(0)'), 'Badges across DeviceView, LocationView, and WifiView must protect against squeeze via flexShrink(0)');
      assert.ok(wifiSrc.includes('WifiStandardBadge') && wifiSrc.slice(wifiSrc.indexOf('struct WifiStandardBadge'), wifiSrc.indexOf('export struct WifiView')).includes('.maxLines(1)'), 'WifiStandardBadge text must stay single-line');

      // AppGallery 1.14 guard: keep flagged hot-search keyword out of app resources, UI, and store copy
      for (const rel of [
        'entry/src/main/resources/base/element/string.json',
        'entry/src/main/resources/zh_CN/element/string.json',
        'entry/src/main/ets/pages/Index.ets',
        'entry/src/main/ets/components/LocationView.ets',
        'docs/RELEASE_AND_APPGALLERY_GUIDE.md',
        'docs/PRIVACY_POLICY.md',
        'docs/privacy_policy.html',
        'README.md'
      ]) {
        assert.ok(!read(rel).includes('北斗'), `${rel} must not contain flagged hot-search keyword 北斗`);
      }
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
