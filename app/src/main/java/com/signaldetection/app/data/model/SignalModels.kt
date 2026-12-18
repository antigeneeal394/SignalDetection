package com.signaldetection.app.data.model

enum class SignalQuality(val label: String) {
    EXCELLENT("极佳"),
    GOOD("良好"),
    FAIR("一般"),
    POOR("较差"),
    UNKNOWN("未知")
}

enum class CellularMetricType(val label: String, val unit: String) {
    RSRP("RSRP", "dBm"),
    RSRQ("RSRQ", "dB"),
    SINR("SINR", "dB")
}

data class SignalSample(
    val timestampMs: Long,
    val rsrp: Int?,
    val rsrq: Int?,
    val sinr: Float?
)

data class ServingCellInfo(
    val dataNetworkType: String = "-",
    val cellType: String = "-",
    val band: String = "-",
    val arfcn: Int? = null,
    val pci: Int? = null,
    val tac: Int? = null,
    val ci: Long? = null,
    val enbId: Long? = null,
    val bandwidthKhz: Int? = null,
    val rssi: Int? = null,
    val rsrp: Int? = null,
    val rsrq: Int? = null,
    val sinr: Float? = null,
    val timingAdvance: Int? = null,
    val apiRestrictedHint: Boolean = false
)

data class NeighborCellInfo(
    val cellType: String,
    val band: String,
    val arfcn: Int?,
    val pci: Int?,
    val rssi: Int?,
    val rsrp: Int?,
    val rsrq: Int?
)

data class SimSlotState(
    val slotIndex: Int, // 0 = 卡槽 1, 1 = 卡槽 2
    val subscriptionId: Int = -1,
    val hasSim: Boolean = false,
    val carrierName: String = "未插卡",
    val simDisplayName: String = "卡槽 ${slotIndex + 1}",
    val mcc: String = "-",
    val mnc: String = "-",
    val countryIso: String = "-",
    val isRoaming: Boolean = false,
    val isDefaultData: Boolean = false,
    val servingCell: ServingCellInfo = ServingCellInfo(),
    val neighborCells: List<NeighborCellInfo> = emptyList(),
    val history: List<SignalSample> = emptyList()
)

enum class WifiBandFilter(val label: String) {
    BAND_24G("2.4G"),
    BAND_5G("5G"),
    BAND_6G("6G"),
    ALL("全部")
}

enum class WifiListMode(val label: String) {
    AP("AP"),
    MAC("MAC")
}

data class ConnectedWifiInfo(
    val isConnected: Boolean = false,
    val ssid: String = "未连接 WiFi",
    val bssid: String = "-",
    val rssi: Int? = null,
    val linkSpeedMbps: Int? = null,
    val txLinkSpeedMbps: Int? = null,
    val rxLinkSpeedMbps: Int? = null,
    val frequencyMhz: Int? = null,
    val channel: Int? = null,
    val bandwidthMhz: Int? = null,
    val wifiStandard: Int = 0, // 4, 5, 6, 7
    val wifiStandardName: String = "-",
    val securityType: String = "-",
    val deviceName: String = "-",
    val ipv4Address: String = "-",
    val ipv6Address: String = "-",
    val gatewayIp: String = "-",
    val dnsServers: String = "-",
    val subnetMask: String = "-"
)

data class WifiAccessPoint(
    val ssid: String,
    val bssid: String,
    val rssi: Int,
    val frequencyMhz: Int,
    val channel: Int,
    val centerChannel: Int,
    val bandwidthMhz: Int,
    val wifiStandard: Int, // 4, 5, 6, 7 (0 if legacy/unknown)
    val band: WifiBandFilter,
    val capabilities: String = ""
)

data class WifiRssiSample(
    val timestampMs: Long,
    val rssi: Int
)

data class WifiTabState(
    val wifiEnabled: Boolean = false,
    val connected: ConnectedWifiInfo = ConnectedWifiInfo(),
    val history: List<WifiRssiSample> = emptyList(),
    val scanResults: List<WifiAccessPoint> = emptyList(),
    val lastScanTimeMs: Long = 0L,
    val scanThrottledNotice: Boolean = false
)

