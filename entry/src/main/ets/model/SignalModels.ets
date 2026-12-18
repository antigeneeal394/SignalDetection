export enum SignalQuality {
  EXCELLENT = 'EXCELLENT',
  GOOD = 'GOOD',
  FAIR = 'FAIR',
  POOR = 'POOR',
  UNKNOWN = 'UNKNOWN'
}

export enum CellularMetricType {
  RSRP = 'RSRP',
  RSRQ = 'RSRQ',
  SINR = 'SINR'
}

export enum WifiBandFilter {
  BAND_24G = '2.4G',
  BAND_5G = '5G',
  BAND_6G = '6G',
  ALL = 'ALL'
}

export enum WifiListMode {
  AP = 'AP',
  MAC = 'MAC'
}

export enum GnssConstellation {
  GPS = 'GPS',
  BEIDOU = 'BDS',
  GLONASS = 'GLO',
  GALILEO = 'GAL',
  QZSS = 'QZSS',
  SBAS = 'SBAS',
  OTHER = 'OTHER'
}

export enum AppTab {
  CELLULAR = 0,
  WIFI = 1,
  LOCATION = 2,
  DEVICE = 3
}

export interface SignalSample {
  timestampMs: number;
  rsrp: number | null;
  rsrq: number | null;
  sinr: number | null;
}

export interface ServingCellInfo {
  dataNetworkType: string;
  cellType: string;
  band: string;
  arfcn: number | null;
  pci: number | null;
  tac: number | null;
  ci: string;
  enbId: string;
  bandwidthMhz: string;
  rsrp: number | null;
  rsrq: number | null;
  sinr: number | null;
  signalLevel: number;
  nsaStatus: string;
  isCaActive: boolean;
  apiRestrictedHint: boolean;
}

export interface NeighborCellInfo {
  cellType: string;
  band: string;
  arfcn: number | null;
  pci: number | null;
  rssi: number | null;
  rsrp: number | null;
  rsrq: number | null;
}

export interface SimSlotState {
  slotIndex: number;
  hasSim: boolean;
  carrierName: string;
  mcc: string;
  mnc: string;
  countryIso: string;
  isRoaming: boolean;
  isDefaultData: boolean;
  regStateLabel: string;
  servingCell: ServingCellInfo;
  neighborCells: NeighborCellInfo[];
  history: SignalSample[];
}

export interface ConnectedWifiInfo {
  isConnected: boolean;
  ssid: string;
  bssid: string;
  rssi: number | null;
  linkSpeedMbps: number | null;
  txLinkSpeedMbps: number | null;
  rxLinkSpeedMbps: number | null;
  frequencyMhz: number | null;
  channel: number | null;
  bandwidthMhz: number | null;
  wifiStandard: number;
  wifiStandardName: string;
  securityType: string;
  deviceName: string;
  ipv4Address: string;
  ipv6Address: string;
  gatewayIp: string;
  dnsServers: string;
  subnetMask: string;
}

export interface WifiAccessPoint {
  ssid: string;
  bssid: string;
  rssi: number;
  frequencyMhz: number;
  channel: number;
  centerChannel: number;
  bandwidthMhz: number;
  wifiStandard: number;
  band: WifiBandFilter;
  securityLabel: string;
}

export interface WifiApGroup {
  ssidKey: string;
  displayName: string;
  primaryAp: WifiAccessPoint;
  nodes: WifiAccessPoint[];
}

export interface WifiRssiSample {
  timestampMs: number;
  rssi: number;
}

export interface WifiTabState {
  wifiEnabled: boolean;
  connected: ConnectedWifiInfo;
  history: WifiRssiSample[];
  scanResults: WifiAccessPoint[];
  lastScanTimeMs: number;
}

export interface SatelliteInfo {
  svid: number;
  constellation: GnssConstellation;
  azimuthDeg: number;
  elevationDeg: number;
  cn0DbHz: number;
  carrierFrequencyMhz: number | null;
  hasAlmanac: boolean;
  hasEphemeris: boolean;
  usedInFix: boolean;
}

export interface NmeaEntry {
  timestampMs: number;
  sentence: string;
}

export interface LocationTabState {
  coordinateType: string;
  longitude: number | null;
  latitude: number | null;
  provider: string;
  accuracyMeters: number | null;
  altitudeMeters: number | null;
  bearingDeg: number | null;
  speedMps: number | null;
  gnssHardware: string;
  fixTimestampMs: number | null;
  locationServiceEnabled: boolean;
  satellites: SatelliteInfo[];
  nmeaLogs: NmeaEntry[];
}

