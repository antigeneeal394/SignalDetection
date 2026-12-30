import { abilityAccessCtrl, bundleManager, common, ConfigurationConstant, PermissionRequestResult, Permissions } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import {
  AppSettings,
  AppTab,
  CellularMetricType,
  createDefaultSettings,
  createEmptyDeviceState,
  createEmptyLocationState,
  createEmptySimSlot,
  createEmptyWifiState,
  DeviceTabState,
  LocationChartMode,
  LocationTabState,
  NmeaEntry,
  SimSlotState,
  WifiBandFilter,
  WifiListMode,
  WifiTabState
} from '../model/SignalModels';
import { CellularCollector } from '../services/CellularCollector';
import { WifiCollector } from '../services/WifiCollector';
import { LocationGnssCollector } from '../services/LocationGnssCollector';
import { DeviceInfoCollector } from '../services/DeviceInfoCollector';
import { ExportResult, OfflineExporter } from '../utils/OfflineExporter';
import { SignalConverters } from '../utils/SignalConverters';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';
import { CellularView } from '../components/CellularView';
import { WifiView } from '../components/WifiView';
import { LocationView } from '../components/LocationView';
import { DeviceView } from '../components/DeviceView';

@Component
struct TopActionPill {
  @Prop label: string = '';
  @Prop a11yText: string = '';
  @Prop active: boolean = false;
  @Prop activeColor: string = '#0B7A70';
  @Prop darkMode: boolean = false;
  @Prop compact: boolean = false;
  onTap: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Column() {
      Text(this.label)
        .fontSize(12)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.active ? this.activeColor : this.palette().textSecondary)
        .maxLines(1)
    }
    .constraintSize({ minWidth: this.compact ? 36 : 38, minHeight: this.compact ? 36 : 38 })
    .padding({ left: this.compact ? 4 : 6, right: this.compact ? 4 : 6, top: 4, bottom: 4 })
    .borderRadius(19)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.active ? this.palette().primarySoft : this.palette().subtleTile)
    .border({ width: 0.8, color: this.active ? this.activeColor : this.palette().border })
    .accessibilityText(this.a11yText.length > 0 ? this.a11yText : this.label)
    .scale({ x: 1, y: 1 })
    .opacity(1)
    .stateStyles({
      normal: {
        .scale({ x: 1, y: 1 })
        .opacity(1)
      },
      pressed: {
        .scale({ x: 0.92, y: 0.92 })
        .opacity(0.8)
      }
    })
    .animation({ duration: 140, curve: Curve.EaseOut })
    .onClick(() => {
      this.onTap();
    })
  }
}

@Component
struct BottomTabButton {
  @Prop label: string = '';
  @Prop symbol: string = '';
  @Prop active: boolean = false;
  @Prop darkMode: boolean = false;
  onTap: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Column({ space: 2 }) {
      Text(this.symbol)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.active ? this.palette().primary : this.palette().textMuted)
        .maxLines(1)
      Text(this.label)
        .fontSize(11)
        .fontWeight(this.active ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.active ? this.palette().primary : this.palette().textMuted)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .constraintSize({ minHeight: 48 })
    .justifyContent(FlexAlign.Center)
    .padding({ top: 6, bottom: 6 })
    .borderRadius(16)
    .backgroundColor(this.active ? this.palette().primarySoft : Color.Transparent)
    .accessibilityText(`${this.label}，${this.active ? '已选中' : '未选中'}`)
    .scale({ x: 1, y: 1 })
    .opacity(1)
    .stateStyles({
      normal: {
        .scale({ x: 1, y: 1 })
        .opacity(1)
      },
      pressed: {
        .scale({ x: 0.94, y: 0.94 })
        .opacity(0.82)
      }
    })
    .animation({ duration: 160, curve: Curve.EaseOut })
    .onClick(() => {
      this.onTap();
    })
  }
}

@Component
struct SettingToggleRow {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop checked: boolean = false;
  @Prop darkMode: boolean = false;
  onToggleChange: (val: boolean) => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textPrimary)
        Text(this.subtitle)
          .fontSize(11.5)
          .fontColor(this.palette().textMuted)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.checked })
        .selectedColor(this.palette().primary)
        .onChange((isOn: boolean) => {
          this.onToggleChange(isOn);
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }
}

@Entry
@Component
struct Index {
  @State activeTab: AppTab = AppTab.CELLULAR;
  @State tabsIndex: number = 0;
  @State selectedSimSlot: number = 0;
  @State selectedCellularMetric: CellularMetricType = CellularMetricType.RSRP;
  @State wifiBandFilter: WifiBandFilter = WifiBandFilter.ALL;
  @State wifiListMode: WifiListMode = WifiListMode.AP;
  @State wifiSearchQuery: string = '';
  @State locationUsedOnly: boolean = false;
  @State locationChartMode: LocationChartMode = LocationChartMode.SKYPLOT;

  @State simSlots: SimSlotState[] = [createEmptySimSlot(0), createEmptySimSlot(1)];
  @State wifiState: WifiTabState = createEmptyWifiState();
  @State locationState: LocationTabState = createEmptyLocationState();
  @State deviceState: DeviceTabState = createEmptyDeviceState();
  @State settings: AppSettings = createDefaultSettings();
  @State hasLocationPermission: boolean = false;
  @StorageProp('systemDarkMode') @Watch('onSystemDarkModeChanged') systemDarkMode: boolean = false;
  @State themeMode: string = 'system';

  @State showSettingsSheet: boolean = false;
  @State showNmeaSheet: boolean = false;
  @State showMetricGuide: boolean = false;
  @State privacyAccepted: boolean = false;
  @State showPrivacyDialog: boolean = false;
  @State windowWidthVp: number = 360;
  @State windowHeightVp: number = 780;

  private readonly refreshOptions: number[] = [1, 2, 3, 5];
  private readonly themeModes: string[] = ['system', 'light', 'dark'];
  private tabsController: TabsController = new TabsController();
  private cellularCollector: CellularCollector = new CellularCollector();
  private wifiCollector: WifiCollector = new WifiCollector();
  private deviceCollector: DeviceInfoCollector = new DeviceInfoCollector();
  private locationCollector: LocationGnssCollector | null = null;
  private pollTimerId: number = -1;
  private pendingLocationState: LocationTabState | null = null;
  private pendingLocationTimerId: number = -1;
  private lastLocationEmitMs: number = 0;
  private isSampling: boolean = false;

  private isCompactWidth(): boolean {
    return this.windowWidthVp < 350;
  }

  private nmeaScrollMaxHeight(): number {
    return Math.max(120, Math.min(260, Math.round(this.windowHeightVp * 0.42)));
  }

  private palette(): FreshPalette {
    return FreshTheme.palette(this.settings.darkMode);
  }

  private getAbilityContext(): common.UIAbilityContext | null {
    try {
      const hostCtx = this.getUIContext().getHostContext();
      if (hostCtx !== undefined) {
        return hostCtx as common.UIAbilityContext;
      }
    } catch (_err) {
      return null;
    }
    return null;
  }

  private getFilesDir(): string {
    const stored: string | undefined = AppStorage.get<string>('appFilesDir');
    if (stored !== undefined && stored.length > 0) {
      return stored;
    }
    const ctx: common.UIAbilityContext | null = this.getAbilityContext();
    return ctx !== null ? ctx.filesDir : '';
  }