enum class GnssConstellation(val shortName: String, val displayName: String, val badgeCode: String) {
    GPS("GPS", "GPS (美国)", "US"),
    GLONASS("GLO", "GLONASS (俄)", "RU"),
    QZSS("QZSS", "QZSS (日本)", "JP"),
    BEIDOU("BDS", "北斗 (中国)", "CN"),
    GALILEO("GAL", "Galileo (欧盟)", "EU"),
    SBAS("SBAS", "SBAS", "SB"),
    IRNSS("NavIC", "NavIC (印度)", "IN"),
    UNKNOWN("OTHER", "其他", "OT")
}

data class SatelliteInfo(
    val svid: Int,
    val constellation: GnssConstellation,
    val azimuthDeg: Float,
    val elevationDeg: Float,
    val cn0DbHz: Float,
    val carrierFrequencyMhz: Float?,
    val hasAlmanac: Boolean,
    val hasEphemeris: Boolean,
    val usedInFix: Boolean
)

data class NmeaEntry(
    val timestampMs: Long,
    val sentence: String
)

data class LocationTabState(
    val coordinateType: String = "WGS-84",
    val longitude: Double? = null,
    val latitude: Double? = null,
    val provider: String = "-",
    val accuracyMeters: Float? = null,
    val altitudeMeters: Double? = null,
    val bearingDeg: Float? = null,
    val speedMps: Float? = null,
    val gnssHardware: String = "-",
    val fixTimestampMs: Long? = null,
    val locationServiceEnabled: Boolean = true,
    val satellites: List<SatelliteInfo> = emptyList(),
    val nmeaLogs: List<NmeaEntry> = emptyList()
)

data class HardwareInfo(
    val brand: String = "-",
    val model: String = "-",
    val hardware: String = "-",
    val socModel: String = "-",
    val supportedAbis: String = "-",
    val buildId: String = "-",
    val display: String = "-",
    val board: String = "-",
    val product: String = "-",
    val device: String = "-",
    val baseband: String = "-",
    val screenSizeInches: String = "-",
    val screenResolution: String = "-",
    val screenDensityDpi: String = "-",
    val maxRefreshRateHz: String = "-",
    val ramUsedGb: Double = 0.0,
    val ramTotalGb: Double = 0.0,
    val storageUsedGb: Double = 0.0,
    val storageTotalGb: Double = 0.0
)

data class BatteryInfo(
    val status: String = "-",
    val technology: String = "-",
    val health: String = "-",
    val powerSource: String = "-",
    val levelPercent: Float = 0f,
    val voltageVolts: Float = 0f,
    val temperatureCelsius: Float = 0f,
    val capacityMah: String = "-"
)

data class SystemInfo(
    val sdkInt: Int = 0,
    val release: String = "-",
    val versionName: String = "-",
    val securityPatch: String = "-",
    val bootloader: String = "-",
    val javaVm: String = "-",
    val osArchitecture: String = "-",
    val osVersion: String = "-",
    val runtimeVersion: String = "-"
)

data class DeviceTabState(
    val hardware: HardwareInfo = HardwareInfo(),
    val battery: BatteryInfo = BatteryInfo(),
    val system: SystemInfo = SystemInfo()
)

enum class AppTab(val label: String) {
    CELLULAR("蜂窝"),
    WIFI("WiFi"),
    LOCATION("位置"),
    DEVICE("设备")
}

data class AppSettings(
    val refreshIntervalSec: Int = 2,
    val darkMode: Boolean = false,
    val privacyMaskEnabled: Boolean = false,
    val isFrozen: Boolean = false,
    val keepScreenOn: Boolean = false,
    val demoMode: Boolean = false
)

data class SignalUiState(
    val activeTab: AppTab = AppTab.CELLULAR,
    val selectedSimSlot: Int = 0,
    val selectedCellularMetric: CellularMetricType = CellularMetricType.RSRP,
    val wifiBandFilter: WifiBandFilter = WifiBandFilter.ALL,
    val wifiListMode: WifiListMode = WifiListMode.AP,
    val locationUsedOnlyFilter: Boolean = false,
    val simSlots: List<SimSlotState> = listOf(SimSlotState(0), SimSlotState(1)),
    val wifi: WifiTabState = WifiTabState(),
    val location: LocationTabState = LocationTabState(),
    val device: DeviceTabState = DeviceTabState(),
    val settings: AppSettings = AppSettings(),
    val hasLocationPermission: Boolean = false,
    val hasPhoneStatePermission: Boolean = false,
    val statusMessage: String? = null
)
