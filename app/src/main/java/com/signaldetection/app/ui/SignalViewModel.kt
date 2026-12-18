package com.signaldetection.app.ui

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.signaldetection.app.data.collector.CellularCollector
import com.signaldetection.app.data.collector.DeviceInfoCollector
import com.signaldetection.app.data.collector.LocationGnssCollector
import com.signaldetection.app.data.collector.WifiCollector
import com.signaldetection.app.data.model.AppTab
import com.signaldetection.app.data.model.CellularMetricType
import com.signaldetection.app.data.model.SignalSample
import com.signaldetection.app.data.model.SignalUiState
import com.signaldetection.app.data.model.WifiBandFilter
import com.signaldetection.app.data.model.WifiListMode
import com.signaldetection.app.data.model.WifiRssiSample
import com.signaldetection.app.data.util.DemoDataProvider
import com.signaldetection.app.data.util.OfflineExporter
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class SignalViewModel(application: Application) : AndroidViewModel(application) {

    private val appContext = application.applicationContext
    private val cellularCollector = CellularCollector(appContext)
    private val wifiCollector = WifiCollector(appContext)
    private val locationCollector = LocationGnssCollector(appContext)
    private val deviceCollector = DeviceInfoCollector(appContext)

    private val _uiState = MutableStateFlow(SignalUiState())
    val uiState: StateFlow<SignalUiState> = _uiState.asStateFlow()

    private var demoTick = 0

    init {
        refreshPermissions()
        // Collect live GNSS & Location stream into UI state whenever not frozen and not in demo mode
        viewModelScope.launch {
            locationCollector.state.collect { locState ->
                _uiState.update { current ->
                    if (current.settings.isFrozen || current.settings.demoMode) {
                        current
                    } else {
                        current.copy(location = locState)
                    }
                }
            }
        }

        // Main periodic telemetry sampling loop
        viewModelScope.launch {
            while (isActive) {
                val settings = _uiState.value.settings
                if (!settings.isFrozen) {
                    sampleAllTelemetry(settings.demoMode)
                }
                delay(settings.refreshIntervalSec.coerceIn(1, 10) * 1000L)
            }
        }
    }

    fun refreshPermissions() {
        val (hasLocation, hasPhone) = cellularCollector.hasRequiredPermissions()
        _uiState.update {
            it.copy(
                hasLocationPermission = hasLocation,
                hasPhoneStatePermission = hasPhone
            )
        }
        if (hasLocation && !_uiState.value.settings.demoMode) {
            locationCollector.start()
        }
    }

    fun startSensors() {
        refreshPermissions()
        if (_uiState.value.hasLocationPermission && !_uiState.value.settings.demoMode) {
            locationCollector.start()
        }
    }

    fun stopSensors() {
        locationCollector.stop()
    }

    private suspend fun sampleAllTelemetry(demoMode: Boolean) {
        val now = System.currentTimeMillis()
        if (demoMode) {
            demoTick++
            val realDevice = withContext(Dispatchers.IO) { deviceCollector.collect() }
            _uiState.update { current ->
                current.copy(
                    simSlots = DemoDataProvider.buildSimSlots(demoTick, current.simSlots),
                    wifi = DemoDataProvider.buildWifi(demoTick, current.wifi),
                    location = DemoDataProvider.buildLocation(demoTick),
                    device = DemoDataProvider.buildDeviceFallback(realDevice)
                )
            }
            return
        }

        val snapshot = _uiState.value
        val (updatedSlots, updatedWifi, updatedDevice) = withContext(Dispatchers.IO) {
            val rawSlots = cellularCollector.collectSlots(snapshot.simSlots).map { slot ->
                val cell = slot.servingCell
                val nextHistory = if (slot.hasSim && (cell.rsrp != null || cell.rsrq != null || cell.sinr != null)) {
                    (slot.history + SignalSample(now, cell.rsrp, cell.rsrq, cell.sinr)).takeLast(32)
                } else {
                    slot.history
                }
                slot.copy(history = nextHistory)
            }

            val rawWifi = wifiCollector.collect(snapshot.wifi)
            val wifiRssi = rawWifi.connected.rssi
            val nextWifiHistory = if (rawWifi.connected.isConnected && wifiRssi != null) {
                (rawWifi.history + WifiRssiSample(now, wifiRssi)).takeLast(32)
            } else {
                rawWifi.history
            }

            val dev = deviceCollector.collect()
            Triple(rawSlots, rawWifi.copy(history = nextWifiHistory), dev)
        }

        _uiState.update { current ->
            if (current.settings.isFrozen || current.settings.demoMode) {
                current
            } else {
                current.copy(
                    simSlots = updatedSlots,
                    wifi = updatedWifi,
                    device = updatedDevice
                )
            }
        }
    }

    fun selectTab(tab: AppTab) {
        _uiState.update { it.copy(activeTab = tab) }
    }

    fun selectSimSlot(index: Int) {
        _uiState.update { it.copy(selectedSimSlot = index.coerceIn(0, 1)) }
    }

    fun selectCellularMetric(metric: CellularMetricType) {
        _uiState.update { it.copy(selectedCellularMetric = metric) }
    }

    fun selectWifiBand(band: WifiBandFilter) {
        _uiState.update { it.copy(wifiBandFilter = band) }
    }

    fun selectWifiListMode(mode: WifiListMode) {
        _uiState.update { it.copy(wifiListMode = mode) }
    }

    fun triggerWifiScan() {
        if (_uiState.value.settings.demoMode) {
            postMessage("演示模式下已刷新周边热点")
            return
        }
        val started = wifiCollector.triggerScan()
        postMessage(
            if (started) "已触发周边 WiFi 扫描" else "系统扫描频率受限，正在展示最近一次扫描结果"
        )
        viewModelScope.launch { sampleAllTelemetry(false) }
    }

    fun setLocationUsedOnly(usedOnly: Boolean) {
        _uiState.update { it.copy(locationUsedOnlyFilter = usedOnly) }
    }

    fun clearNmeaLogs() {
        locationCollector.clearNmea()
        _uiState.update { it.copy(location = it.location.copy(nmeaLogs = emptyList())) }
        postMessage("已清空 NMEA 缓存")
    }

    fun copyNmeaLogs() {
        val text = _uiState.value.location.nmeaLogs.joinToString("\n") { it.sentence }
        if (text.isBlank()) {
            postMessage("暂无可复制的 NMEA 报文")
            return
        }
        OfflineExporter.copyToClipboard(appContext, text, "NMEA 原始报文")
        postMessage("已复制 ${_uiState.value.location.nmeaLogs.size} 条 NMEA 报文")
    }

    fun copyCoordinates() {
        val loc = _uiState.value.location
        if (loc.latitude == null || loc.longitude == null) {
            postMessage("尚未获取到有效经纬度")
            return
        }
        val coord = "${String.format(java.util.Locale.US, "%.6f", loc.longitude)}, ${String.format(java.util.Locale.US, "%.6f", loc.latitude)}"
        OfflineExporter.copyToClipboard(appContext, coord, "WGS-84 经纬度")
        postMessage("已复制坐标: $coord")
    }

    fun togglePrivacyMask(enabled: Boolean = !_uiState.value.settings.privacyMaskEnabled) {
        _uiState.update { it.copy(settings = it.settings.copy(privacyMaskEnabled = enabled)) }
        postMessage(if (enabled) "已开启隐私遮罩（敏感信息已脱敏）" else "已关闭隐私遮罩")
    }

    fun toggleFreeze(frozen: Boolean = !_uiState.value.settings.isFrozen) {
        _uiState.update { it.copy(settings = it.settings.copy(isFrozen = frozen)) }
        postMessage(if (frozen) "已锁定当前数据，便于截图查看" else "已恢复实时信号采样")
    }

    fun toggleDarkMode(dark: Boolean = !_uiState.value.settings.darkMode) {
        _uiState.update { it.copy(settings = it.settings.copy(darkMode = dark)) }
    }

    fun toggleKeepScreenOn(enabled: Boolean) {
        _uiState.update { it.copy(settings = it.settings.copy(keepScreenOn = enabled)) }
    }

    fun setRefreshInterval(seconds: Int) {
        _uiState.update { it.copy(settings = it.settings.copy(refreshIntervalSec = seconds.coerceIn(1, 10))) }
        postMessage("采样间隔已设为 ${seconds} 秒")
    }

    fun setDemoMode(enabled: Boolean) {
        demoTick = 0
        if (enabled) {
            locationCollector.stop()
        } else if (_uiState.value.hasLocationPermission) {
            locationCollector.start()
        }
        _uiState.update { current ->
            current.copy(
                settings = current.settings.copy(demoMode = enabled, isFrozen = false),
                simSlots = current.simSlots.map { it.copy(history = emptyList()) },
                wifi = current.wifi.copy(history = emptyList())
            )
        }
        viewModelScope.launch { sampleAllTelemetry(enabled) }
        postMessage(if (enabled) "已切换至离线演示数据模式" else "已切换回本机真实硬件采样")
    }

    fun exportReportToDownloads() {
        val report = OfflineExporter.buildFullTextReport(_uiState.value)
        viewModelScope.launch(Dispatchers.IO) {
            val result = OfflineExporter.saveToDownloads(appContext, report)
            result.onSuccess { path ->
                postMessage("已保存离线报告至: $path")
            }.onFailure { err ->
                OfflineExporter.copyToClipboard(appContext, report)
                postMessage("保存失败(${err.message})，已自动复制到剪贴板")
            }
        }
    }

    fun copyFullReport() {
        val report = OfflineExporter.buildFullTextReport(_uiState.value)
        OfflineExporter.copyToClipboard(appContext, report)
        postMessage("已复制完整离线信号报告到剪贴板")
    }

    fun shareFullReport() {
        val report = OfflineExporter.buildFullTextReport(_uiState.value)
        OfflineExporter.shareOfflineText(appContext, report)
    }

    fun consumeStatusMessage() {
        _uiState.update { it.copy(statusMessage = null) }
    }

    private fun postMessage(msg: String) {
        _uiState.update { it.copy(statusMessage = msg) }
    }

    override fun onCleared() {
        super.onCleared()
        locationCollector.stop()
    }
}