  private showToast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({
        message: msg,
        duration: 2200
      });
    } catch (_err) {
      // Ignore in non-UI context
    }
  }

  private loadPersistedPreferences(): void {
    try {
      PersistentStorage.persistProp<boolean>('pref_privacyAccepted', false);
      PersistentStorage.persistProp<number>('pref_refreshIntervalSec', 2);
      PersistentStorage.persistProp<string>('pref_themeMode', 'system');
      PersistentStorage.persistProp<boolean>('pref_privacyMaskEnabled', false);
      PersistentStorage.persistProp<boolean>('pref_keepScreenOn', false);

      const accepted: boolean = AppStorage.get<boolean>('pref_privacyAccepted') ?? false;
      const refreshSec: number = AppStorage.get<number>('pref_refreshIntervalSec') ?? 2;
      const savedThemeMode: string = AppStorage.get<string>('pref_themeMode') ?? 'system';
      const privacyMask: boolean = AppStorage.get<boolean>('pref_privacyMaskEnabled') ?? false;
      const keepOn: boolean = AppStorage.get<boolean>('pref_keepScreenOn') ?? false;

      this.themeMode = (savedThemeMode === 'light' || savedThemeMode === 'dark') ? savedThemeMode : 'system';
      const darkMode: boolean = this.resolveDarkMode(this.themeMode);

      this.privacyAccepted = accepted;
      this.showPrivacyDialog = !accepted;
      const safeRefreshSec: number = Number.isFinite(refreshSec) ? Math.max(1, Math.min(10, refreshSec)) : 2;
      this.settings = {
        refreshIntervalSec: safeRefreshSec,
        darkMode: darkMode,
        privacyMaskEnabled: privacyMask,
        isFrozen: false,
        keepScreenOn: keepOn
      };
      this.applyAppColorMode(this.themeMode);
      this.applyWindowTheme(darkMode);
      if (keepOn) {
        this.applyKeepScreenOn(true);
      }
    } catch (_err) {
      this.privacyAccepted = false;
      this.showPrivacyDialog = true;
    }
  }

  private acceptPrivacyPolicy(): void {
    this.privacyAccepted = true;
    this.showPrivacyDialog = false;
    try {
      AppStorage.setOrCreate<boolean>('pref_privacyAccepted', true);
    } catch (_err) {
      // Ignore outside UI runtime
    }
    this.startMonitoringAfterConsent();
  }

  private declinePrivacyAndExit(): void {
    const ctx: common.UIAbilityContext | null = this.getAbilityContext();
    if (ctx !== null) {
      ctx.terminateSelf().catch(() => {});
    } else {
      this.showToast('同意隐私声明后方可使用本应用');
    }
  }

  private withdrawPrivacyConsentAndExit(): void {
    this.stopPollingTimer();
    this.stopPendingLocationTimer();
    this.pendingLocationState = null;
    if (this.locationCollector !== null) {
      this.locationCollector.stop();
      this.locationCollector = null;
    }
    this.privacyAccepted = false;
    this.hasLocationPermission = false;
    this.settings = {
      refreshIntervalSec: this.settings.refreshIntervalSec,
      darkMode: this.settings.darkMode,
      privacyMaskEnabled: this.settings.privacyMaskEnabled,
      isFrozen: false,
      keepScreenOn: this.settings.keepScreenOn
    };
    this.simSlots = [createEmptySimSlot(0), createEmptySimSlot(1)];
    this.wifiState = createEmptyWifiState();
    this.wifiSearchQuery = '';
    this.locationState = createEmptyLocationState();
    this.deviceState = createEmptyDeviceState();
    this.showSettingsSheet = false;
    this.showNmeaSheet = false;
    this.showMetricGuide = false;
    this.showPrivacyDialog = true;
    try {
      AppStorage.setOrCreate<boolean>('pref_privacyAccepted', false);
    } catch (_err) {
      // Ignore outside UI runtime
    }
    const ctx: common.UIAbilityContext | null = this.getAbilityContext();
    if (ctx !== null) {
      ctx.terminateSelf().catch(() => {});
    } else {
      this.showToast('已撤回隐私同意');
    }
  }

  private tabFromIndex(idx: number): AppTab {
    if (idx === 1) return AppTab.WIFI;
    if (idx === 2) return AppTab.LOCATION;
    if (idx === 3) return AppTab.DEVICE;
    return AppTab.CELLULAR;
  }

  private switchTab(nextTab: AppTab, syncController: boolean = true): void {
    if (nextTab === AppTab.LOCATION) {
      this.flushPendingLocationState();
    }
    if (this.activeTab === nextTab) {
      return;
    }
    this.activeTab = nextTab;
    if (syncController) {
      this.tabsController.changeIndex(nextTab);
    }
  }

  private stopPendingLocationTimer(): void {
    if (this.pendingLocationTimerId >= 0) {
      clearTimeout(this.pendingLocationTimerId);
      this.pendingLocationTimerId = -1;
    }
  }

  private flushPendingLocationState(): void {
    this.stopPendingLocationTimer();
    if (this.pendingLocationState !== null && !this.settings.isFrozen && this.privacyAccepted) {
      this.locationState = this.pendingLocationState;
      this.lastLocationEmitMs = Date.now();
    }
    this.pendingLocationState = null;
  }

  private schedulePendingLocationFlush(): void {
    if (this.pendingLocationTimerId >= 0) {
      return;
    }
    this.pendingLocationTimerId = setTimeout(() => {
      this.pendingLocationTimerId = -1;
      if (this.pendingLocationState !== null && !this.settings.isFrozen && this.privacyAccepted) {
        this.locationState = this.pendingLocationState;
        this.lastLocationEmitMs = Date.now();
        this.pendingLocationState = null;
      }
    }, 250);
  }

  private applyIncomingLocation(loc: LocationTabState): void {
    if (this.settings.isFrozen || !this.privacyAccepted) {
      return;
    }
    const coordsChanged: boolean = loc.latitude !== this.locationState.latitude ||
      loc.longitude !== this.locationState.longitude ||
      loc.locationServiceEnabled !== this.locationState.locationServiceEnabled;
    const satsChanged: boolean = loc.satellites !== this.locationState.satellites;
    const dopChanged: boolean = loc.hdop !== this.locationState.hdop ||
      loc.pdop !== this.locationState.pdop ||
      loc.vdop !== this.locationState.vdop ||
      loc.fixModeLabel !== this.locationState.fixModeLabel ||
      loc.ttffMs !== this.locationState.ttffMs;
    const isLocationVisible: boolean = this.activeTab === AppTab.LOCATION || this.showNmeaSheet;
    const now: number = Date.now();
    if (coordsChanged) {
      this.stopPendingLocationTimer();
      this.pendingLocationState = null;
      this.lastLocationEmitMs = now;
      this.locationState = loc;
      return;
    }
    if (!isLocationVisible) {
      this.pendingLocationState = loc;
      return;
    }
    if (satsChanged || dopChanged || now - this.lastLocationEmitMs >= 250) {
      this.stopPendingLocationTimer();
      this.pendingLocationState = null;
      this.lastLocationEmitMs = now;
      this.locationState = loc;
    } else {
      this.pendingLocationState = loc;
      this.schedulePendingLocationFlush();
    }
  }

  private hasDeviceStateChanged(a: DeviceTabState, b: DeviceTabState): boolean {
    return a.hardware.storageUsedGb !== b.hardware.storageUsedGb ||
      a.hardware.storageTotalGb !== b.hardware.storageTotalGb ||
      a.hardware.screenResolution !== b.hardware.screenResolution ||
      a.hardware.maxRefreshRateHz !== b.hardware.maxRefreshRateHz ||
      a.hardware.brand !== b.hardware.brand ||
      a.hardware.model !== b.hardware.model ||
      a.battery.status !== b.battery.status ||
      a.battery.health !== b.battery.health ||
      a.battery.levelPercent !== b.battery.levelPercent ||
      a.battery.voltageVolts !== b.battery.voltageVolts ||
      a.battery.temperatureCelsius !== b.battery.temperatureCelsius ||
      a.battery.nowCurrentMa !== b.battery.nowCurrentMa ||
      a.battery.powerSource !== b.battery.powerSource ||
      a.system.sdkApiVersion !== b.system.sdkApiVersion ||
      a.system.distributionOSVersion !== b.system.distributionOSVersion;
  }

  private startMonitoringAfterConsent(): void {
    if (!this.privacyAccepted) {
      return;
    }
    if (this.locationCollector === null) {
      this.locationCollector = new LocationGnssCollector((loc: LocationTabState) => {
        this.applyIncomingLocation(loc);
      });
    }
    this.checkLocationPermission();
    this.sampleAllOnce();
    this.restartPollingTimer();
  }

  aboutToAppear(): void {
    this.loadPersistedPreferences();
    if (this.privacyAccepted) {
      this.startMonitoringAfterConsent();
    }
  }

  onPageShow(): void {
    if (this.themeMode === 'system') {
      this.onSystemDarkModeChanged();
    }
    this.applyWindowTheme(this.settings.darkMode);
    this.applyKeepScreenOn(this.settings.keepScreenOn);
    if (!this.privacyAccepted) {
      return;
    }
    this.checkLocationPermission();
    if (!this.settings.isFrozen && this.locationCollector !== null) {
      this.locationCollector.refreshLocationServiceEnabled();
    }
    this.restartPollingTimer();
  }

  onBackPress(): boolean {
    if (this.showPrivacyDialog) {
      if (this.privacyAccepted) {
        this.showPrivacyDialog = false;
      }
      return true;
    }
    if (this.showMetricGuide) {
      this.showMetricGuide = false;
      return true;
    }
    return false;
  }

  onPageHide(): void {
    this.stopPollingTimer();
    this.stopPendingLocationTimer();
    if (this.locationCollector !== null) {
      this.locationCollector.stop();
    }
  }

  aboutToDisappear(): void {
    this.stopPollingTimer();
    this.stopPendingLocationTimer();
    if (this.locationCollector !== null) {
      this.locationCollector.stop();
    }
  }

  private stopPollingTimer(): void {
    if (this.pollTimerId >= 0) {
      clearInterval(this.pollTimerId);
      this.pollTimerId = -1;
    }
  }

  private restartPollingTimer(): void {
    this.stopPollingTimer();
    if (!this.privacyAccepted) {
      return;
    }
    const intervalMs: number = Math.max(1, Math.min(10, this.settings.refreshIntervalSec)) * 1000;
    this.pollTimerId = setInterval(() => {
      if (!this.settings.isFrozen && this.privacyAccepted) {
        this.sampleAllOnce();
      }
    }, intervalMs);
  }

  private checkLocationPermission(): void {
    try {
      const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const flags: number = bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION;
      const bundleInfo: bundleManager.BundleInfo = bundleManager.getBundleInfoForSelfSync(flags);
      const tokenId: number = bundleInfo.appInfo.accessTokenId;
      const approxStatus: abilityAccessCtrl.GrantStatus =
        atManager.checkAccessTokenSync(tokenId, 'ohos.permission.APPROXIMATELY_LOCATION');
      const fineStatus: abilityAccessCtrl.GrantStatus =
        atManager.checkAccessTokenSync(tokenId, 'ohos.permission.LOCATION');
      this.hasLocationPermission = approxStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED ||
        fineStatus === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;

      if (this.locationCollector !== null) {
        if (this.hasLocationPermission) {
          this.locationCollector.start();
        } else {
          this.locationCollector.stop();
        }
      }
    } catch (_err) {
      this.hasLocationPermission = false;
      if (this.locationCollector !== null) {
        this.locationCollector.stop();
      }
    }
  }

  private async requestLocationPermission(): Promise<void> {
    if (!this.privacyAccepted) {
      return;
    }
    try {
      const ctx: common.UIAbilityContext | null = this.getAbilityContext();
      if (ctx === null) {
        this.showToast('当前环境不支持弹窗授权，请前往系统设置授予位置权限');
        return;
      }
      const atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
      const perms: Array<Permissions> = [
        'ohos.permission.APPROXIMATELY_LOCATION',
        'ohos.permission.LOCATION'
      ];
      const result: PermissionRequestResult = await atManager.requestPermissionsFromUser(ctx, perms);
      if (!this.privacyAccepted) {
        return;
      }
      let granted: boolean = false;
      let dialogShown: boolean = false;
      for (let i = 0; i < result.authResults.length; i++) {
        if (result.authResults[i] === 0) {
          granted = true;
        }
        if (result.dialogShownResults !== undefined && i < result.dialogShownResults.length && result.dialogShownResults[i]) {
          dialogShown = true;
        }
      }
      if (!granted && !dialogShown) {
        try {
          const settingRes: Array<abilityAccessCtrl.GrantStatus> =
            await atManager.requestPermissionOnSetting(ctx, perms);
          for (let i = 0; i < settingRes.length; i++) {
            if (settingRes[i] === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
              granted = true;
            }
          }
        } catch (_settingErr) {
          // User closed setting sheet or unsupported version
        }
      }
      if (!this.privacyAccepted) {
        return;
      }
      this.hasLocationPermission = granted;
      if (granted) {
        this.showToast('位置权限已授予，正在启动离线定位与 WiFi 扫描');
        if (this.locationCollector !== null) {
          this.locationCollector.start();
        }
        this.sampleAllOnce();
      } else {
        if (this.locationCollector !== null) {
          this.locationCollector.stop();
        }
        this.showToast('未授予位置权限，可在系统设置中开启');
      }
    } catch (_err) {
      if (this.privacyAccepted) {
        this.showToast('请求位置权限失败，请前往系统设置授予位置权限');
      }
    }
  }

  private async sampleAllOnce(): Promise<void> {
    if (!this.privacyAccepted || this.isSampling) {
      return;
    }
    this.isSampling = true;
    try {
      const filesDir: string = this.getFilesDir();
      const realDevice: DeviceTabState = this.deviceCollector.collect(filesDir);
      const slotsPromise: Promise<SimSlotState[]> = this.cellularCollector.collectSlots(this.simSlots);
      const wifiPromise: Promise<WifiTabState> = this.wifiCollector.collect(this.wifiState, this.hasLocationPermission);
      const safeSlotsPromise: Promise<SimSlotState[]> = slotsPromise.catch(() => this.simSlots);
      const safeWifiPromise: Promise<WifiTabState> = wifiPromise.catch(() => this.wifiState);
      const nextSlots: SimSlotState[] = await safeSlotsPromise;
      const nextWifi: WifiTabState = await safeWifiPromise;
      if (!this.settings.isFrozen && this.privacyAccepted) {
        this.simSlots = nextSlots;
        this.wifiState = nextWifi;
        if (this.hasDeviceStateChanged(this.deviceState, realDevice)) {
          this.deviceState = realDevice;
        }
        if (this.locationCollector !== null) {
          this.locationCollector.refreshLocationServiceEnabled();
        }
      }
    } finally {
      this.isSampling = false;
    }
  }

  private resolveDarkMode(mode: string): boolean {
    if (mode === 'dark') {
      return true;
    }
    if (mode === 'light') {
      return false;
    }
    return this.systemDarkMode;
  }

  private themeModeLabel(mode: string): string {
    if (mode === 'dark') return '深色';
    if (mode === 'light') return '浅色';
    return '跟随系统';
  }

  onSystemDarkModeChanged(): void {
    if (this.themeMode === 'system') {
      const nextDark: boolean = this.systemDarkMode;
      if (nextDark !== this.settings.darkMode) {
        this.updateSettings(
          this.settings.refreshIntervalSec,
          nextDark,
          this.settings.privacyMaskEnabled,
          this.settings.isFrozen,
          this.settings.keepScreenOn
        );
        this.applyWindowTheme(nextDark);
      }
    }
  }

  private applyAppColorMode(mode: string): void {
    try {
      const ctx: common.UIAbilityContext | null = this.getAbilityContext();
      if (ctx === null) {
        return;
      }
      let target: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
      if (mode === 'dark') {
        target = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      } else if (mode === 'light') {
        target = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
      }
      ctx.getApplicationContext().setColorMode(target);
    } catch (_err) {
      // Ignore outside main ability runtime
    }
  }

  private applyWindowTheme(dark: boolean): void {
    try {
      const win: window.Window | undefined = AppStorage.get<window.Window>('mainWindow');
      if (win !== undefined) {
        const pal: FreshPalette = FreshTheme.palette(dark);
        win.setWindowSystemBarProperties({
          statusBarColor: pal.card,
          statusBarContentColor: dark ? '#EAF6F5' : '#0F292A',
          navigationBarColor: pal.card,
          navigationBarContentColor: dark ? '#EAF6F5' : '#0F292A'
        }).catch(() => {});
      }
    } catch (_err) {
      // Ignore outside main window
    }
  }

  private applyKeepScreenOn(enable: boolean): void {
    try {
      const win: window.Window | undefined = AppStorage.get<window.Window>('mainWindow');
      if (win !== undefined) {
        win.setWindowKeepScreenOn(enable).catch(() => {});
      }
    } catch (_err) {
      // Ignore outside main window
    }
  }

  private updateSettings(
    refreshSec: number,
    darkMode: boolean,
    privacy: boolean,
    frozen: boolean,
    keepOn: boolean
  ): void {
    this.settings = {
      refreshIntervalSec: refreshSec,
      darkMode: darkMode,
      privacyMaskEnabled: privacy,
      isFrozen: frozen,
      keepScreenOn: keepOn
    };
    try {
      AppStorage.setOrCreate<number>('pref_refreshIntervalSec', refreshSec);
      AppStorage.setOrCreate<string>('pref_themeMode', this.themeMode);
      AppStorage.setOrCreate<boolean>('pref_privacyMaskEnabled', privacy);
      AppStorage.setOrCreate<boolean>('pref_keepScreenOn', keepOn);
    } catch (_err) {
      // Ignore outside UI runtime
    }
  }

  private togglePrivacyMask(): void {
    const next: boolean = !this.settings.privacyMaskEnabled;
    this.updateSettings(
      this.settings.refreshIntervalSec,
      this.settings.darkMode,
      next,
      this.settings.isFrozen,
      this.settings.keepScreenOn
    );
    this.showToast(next ? '已开启隐私遮罩（截图自动脱敏）' : '已关闭隐私遮罩');
  }

  private toggleFreeze(): void {
    const next: boolean = !this.settings.isFrozen;
    if (next) {
      this.stopPendingLocationTimer();
      this.pendingLocationState = null;
    }
    this.updateSettings(
      this.settings.refreshIntervalSec,
      this.settings.darkMode,
      this.settings.privacyMaskEnabled,
      next,
      this.settings.keepScreenOn
    );
    if (!next) {
      this.flushPendingLocationState();
    }
    this.showToast(next ? '已锁定当前数据，便于截图查看' : '已恢复实时采样');
  }

  private setThemeMode(mode: string): void {
    this.themeMode = mode;
    try {
      AppStorage.setOrCreate<string>('pref_themeMode', mode);
    } catch (_err) {
      // Ignore outside UI runtime
    }
    this.applyAppColorMode(mode);
    let nextDark: boolean = this.resolveDarkMode(mode);
    if (mode === 'system') {
      const ctx: common.UIAbilityContext | null = this.getAbilityContext();
      if (ctx !== null && ctx.config !== undefined && ctx.config.colorMode !== undefined &&
        ctx.config.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
        nextDark = ctx.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
        try {
          AppStorage.setOrCreate<boolean>('systemDarkMode', nextDark);
        } catch (_err) {
          // Ignore outside UI runtime
        }
      }
    }
    this.updateSettings(
      this.settings.refreshIntervalSec,
      nextDark,
      this.settings.privacyMaskEnabled,
      this.settings.isFrozen,
      this.settings.keepScreenOn
    );
    this.applyWindowTheme(nextDark);
    this.showToast(`外观模式已切换为：${this.themeModeLabel(mode)}`);
  }

  private toggleDarkMode(): void {
    const next: boolean = !this.settings.darkMode;
    this.themeMode = next ? 'dark' : 'light';
    try {
      AppStorage.setOrCreate<string>('pref_themeMode', this.themeMode);
    } catch (_err) {
      // Ignore outside UI runtime
    }
    this.applyAppColorMode(this.themeMode);
    this.updateSettings(
      this.settings.refreshIntervalSec,
      next,
      this.settings.privacyMaskEnabled,
      this.settings.isFrozen,
      this.settings.keepScreenOn
    );
    this.applyWindowTheme(next);
  }

  private updateRefreshInterval(sec: number): void {
    this.updateSettings(
      sec,
      this.settings.darkMode,
      this.settings.privacyMaskEnabled,
      this.settings.isFrozen,
      this.settings.keepScreenOn
    );
    this.restartPollingTimer();
    this.showToast(`采样间隔已调整为 ${sec} 秒`);
  }

  private updateKeepScreenOn(enable: boolean): void {
    this.updateSettings(
      this.settings.refreshIntervalSec,
      this.settings.darkMode,
      this.settings.privacyMaskEnabled,
      this.settings.isFrozen,
      enable
    );
    this.applyKeepScreenOn(enable);
  }

  private async handleExportTxt(): Promise<void> {
    if (!this.settings.isFrozen) {
      this.flushPendingLocationState();
    }
    const report: string = OfflineExporter.buildFullTextReport(
      this.simSlots,
      this.wifiState,
      this.locationState,
      this.deviceState,
      this.settings
    );
    try {
      const ctx: common.UIAbilityContext | null = this.getAbilityContext();
      if (ctx === null) {
        const copied: ExportResult = await OfflineExporter.copyToPasteboard(report);
        this.showToast(copied.success ? '已复制完整离线报告到剪贴板' : '导出失败');
        return;
      }
      const res: ExportResult = await OfflineExporter.saveWithPicker(ctx, report);
      this.showToast(res.message);
    } catch (_err) {
      const copied: ExportResult = await OfflineExporter.copyToPasteboard(report);
      this.showToast(copied.success ? '已复制完整离线报告到剪贴板' : '导出失败');
    }
  }

  private async handleCopyReport(): Promise<void> {
    if (!this.settings.isFrozen) {
      this.flushPendingLocationState();
    }
    const report: string = OfflineExporter.buildFullTextReport(
      this.simSlots,
      this.wifiState,
      this.locationState,
      this.deviceState,
      this.settings
    );
    const res: ExportResult = await OfflineExporter.copyToPasteboard(report);
    this.showToast(res.message);
  }

  private async handleCopyCoordinates(): Promise<void> {
    if (!this.settings.isFrozen) {
      this.flushPendingLocationState();
    }
    if (this.locationState.longitude === null || this.locationState.latitude === null) {
      this.showToast('尚未获取到有效经纬度');
      return;
    }
    const mask: boolean = this.settings.privacyMaskEnabled;
    const text: string = `${SignalConverters.maskCoordinate(this.locationState.longitude, mask)}, ${SignalConverters.maskCoordinate(this.locationState.latitude, mask)}`;
    const res: ExportResult = await OfflineExporter.copyToPasteboard(text);
    this.showToast(res.success ? `已复制坐标${mask ? '（已脱敏）' : ''}: ${text}` : res.message);
  }

  private async handleCopyNmea(): Promise<void> {
    if (!this.settings.isFrozen) {
      this.flushPendingLocationState();
    }
    if (this.locationState.nmeaLogs.length === 0) {
      this.showToast('暂无 NMEA 报文可复制');
      return;
    }
    const lines: string[] = [];
    for (let i = 0; i < this.locationState.nmeaLogs.length; i++) {
      lines.push(this.locationState.nmeaLogs[i].sentence);
    }
    const res: ExportResult = await OfflineExporter.copyToPasteboard(lines.join('\n'));
    this.showToast(res.success ? `已复制 ${lines.length} 条 NMEA 报文` : res.message);
  }

  private handleClearNmea(): void {
    this.stopPendingLocationTimer();
    this.pendingLocationState = null;
    if (this.locationCollector !== null) {
      this.locationCollector.clearNmea();
    }
    this.locationState = {
      coordinateType: this.locationState.coordinateType,
      longitude: this.locationState.longitude,
      latitude: this.locationState.latitude,
      provider: this.locationState.provider,
      accuracyMeters: this.locationState.accuracyMeters,
      altitudeMeters: this.locationState.altitudeMeters,
      bearingDeg: this.locationState.bearingDeg,
      speedMps: this.locationState.speedMps,
      gnssHardware: this.locationState.gnssHardware,
      fixTimestampMs: this.locationState.fixTimestampMs,
      locationServiceEnabled: this.locationState.locationServiceEnabled,
      hdop: this.locationState.hdop,
      pdop: this.locationState.pdop,
      vdop: this.locationState.vdop,
      fixModeLabel: this.locationState.fixModeLabel,
      ttffMs: this.locationState.ttffMs,
      satellites: this.locationState.satellites,
      nmeaLogs: []
    };
    this.showToast('已清空 NMEA 报文缓存');
  }

  @Builder
  SettingsSheetBuilder() {
    Scroll() {
      Column({ space: 14 }) {
        Text('设置与离线导出')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().textPrimary)
          .width('100%')
          .padding({ right: 52 })

        // Refresh interval
        Column({ space: 8 }) {
          Text('采样刷新频率')
            .fontSize(13.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette().textPrimary)

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.refreshOptions, (sec: number) => {
              Row() {
                Text(`${sec}秒`)
                  .fontSize(12)
                  .fontWeight(this.settings.refreshIntervalSec === sec ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.settings.refreshIntervalSec === sec ? this.palette().onPrimary : this.palette().textSecondary)
                  .maxLines(1)
              }
              .constraintSize({ minHeight: 32 })
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .margin({ right: 8, bottom: 8 })
              .borderRadius(50)
              .backgroundColor(this.settings.refreshIntervalSec === sec ? this.palette().primary : this.palette().subtleTile)
              .border({ width: 0.8, color: this.settings.refreshIntervalSec === sec ? this.palette().primary : this.palette().border })
              .scale({ x: 1, y: 1 })
              .opacity(1)
              .stateStyles({
                normal: {
                  .scale({ x: 1, y: 1 })
                  .opacity(1)
                },
                pressed: {
                  .scale({ x: 0.94, y: 0.94 })
                  .opacity(0.82)
                }
              })
              .animation({ duration: 140, curve: Curve.EaseOut })
              .onClick(() => {
                this.updateRefreshInterval(sec);
              })
            }, (sec: number) => `sec_${sec}_${this.settings.refreshIntervalSec === sec}_${this.settings.darkMode}`)
          }
          .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')

        // Appearance mode (Follow System / Light / Dark)
        Column({ space: 8 }) {
          Text('外观主题')
            .fontSize(13.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette().textPrimary)

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.themeModes, (mode: string) => {
              Row() {
                Text(this.themeModeLabel(mode))
                  .fontSize(12)
                  .fontWeight(this.themeMode === mode ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.themeMode === mode ? this.palette().onPrimary : this.palette().textSecondary)
                  .maxLines(1)
              }
              .constraintSize({ minHeight: 32 })
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 14, right: 14, top: 4, bottom: 4 })
              .margin({ right: 8, bottom: 8 })
              .borderRadius(50)
              .backgroundColor(this.themeMode === mode ? this.palette().primary : this.palette().subtleTile)
              .border({ width: 0.8, color: this.themeMode === mode ? this.palette().primary : this.palette().border })
              .scale({ x: 1, y: 1 })
              .opacity(1)
              .stateStyles({
                normal: {
                  .scale({ x: 1, y: 1 })
                  .opacity(1)
                },
                pressed: {
                  .scale({ x: 0.94, y: 0.94 })
                  .opacity(0.82)
                }
              })
              .animation({ duration: 140, curve: Curve.EaseOut })
              .onClick(() => {
                this.setThemeMode(mode);
              })
            }, (mode: string) => `theme_${mode}_${this.themeMode === mode}_${this.settings.darkMode}`)
          }
          .width('100%')
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')

        Divider().strokeWidth(0.7).color(this.palette().divider)
        SettingToggleRow({
          title: '隐私遮罩（截图脱敏）',
          subtitle: '自动隐藏经纬度、IP、路由 MAC 与小区编号',
          checked: this.settings.privacyMaskEnabled,
          darkMode: this.settings.darkMode,
          onToggleChange: (v: boolean) => {
            if (v !== this.settings.privacyMaskEnabled) {
              this.togglePrivacyMask();
            }
          }
        })
        SettingToggleRow({
          title: '保持屏幕常亮',
          subtitle: '路测或长时间观察信号曲线时不息屏',
          checked: this.settings.keepScreenOn,
          darkMode: this.settings.darkMode,
          onToggleChange: (v: boolean) => {
            if (v !== this.settings.keepScreenOn) {
              this.updateKeepScreenOn(v);
            }
          }
        })

        Divider().strokeWidth(0.7).color(this.palette().divider)

        Text('导出完整离线检测报告')
          .fontSize(13.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textPrimary)

        Row({ space: 10 }) {
          Button('保存为 TXT 文件')
            .layoutWeight(1)
            .constraintSize({ minHeight: 42 })
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().onPrimary)
            .backgroundColor(this.palette().primary)
            .borderRadius(14)
            .onClick(() => {
              this.showSettingsSheet = false;
              this.handleExportTxt();
            })

          Button('复制完整文本')
            .layoutWeight(1)
            .constraintSize({ minHeight: 42 })
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .fontSize(13)
            .fontColor(this.palette().textPrimary)
            .backgroundColor(this.palette().subtleTile)
            .border({ width: 1, color: this.palette().border })
            .borderRadius(14)
            .onClick(() => {
              this.showSettingsSheet = false;
              this.handleCopyReport();
            })
        }
        .width('100%')

        Text('纯离线声明：本应用未申请 ohos.permission.INTERNET 网络权限，全部信号、位置与硬件数据仅在您的手机本地采集与展示，绝不上传。')
          .fontSize(11.5)
          .lineHeight(17)
          .fontColor(this.palette().primary)
          .width('100%')
          .padding(12)
          .borderRadius(14)
          .backgroundColor(this.palette().primarySoft)

        Row() {
          Text('隐私声明与权限使用说明')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette().textPrimary)
            .layoutWeight(1)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .margin({ right: 8 })
          Text('查看 ›')
            .fontSize(12.5)
            .fontColor(this.palette().primary)
            .maxLines(1)
            .flexShrink(0)
        }
        .alignItems(VerticalAlign.Center)
        .width('100%')
        .padding({ left: 14, right: 14, top: 12, bottom: 12 })
        .borderRadius(14)
        .backgroundColor(this.palette().subtleTile)
        .border({ width: 0.8, color: this.palette().border })
        .scale({ x: 1, y: 1 })
        .opacity(1)
        .stateStyles({
          normal: {
            .scale({ x: 1, y: 1 })
            .opacity(1)
          },
          pressed: {
            .scale({ x: 0.98, y: 0.98 })
            .opacity(0.84)
          }
        })
        .animation({ duration: 140, curve: Curve.EaseOut })
        .onClick(() => {
          this.showSettingsSheet = false;
          this.showPrivacyDialog = true;
        })

        Text('清讯信号 · SignalClear v1.1.0 · 鸿蒙纯离线信号检测工具')
          .fontSize(11)
          .fontColor(this.palette().textMuted)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 2 })
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .constraintSize({ maxWidth: 640 })
      .padding({ left: this.isCompactWidth() ? 14 : 20, right: this.isCompactWidth() ? 14 : 20, top: 8, bottom: 28 })
    }
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .nestedScroll({
      scrollForward: NestedScrollMode.SELF_FIRST,
      scrollBackward: NestedScrollMode.SELF_FIRST
    })
    .width('100%')
  }

  @Builder
  NmeaSheetBuilder() {
    Scroll() {
      Column({ space: 12 }) {
        Column({ space: 2 }) {
          Text('NMEA-0183 原始报文')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().textPrimary)
          Text(`实时缓存最近 ${this.locationState.nmeaLogs.length} 条卫星语句`)
            .fontSize(11.5)
            .fontColor(this.palette().textMuted)
        }
        .alignItems(HorizontalAlign.Start)
        .width('100%')
        .padding({ right: 56 })

        if (this.locationState.nmeaLogs.length === 0) {
          Text('暂未收到 NMEA 报文，请授予位置权限并在室外空旷处接收卫星信号。')
            .fontSize(12)
            .fontColor(this.palette().textMuted)
            .textAlign(TextAlign.Center)
            .width('100%')
            .padding({ top: 44, bottom: 44, left: 12, right: 12 })
            .borderRadius(14)
            .backgroundColor(this.palette().subtleTile)
        } else {
          Scroll() {
            Column({ space: 6 }) {
              ForEach(this.locationState.nmeaLogs.slice().reverse(), (entry: NmeaEntry, idx: number) => {
                Text(entry.sentence)
                  .fontSize(11)
                  .fontFamily('monospace')
                  .fontColor(this.palette().textPrimary)
                  .width('100%')
              }, (entry: NmeaEntry, idx: number) => `nmea_${entry.timestampMs}_${idx}_${entry.sentence.length}_${entry.sentence.slice(0, 10)}_${entry.sentence.slice(-6)}_${this.settings.darkMode}`)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
          }
          .width('100%')
          .constraintSize({ minHeight: 120, maxHeight: this.nmeaScrollMaxHeight() })
          .nestedScroll({
            scrollForward: NestedScrollMode.SELF_FIRST,
            scrollBackward: NestedScrollMode.SELF_FIRST
          })
          .padding(12)
          .borderRadius(14)
          .backgroundColor(this.palette().subtleTile)
          .border({ width: 0.8, color: this.palette().border })
        }

        Row({ space: 10 }) {
          Button('复制全部报文')
            .layoutWeight(1)
            .constraintSize({ minHeight: 40 })
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().onPrimary)
            .backgroundColor(this.palette().primary)
            .borderRadius(12)
            .onClick(() => {
              this.handleCopyNmea();
            })

          Button('清空缓存')
            .layoutWeight(1)
            .constraintSize({ minHeight: 40 })
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .fontSize(13)
            .fontColor(this.palette().textSecondary)
            .backgroundColor(this.palette().subtleTile)
            .border({ width: 1, color: this.palette().border })
            .borderRadius(12)
            .onClick(() => {
              this.handleClearNmea();
            })
        }
        .width('100%')
      }
      .alignItems(HorizontalAlign.Start)
      .width('100%')
      .constraintSize({ maxWidth: 640 })
      .padding({ left: this.isCompactWidth() ? 14 : 18, right: this.isCompactWidth() ? 14 : 18, top: 8, bottom: 24 })
    }
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .nestedScroll({
      scrollForward: NestedScrollMode.SELF_FIRST,
      scrollBackward: NestedScrollMode.SELF_FIRST
    })
    .width('100%')
  }

  @Builder
  MetricGuideOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0, 0, 0, 0.45)')
        .onClick(() => {
          this.showMetricGuide = false;
        })

      Column({ space: 12 }) {
        Text('蜂窝信号指标参考（离线指南）')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().textPrimary)

        Scroll() {
          Column({ space: 10 }) {
            Column({ space: 4 }) {
              Text('RSRP（参考信号接收功率，dBm）')
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
              Text('数值越接近 0 信号越强：\n• ≥ -85：极佳   • -85 ~ -100：良好\n• -100 ~ -112：一般   • < -112：较差')
                .fontSize(12)
                .lineHeight(18)
                .fontColor(this.palette().textSecondary)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(10)
            .borderRadius(12)
            .backgroundColor(this.palette().subtleTile)

            Column({ space: 4 }) {
              Text('RSRQ（参考信号接收质量，dB）')
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
              Text('综合反映信号强度与小区干扰：\n• ≥ -8：极佳   • -8 ~ -12：良好\n• -12 ~ -16：一般   • < -16：干扰较重')
                .fontSize(12)
                .lineHeight(18)
                .fontColor(this.palette().textSecondary)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(10)
            .borderRadius(12)
            .backgroundColor(this.palette().subtleTile)

            Column({ space: 4 }) {
              Text('SINR（信噪比，dB）')
                .fontSize(12.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
              Text('直接影响 4G / 5G 实际速率：\n• ≥ 15：高速流畅   • 8 ~ 15：良好\n• 0 ~ 8：一般   • < 0：底噪过高易卡顿')
                .fontSize(12)
                .lineHeight(18)
                .fontColor(this.palette().textSecondary)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
            .padding(10)
            .borderRadius(12)
            .backgroundColor(this.palette().subtleTile)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)
        .flexShrink(1)
        .width('100%')

        Button('关闭')
          .width('100%')
          .constraintSize({ minHeight: 40 })
          .padding({ left: 12, right: 12, top: 8, bottom: 8 })
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().onPrimary)
          .backgroundColor(this.palette().primary)
          .borderRadius(12)
          .onClick(() => {
            this.showMetricGuide = false;
          })
      }
      .alignItems(HorizontalAlign.Start)
      .width('86%')
      .constraintSize({ maxWidth: 460, maxHeight: '86%' })
      .padding(this.isCompactWidth() ? 14 : 18)
      .borderRadius(22)
      .backgroundColor(this.palette().card)
      .border({ width: 1, color: this.palette().border })
      .id('metricGuideCard')
      .transition(
        TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
          .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 }))
      )
    }
    .width('100%')
    .height('100%')
    .id('metricGuideOverlay')
    .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
  }

  @Builder
  PrivacyPolicyOverlay() {
    Stack({ alignContent: Alignment.Center }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0, 0, 0, 0.52)')
        .onClick(() => {
          if (this.privacyAccepted) {
            this.showPrivacyDialog = false;
          }
        })

      Column({ space: 12 }) {
        Row({ space: 8 }) {
          Column()
            .width(4)
            .height(18)
            .borderRadius(4)
            .backgroundColor(this.palette().primary)
          Text('清讯信号 · 隐私声明与离线承诺')
            .fontSize(16)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .flexShrink(1)
        }
        .alignItems(VerticalAlign.Center)
        .width('100%')

        Scroll() {
          Column({ space: 8 }) {
            Text('欢迎使用「清讯信号」。我们高度重视您的个人隐私与设备数据安全，在使用前请您仔细阅读以下说明：')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textSecondary)

            Text('1. 纯离线运行承诺\n本应用未申请 ohos.permission.INTERNET 网络权限，不含任何第三方统计、广告或联网 SDK。所有信号、定位与硬件参数仅在您设备本地实时读取与展示，绝不上传至任何服务器。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textPrimary)
              .width('100%')
              .padding(10)
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)

            Text('2. 本地信息与系统权限说明\n• 移动网络与 WiFi 信息（GET_NETWORK_INFO / GET_WIFI_INFO）：用于本地读取双卡制式、信号强度 dBm 及已连接 WiFi 的频率、速率与局域网信息。\n• 位置信息权限（APPROXIMATELY_LOCATION / LOCATION，按需可选）：仅在您主动授权后，于设备本地读取大致位置信息与精确位置信息，用于展示 GNSS 卫星星空图、经纬度、NMEA 报文及周边 WiFi 信道分布，不关联个人身份、不用于追踪且绝不上传。拒绝位置权限仍可正常查看蜂窝与设备硬件信息。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textPrimary)
              .width('100%')
              .padding(10)
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)

            Text('3. 本地导出与脱敏保护\n仅当您主动点击「导出 TXT」或「复制」时，报告文本才会写入您选择的本地文件或系统剪贴板；开启顶部「隐」隐私遮罩后可对经纬度、IP、路由 MAC 与小区号自动脱敏。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textPrimary)
              .width('100%')
              .padding(10)
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)

            Text('4. 您的权利与联系方式\n• 可随时在「设置 → 隐私声明与权限使用说明」中撤回同意并退出，或在系统「设置 → 应用和元服务 → 清讯信号 → 权限」关闭位置权限。\n• 开发者：清讯信号（antigeneeal394） · 更新日期：2026年12月29日\n• 反馈入口：github.com/antigeneeal394/SignalDetection/issues（纯离线应用不含内嵌网页）')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textPrimary)
              .width('100%')
              .padding(10)
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
        }
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)
        .flexShrink(1)
        .width('100%')

        if (!this.privacyAccepted) {
          Row({ space: 10 }) {
            Button('暂不同意并退出')
              .layoutWeight(1)
              .constraintSize({ minHeight: 40 })
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .fontSize(13)
              .fontColor(this.palette().textSecondary)
              .backgroundColor(this.palette().subtleTile)
              .border({ width: 1, color: this.palette().border })
              .borderRadius(12)
              .onClick(() => {
                this.declinePrivacyAndExit();
              })

            Button('同意并进入')
              .layoutWeight(1)
              .constraintSize({ minHeight: 40 })
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .fontSize(13)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().onPrimary)
              .backgroundColor(this.palette().primary)
              .borderRadius(12)
              .onClick(() => {
                this.acceptPrivacyPolicy();
              })
          }
          .width('100%')
        } else {
          Row({ space: 10 }) {
            Button('撤回同意并退出')
              .layoutWeight(1)
              .constraintSize({ minHeight: 40 })
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .fontSize(13)
              .fontColor(this.palette().poor)
              .backgroundColor(this.palette().poorBg)
              .border({ width: 1, color: this.palette().poor })
              .borderRadius(12)
              .onClick(() => {
                this.withdrawPrivacyConsentAndExit();
              })

            Button('关闭')
              .layoutWeight(1)
              .constraintSize({ minHeight: 40 })
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .fontSize(13.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().onPrimary)
              .backgroundColor(this.palette().primary)
              .borderRadius(12)
              .onClick(() => {
                this.showPrivacyDialog = false;
              })
          }
          .width('100%')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .width('88%')
      .constraintSize({ maxWidth: 460, maxHeight: '86%' })
      .padding(this.isCompactWidth() ? 14 : 18)
      .borderRadius(22)
      .backgroundColor(this.palette().card)
      .border({ width: 1, color: this.palette().border })
      .id('privacyPolicyCard')
      .transition(
        TransitionEffect.OPACITY.animation({ duration: 200, curve: Curve.EaseOut })
          .combine(TransitionEffect.scale({ x: 0.94, y: 0.94 }))
      )
    }
    .width('100%')
    .height('100%')
    .id('privacyPolicyOverlay')
    .transition(TransitionEffect.OPACITY.animation({ duration: 180, curve: Curve.EaseOut }))
  }

  build() {
    Stack() {
      Column() {
        // Fresh Mint-Teal Top App Bar
        Column() {
          Row({ space: this.isCompactWidth() ? 6 : 8 }) {
            Row({ space: this.isCompactWidth() ? 5 : 6 }) {
              Text('清讯信号')
                .fontSize(this.isCompactWidth() ? 16 : 18)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(1)

              Row({ space: 4 }) {
                Column()
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor(this.palette().primary)
                Text('纯离线')
                  .fontSize(10.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().primary)
                  .maxLines(1)
              }
              .padding({ left: this.isCompactWidth() ? 6 : 8, right: this.isCompactWidth() ? 6 : 8, top: 3, bottom: 3 })
              .borderRadius(50)
              .backgroundColor(this.palette().primarySoft)
              .flexShrink(0)
            }
            .alignItems(VerticalAlign.Center)
            .layoutWeight(1)

            Row({ space: this.isCompactWidth() ? 4 : 6 }) {
              TopActionPill({
                label: '隐',
                a11yText: this.settings.privacyMaskEnabled ? '关闭隐私遮罩' : '开启隐私遮罩',
                active: this.settings.privacyMaskEnabled,
                activeColor: this.palette().primary,
                darkMode: this.settings.darkMode,
                compact: this.isCompactWidth(),
                onTap: () => {
                  this.togglePrivacyMask();
                }
              })
              TopActionPill({
                label: '锁',
                a11yText: this.settings.isFrozen ? '恢复实时采样' : '锁定当前数据',
                active: this.settings.isFrozen,
                activeColor: this.palette().fair,
                darkMode: this.settings.darkMode,
                compact: this.isCompactWidth(),
                onTap: () => {
                  this.toggleFreeze();
                }
              })
              TopActionPill({
                label: this.settings.darkMode ? '日' : '夜',
                a11yText: this.settings.darkMode ? '切换为浅色主题' : '切换为深色主题',
                active: this.settings.darkMode,
                activeColor: this.palette().primary,
                darkMode: this.settings.darkMode,
                compact: this.isCompactWidth(),
                onTap: () => {
                  this.toggleDarkMode();
                }
              })
              TopActionPill({
                label: '设',
                a11yText: '打开设置与离线导出',
                active: false,
                activeColor: this.palette().primary,
                darkMode: this.settings.darkMode,
                compact: this.isCompactWidth(),
                onTap: () => {
                  this.showSettingsSheet = true;
                }
              })
            }
          }
          .width('100%')
          .constraintSize({ maxWidth: 680 })
          .alignItems(VerticalAlign.Center)
          .padding({ left: this.isCompactWidth() ? 12 : 16, right: this.isCompactWidth() ? 12 : 16, top: 10, bottom: 10 })

          Divider().strokeWidth(0.7).color(this.palette().divider)
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(this.palette().card)
        .bindSheet($$this.showSettingsSheet, this.SettingsSheetBuilder(), {
          height: SheetSize.LARGE,
          dragBar: false,
          backgroundColor: this.palette().card
        })

        // Main Tab Content Area (persistent TabContent keeps scroll & Canvas alive for jank-free switching)
        Tabs({ barPosition: BarPosition.End, index: $$this.tabsIndex, controller: this.tabsController }) {
          TabContent() {
            CellularView({
              simSlots: this.simSlots,
              selectedSimSlot: this.selectedSimSlot,
              selectedMetric: this.selectedCellularMetric,
              latitude: this.locationState.latitude,
              longitude: this.locationState.longitude,
              privacyMask: this.settings.privacyMaskEnabled,
              darkMode: this.settings.darkMode,
              hasLocationPermission: this.hasLocationPermission,
              refreshIntervalSec: this.settings.refreshIntervalSec,
              isActive: this.activeTab === AppTab.CELLULAR,
              isCompact: this.isCompactWidth(),
              onSelectSlot: (idx: number) => {
                this.selectedSimSlot = idx;
              },
              onSelectMetric: (m: CellularMetricType) => {
                this.selectedCellularMetric = m;
              },
              onShowMetricGuide: () => {
                this.showMetricGuide = true;
              },
              onExportText: () => {
                this.handleExportTxt();
              },
              onCopyReport: () => {
                this.handleCopyReport();
              },
              onRequestPermission: () => {
                this.requestLocationPermission();
              }
            })
          }

          TabContent() {
            WifiView({
              wifi: this.wifiState,
              bandFilter: this.wifiBandFilter,
              listMode: this.wifiListMode,
              searchQuery: this.wifiSearchQuery,
              privacyMask: this.settings.privacyMaskEnabled,
              darkMode: this.settings.darkMode,
              hasLocationPermission: this.hasLocationPermission,
              refreshIntervalSec: this.settings.refreshIntervalSec,
              isActive: this.activeTab === AppTab.WIFI,
              isCompact: this.isCompactWidth(),
              onSelectBand: (b: WifiBandFilter) => {
                this.wifiBandFilter = b;
              },
              onSelectListMode: (m: WifiListMode) => {
                this.wifiListMode = m;
              },
              onSearchQueryChange: (q: string) => {
                this.wifiSearchQuery = q;
              },
              onRefreshScan: () => {
                if (this.settings.isFrozen) {
                  this.showToast('当前已锁定数据，请先点击顶部「锁」恢复实时采样');
                  return;
                }
                this.sampleAllOnce();
                this.showToast(
                  this.hasLocationPermission
                    ? '已刷新周边 WiFi 列表与信道分析'
                    : '已刷新当前连接信息；扫描周边 WiFi 需先授予位置权限'
                );
              },
              onRequestPermission: () => {
                this.requestLocationPermission();
              }
            })
          }

          TabContent() {
            LocationView({
              location: this.locationState,
              usedOnlyFilter: this.locationUsedOnly,
              chartMode: this.locationChartMode,
              privacyMask: this.settings.privacyMaskEnabled,
              darkMode: this.settings.darkMode,
              hasLocationPermission: this.hasLocationPermission,
              isActive: this.activeTab === AppTab.LOCATION,
              isCompact: this.isCompactWidth(),
              onToggleUsedOnly: (usedOnly: boolean) => {
                this.locationUsedOnly = usedOnly;
              },
              onSelectChartMode: (m: LocationChartMode) => {
                this.locationChartMode = m;
              },
              onOpenNmea: () => {
                if (!this.settings.isFrozen) {
                  this.flushPendingLocationState();
                }
                this.showNmeaSheet = true;
              },
              onCopyCoordinates: () => {
                this.handleCopyCoordinates();
              },
              onRequestPermission: () => {
                this.requestLocationPermission();
              }
            })
          }

          TabContent() {
            DeviceView({
              device: this.deviceState,
              darkMode: this.settings.darkMode,
              isCompact: this.isCompactWidth()
            })
          }
        }
        .barHeight(0)
        .scrollable(false)
        .animationDuration(200)
        .clip(true)
        .layoutWeight(1)
        .width('100%')
        .onAnimationStart((_index: number, targetIndex: number) => {
          const nextTab: AppTab = this.tabFromIndex(targetIndex);
          if (nextTab === AppTab.LOCATION) {
            this.flushPendingLocationState();
          }
          this.activeTab = nextTab;
        })
        .onChange((idx: number) => {
          this.switchTab(this.tabFromIndex(idx), false);
        })

        // Bottom Navigation Bar
        Column() {
          Divider().strokeWidth(0.7).color(this.palette().divider)
          Row({ space: 6 }) {
            BottomTabButton({
              label: '蜂窝',
              symbol: '📶',
              active: this.activeTab === AppTab.CELLULAR,
              darkMode: this.settings.darkMode,
              onTap: () => {
                this.switchTab(AppTab.CELLULAR);
              }
            }).layoutWeight(1)
            BottomTabButton({
              label: 'WiFi',
              symbol: '📡',
              active: this.activeTab === AppTab.WIFI,
              darkMode: this.settings.darkMode,
              onTap: () => {
                this.switchTab(AppTab.WIFI);
              }
            }).layoutWeight(1)
            BottomTabButton({
              label: '位置',
              symbol: '🧭',
              active: this.activeTab === AppTab.LOCATION,
              darkMode: this.settings.darkMode,
              onTap: () => {
                this.switchTab(AppTab.LOCATION);
              }
            }).layoutWeight(1)
            BottomTabButton({
              label: '设备',
              symbol: '📱',
              active: this.activeTab === AppTab.DEVICE,
              darkMode: this.settings.darkMode,
              onTap: () => {
                this.switchTab(AppTab.DEVICE);
              }
            }).layoutWeight(1)
          }
          .width('100%')
          .constraintSize({ maxWidth: 680 })
          .padding({ left: 10, right: 10, top: 6, bottom: 8 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(this.palette().card)
        .bindSheet($$this.showNmeaSheet, this.NmeaSheetBuilder(), {
          detents: [SheetSize.MEDIUM, SheetSize.LARGE],
          dragBar: true,
          backgroundColor: this.palette().card
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.palette().canvas)

      if (this.showMetricGuide) {
        this.MetricGuideOverlay()
      }

      if (this.showPrivacyDialog) {
        this.PrivacyPolicyOverlay()
      }
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_oldArea: Area, newArea: Area) => {
      const nextW: number = Number(newArea.width);
      const nextH: number = Number(newArea.height);
      if (Number.isFinite(nextW) && nextW > 0 && Math.abs(nextW - this.windowWidthVp) > 0.5) {
        this.windowWidthVp = nextW;
      }
      if (Number.isFinite(nextH) && nextH > 0 && Math.abs(nextH - this.windowHeightVp) > 0.5) {
        this.windowHeightVp = nextH;
      }
    })
  }
}