export interface HardwareInfo {
  brand: string;
  manufacture: string;
  marketName: string;
  model: string;
  hardwareModel: string;
  abiList: string;
  displayVersion: string;
  productSeries: string;
  softwareModel: string;
  deviceType: string;
  screenSizeInches: string;
  screenResolution: string;
  screenDensityDpi: string;
  maxRefreshRateHz: string;
  storageUsedGb: number;
  storageTotalGb: number;
}

export interface BatteryInfoData {
  status: string;
  technology: string;
  health: string;
  powerSource: string;
  levelPercent: number;
  voltageVolts: number;
  temperatureCelsius: number;
  nowCurrentMa: string;
}

export interface SystemInfoData {
  distributionOSName: string;
  distributionOSVersion: string;
  osFullName: string;
  sdkApiVersion: number;
  firstApiVersion: number;
  osReleaseType: string;
  securityPatchTag: string;
  bootloaderVersion: string;
  versionId: string;
  buildType: string;
}

export interface DeviceTabState {
  hardware: HardwareInfo;
  battery: BatteryInfoData;
  system: SystemInfoData;
}

export interface AppSettings {
  refreshIntervalSec: number;
  darkMode: boolean;
  privacyMaskEnabled: boolean;
  isFrozen: boolean;
  keepScreenOn: boolean;
  demoMode: boolean;
}

export function createEmptyServingCell(): ServingCellInfo {
  return {
    dataNetworkType: '-',
    cellType: '-',
    band: '-',
    arfcn: null,
    pci: null,
    tac: null,
    ci: '-',
    enbId: '-',
    bandwidthMhz: '-',
    rsrp: null,
    rsrq: null,
    sinr: null,
    signalLevel: 0,
    nsaStatus: '-',
    isCaActive: false,
    apiRestrictedHint: false
  };
}

export function createEmptySimSlot(slotIndex: number): SimSlotState {
  return {
    slotIndex: slotIndex,
    hasSim: false,
    carrierName: '未插卡',
    mcc: '-',
    mnc: '-',
    countryIso: '-',
    isRoaming: false,
    isDefaultData: false,
    regStateLabel: '未注册',
    servingCell: createEmptyServingCell(),
    neighborCells: [],
    history: []
  };
}

export function createEmptyWifiState(): WifiTabState {
  return {
    wifiEnabled: false,
    connected: {
      isConnected: false,
      ssid: '未连接 WiFi',
      bssid: '-',
      rssi: null,
      linkSpeedMbps: null,
      txLinkSpeedMbps: null,
      rxLinkSpeedMbps: null,
      frequencyMhz: null,
      channel: null,
      bandwidthMhz: null,
      wifiStandard: 0,
      wifiStandardName: '-',
      securityType: '-',
      deviceName: 'HarmonyOS',
      ipv4Address: '-',
      ipv6Address: '-',
      gatewayIp: '-',
      dnsServers: '-',
      subnetMask: '-'
    },
    history: [],
    scanResults: [],
    lastScanTimeMs: 0
  };
}

export function createEmptyLocationState(): LocationTabState {
  return {
    coordinateType: 'WGS-84',
    longitude: null,
    latitude: null,
    provider: 'GNSS',
    accuracyMeters: null,
    altitudeMeters: null,
    bearingDeg: null,
    speedMps: null,
    gnssHardware: 'HarmonyOS GNSS',
    fixTimestampMs: null,
    locationServiceEnabled: true,
    satellites: [],
    nmeaLogs: []
  };
}

export function createEmptyDeviceState(): DeviceTabState {
  return {
    hardware: {
      brand: '-',
      manufacture: '-',
      marketName: '-',
      model: '-',
      hardwareModel: '-',
      abiList: '-',
      displayVersion: '-',
      productSeries: '-',
      softwareModel: '-',
      deviceType: '-',
      screenSizeInches: '-',
      screenResolution: '-',
      screenDensityDpi: '-',
      maxRefreshRateHz: '-',
      storageUsedGb: 0,
      storageTotalGb: 0
    },
    battery: {
      status: '-',
      technology: '-',
      health: '-',
      powerSource: '-',
      levelPercent: 0,
      voltageVolts: 0,
      temperatureCelsius: 0,
      nowCurrentMa: '-'
    },
    system: {
      distributionOSName: 'HarmonyOS',
      distributionOSVersion: '-',
      osFullName: '-',
      sdkApiVersion: 0,
      firstApiVersion: 0,
      osReleaseType: '-',
      securityPatchTag: '-',
      bootloaderVersion: '-',
      versionId: '-',
      buildType: '-'
    }
  };
}

export function createDefaultSettings(): AppSettings {
  return {
    refreshIntervalSec: 2,
    darkMode: false,
    privacyMaskEnabled: false,
    isFrozen: false,
    keepScreenOn: false,
    demoMode: false
  };
}
