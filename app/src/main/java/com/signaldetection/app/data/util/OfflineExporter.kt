package com.signaldetection.app.data.util

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.signaldetection.app.data.model.SignalUiState
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 100% offline text report builder & exporter (Clipboard, MediaStore Downloads, System Share).
 */
object OfflineExporter {

    fun buildFullTextReport(state: SignalUiState): String {
        val privacy = state.settings.privacyMaskEnabled
        val timeFmt = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.getDefault())
        val now = timeFmt.format(Date())
        val sb = StringBuilder()

        sb.appendLine("========================================")
        sb.appendLine("       清讯信号 · 离线检测诊断报告")
        sb.appendLine("========================================")
        sb.appendLine("生成时间: $now")
        sb.appendLine("数据模式: ${if (state.settings.demoMode) "离线演示数据" else "本机实时硬件采集（离线）"}")
        sb.appendLine("隐私遮罩: ${if (privacy) "已开启（敏感信息已脱敏）" else "未开启"}")
        sb.appendLine()

        // 1. Cellular
        sb.appendLine("【一、蜂窝移动网络信号】")
        state.simSlots.forEach { slot ->
            sb.appendLine("▶ 卡槽 ${slot.slotIndex + 1}: ${slot.carrierName} (MCC=${slot.mcc}, MNC=${slot.mnc})")
            if (slot.hasSim) {
                val cell = slot.servingCell
                sb.appendLine("  数据网: ${cell.dataNetworkType} | 小区类型: ${cell.cellType}")
                sb.appendLine(
                    "  频段: ${cell.band} | 频点: ${cell.arfcn ?: "-"} | PCI: ${cell.pci ?: "-"} | " +
                        "TAC: ${SignalConverters.maskIfPrivate(cell.tac?.toString() ?: "-", privacy)}"
                )
                sb.appendLine(
                    "  CI: ${SignalConverters.maskIfPrivate(cell.ci?.toString() ?: "-", privacy)} | " +
                        "带宽: ${SignalConverters.formatBandwidthMhz(cell.bandwidthKhz)}"
                )
                sb.appendLine(
                    "  信号强度: RSRP=${cell.rsrp?.let { "$it dBm" } ?: "-"} " +
                        "(${SignalConverters.gradeRsrp(cell.rsrp).label}), " +
                        "RSRQ=${cell.rsrq?.let { "$it dB" } ?: "-"}, " +
                        "SINR=${cell.sinr?.let { String.format(Locale.US, "%.1f dB", it) } ?: "-"}"
                )
                sb.appendLine("  邻小区数量: ${slot.neighborCells.size}")
                slot.neighborCells.take(12).forEachIndexed { idx, nc ->
                    sb.appendLine(
                        "    #${idx + 1} [${nc.band}] ARFCN=${nc.arfcn ?: "-"} PCI=${nc.pci ?: "-"} " +
                            "RSRP=${nc.rsrp ?: "-"} RSRQ=${nc.rsrq ?: "-"}"
                    )
                }
            } else {
                sb.appendLine("  状态: 未检测到 SIM 卡")
            }
            sb.appendLine()
        }

        // 2. WiFi
        sb.appendLine("【二、WiFi 无线信号】")
        val w = state.wifi.connected
        if (w.isConnected) {
            sb.appendLine("  已连接 SSID: ${SignalConverters.maskIfPrivate(w.ssid, privacy, 3)}")
            sb.appendLine("  信号强度: ${w.rssi ?: "-"} dBm (${SignalConverters.gradeWifiRssi(w.rssi).label})")
            sb.appendLine("  速率: ${w.linkSpeedMbps ?: "-"} Mbps | 频率: ${w.frequencyMhz ?: "-"} MHz | 信道: ${w.channel ?: "-"}")
            sb.appendLine("  标准: ${w.wifiStandardName} | 加密: ${w.securityType}")
            sb.appendLine("  本机 IPv4: ${SignalConverters.maskIfPrivate(w.ipv4Address, privacy)} | 网关: ${SignalConverters.maskIfPrivate(w.gatewayIp, privacy)}")
            sb.appendLine("  路由 MAC: ${SignalConverters.maskIfPrivate(w.bssid, privacy)} | DNS: ${SignalConverters.maskIfPrivate(w.dnsServers, privacy)}")
            sb.appendLine("  子网掩码: ${w.subnetMask}")
        } else {
            sb.appendLine("  当前未连接 WiFi")
        }
        sb.appendLine("  周边热点总数: ${state.wifi.scanResults.size}")
        state.wifi.scanResults.take(15).forEachIndexed { idx, ap ->
            sb.appendLine(
                "    #${idx + 1} ${SignalConverters.maskIfPrivate(ap.ssid.ifBlank { "<隐藏网络>" }, privacy, 3)} | " +
                    "${SignalConverters.maskIfPrivate(ap.bssid, privacy)} | ${ap.rssi} dBm | " +
                    "${ap.frequencyMhz} MHz (CH ${ap.channel}, ${ap.bandwidthMhz}MHz, WiFi ${ap.wifiStandard})"
            )
        }
        sb.appendLine()

        // 3. Location & GNSS
        sb.appendLine("【三、位置与 GNSS 卫星】")
        val loc = state.location
        val usedSats = loc.satellites.count { it.usedInFix }
        sb.appendLine("  坐标系: ${loc.coordinateType} | 定位方式: ${loc.provider}")
        sb.appendLine("  经度: ${SignalConverters.maskCoordinate(loc.longitude, privacy)} | 纬度: ${SignalConverters.maskCoordinate(loc.latitude, privacy)}")
        sb.appendLine("  精度: ${loc.accuracyMeters?.let { String.format(Locale.US, "%.1f m", it) } ?: "-"} | 高度: ${loc.altitudeMeters?.let { String.format(Locale.US, "%.1f m", it) } ?: "-"}")
        sb.appendLine("  方位: ${SignalConverters.bearingToCompass(loc.bearingDeg)} | 硬件: ${loc.gnssHardware}")
        sb.appendLine("  卫星统计: 参与定位 $usedSats / 可见 ${loc.satellites.size}")
        sb.appendLine()

        // 4. Device
        sb.appendLine("【四、设备与系统信息】")
        val hw = state.device.hardware
        val bat = state.device.battery
        val sys = state.device.system
        sb.appendLine("  机型: ${hw.brand} ${hw.model} (${hw.hardware})")
        sb.appendLine("  基带: ${hw.baseband}")
        sb.appendLine("  屏幕: ${hw.screenSizeInches} | ${hw.screenResolution} | ${hw.screenDensityDpi} | ${hw.maxRefreshRateHz}")
        sb.appendLine(
            "  内存: ${String.format(Locale.US, "%.2f/%.2f GB", hw.ramUsedGb, hw.ramTotalGb)} | " +
                "存储: ${String.format(Locale.US, "%.2f/%.2f GB", hw.storageUsedGb, hw.storageTotalGb)}"
        )
        sb.appendLine(
            "  电池: ${String.format(Locale.US, "%.0f%%", bat.levelPercent)} (${bat.status}, ${bat.health}, " +
                "${String.format(Locale.US, "%.2f V", bat.voltageVolts)}, ${String.format(Locale.US, "%.1f °C", bat.temperatureCelsius)}, ${bat.capacityMah})"
        )
        sb.appendLine("  系统: Android ${sys.release} (SDK ${sys.sdkInt}, ${sys.versionName}) | 内核 ${sys.osVersion}")

        return sb.toString()
    }

    fun copyToClipboard(context: Context, text: String, label: String = "清讯信号离线报告") {
        val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        cm.setPrimaryClip(ClipData.newPlainText(label, text))
    }

    fun saveToDownloads(context: Context, text: String): Result<String> {
        val fileName = "SignalClear_${SimpleDateFormat("yyyyMMdd_HHmmss", Locale.US).format(Date())}.txt"
        return runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                    put(MediaStore.Downloads.MIME_TYPE, "text/plain")
                    put(MediaStore.Downloads.RELATIVE_PATH, "${Environment.DIRECTORY_DOWNLOADS}/SignalClear")
                }
                val resolver = context.contentResolver
                val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: error("无法创建下载文件")
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(text.toByteArray(Charsets.UTF_8))
                } ?: error("无法写入文件内容")
                "Downloads/SignalClear/$fileName"
            } else {
                val dir = File(context.getExternalFilesDir(Environment.DIRECTORY_DOCUMENTS), "SignalClear")
                if (!dir.exists()) dir.mkdirs()
                val outFile = File(dir, fileName)
                outFile.writeText(text, Charsets.UTF_8)
                outFile.absolutePath
            }
        }
    }

    fun shareOfflineText(context: Context, text: String) {
        val intent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_SUBJECT, "清讯信号离线检测报告")
            putExtra(Intent.EXTRA_TEXT, text)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(Intent.createChooser(intent, "离线分享检测报告"))
    }
}
