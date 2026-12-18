package com.signaldetection.app.data.collector

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.ScanResult
import android.net.wifi.WifiManager
import android.os.Build
import androidx.core.content.ContextCompat
import com.signaldetection.app.data.model.ConnectedWifiInfo
import com.signaldetection.app.data.model.WifiAccessPoint
import com.signaldetection.app.data.model.WifiTabState
import com.signaldetection.app.data.util.SignalConverters
import java.net.Inet4Address
import java.net.Inet6Address

/**
 * Pure offline WiFi connection & spectrum scan collector via WifiManager & ConnectivityManager.
 */
class WifiCollector(private val context: Context) {

    private val wifiManager =
        context.applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
    private val connectivityManager =
        context.applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager

    private var lastScanRequestMs: Long = 0L

    @SuppressLint("MissingPermission")
    fun triggerScan(): Boolean {
        val wm = wifiManager ?: return false
        if (!wm.isWifiEnabled) return false
        lastScanRequestMs = System.currentTimeMillis()
        @Suppress("DEPRECATION")
        return runCatching { wm.startScan() }.getOrDefault(false)
    }

    @SuppressLint("MissingPermission")
    fun collect(previous: WifiTabState): WifiTabState {
        val wm = wifiManager ?: return previous
        val enabled = runCatching { wm.isWifiEnabled }.getOrDefault(false)
        val hasLocation = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        // 1. Scan results
        val rawScans = if (enabled && hasLocation) {
            runCatching { wm.scanResults.orEmpty() }.getOrDefault(emptyList())
        } else {
            emptyList()
        }

        val accessPoints = rawScans
            .mapNotNull { mapScanResult(it) }
            .sortedByDescending { it.rssi }

        // 2. Active WiFi connection info
        val connected = collectConnectedInfo(wm, accessPoints, enabled)

        return previous.copy(
            wifiEnabled = enabled,
            connected = connected,
            scanResults = accessPoints,
            lastScanTimeMs = if (accessPoints.isNotEmpty()) System.currentTimeMillis() else previous.lastScanTimeMs
        )
    }

    @SuppressLint("MissingPermission")
    private fun collectConnectedInfo(
        wm: WifiManager,
        accessPoints: List<WifiAccessPoint>,
        enabled: Boolean
    ): ConnectedWifiInfo {
        if (!enabled) {
            return ConnectedWifiInfo(
                isConnected = false,
                ssid = "WiFi 已关闭",
                deviceName = "${Build.BRAND.uppercase()} ${Build.MODEL}"
            )
        }

        @Suppress("DEPRECATION")
        val info = runCatching { wm.connectionInfo }.getOrNull()
        val isWifiTransport = isWifiNetworkActive()

        if (info == null || info.networkId == -1 && !isWifiTransport || info.rssi <= -127) {
            return ConnectedWifiInfo(
                isConnected = false,
                ssid = "未连接 WiFi",
                deviceName = "${Build.BRAND.uppercase()} ${Build.MODEL}"
            )
        }

        val rawSsid = info.ssid?.removePrefix("\"")?.removeSuffix("\"") ?: ""
        val cleanSsid = when {
            rawSsid.isBlank() || rawSsid == "<unknown ssid>" -> "已连接 WiFi（需定位权限读取名称）"
            else -> rawSsid
        }
        val bssid = info.bssid?.takeIf { it.isNotBlank() && it != "02:00:00:00:00:00" } ?: "-"
        val freq = info.frequency.takeIf { it > 0 }
        val channel = SignalConverters.wifiFrequencyToChannel(freq)

        val matchedAp = accessPoints.firstOrNull {
            bssid != "-" && it.bssid.equals(bssid, ignoreCase = true)
        } ?: accessPoints.firstOrNull {
            rawSsid.isNotBlank() && it.ssid == rawSsid && it.frequencyMhz == freq
        }

        val stdInt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            mapWifiStandardInt(info.wifiStandard)
        } else {
            matchedAp?.wifiStandard ?: inferStandardFromFreq(freq)
        }

        val stdName = formatStandardLabel(stdInt)
        val security = parseSecurityType(matchedAp?.capabilities)

        val (ipv4, ipv6, gateway, dns, mask) = extractLinkNetworkDetails(wm)

        val txSpeed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            info.txLinkSpeedMbps.takeIf { it > 0 }
        } else null
        val rxSpeed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            info.rxLinkSpeedMbps.takeIf { it > 0 }
        } else null

        return ConnectedWifiInfo(
            isConnected = true,
            ssid = cleanSsid,
            bssid = bssid,
            rssi = info.rssi,
            linkSpeedMbps = info.linkSpeed.takeIf { it > 0 },
            txLinkSpeedMbps = txSpeed,
            rxLinkSpeedMbps = rxSpeed,
            frequencyMhz = freq,
            channel = channel,
            bandwidthMhz = matchedAp?.bandwidthMhz,
            wifiStandard = stdInt,
            wifiStandardName = stdName,
            securityType = security,
            deviceName = Build.BRAND.uppercase(),
            ipv4Address = ipv4,
            ipv6Address = ipv6,
            gatewayIp = gateway,
            dnsServers = dns,
            subnetMask = mask
        )
    }

    private fun isWifiNetworkActive(): Boolean {
        val cm = connectivityManager ?: return false
        val active = cm.activeNetwork ?: return false
        val caps = cm.getNetworkCapabilities(active) ?: return false
        return caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
    }

    private data class LinkDetails(
        val ipv4: String,
        val ipv6: String,
        val gateway: String,
        val dns: String,
        val subnetMask: String
    )

    private fun extractLinkNetworkDetails(wm: WifiManager): LinkDetails {
        val cm = connectivityManager
        val wifiNetwork = cm?.allNetworks?.firstOrNull { net ->
            cm.getNetworkCapabilities(net)?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        } ?: cm?.activeNetwork

        val linkProps = wifiNetwork?.let { cm?.getLinkProperties(it) }
        if (linkProps != null) {
            val ipv4Link = linkProps.linkAddresses.firstOrNull { it.address is Inet4Address }
            val ipv6Link = linkProps.linkAddresses.firstOrNull { it.address is Inet6Address }

            val ipv4 = ipv4Link?.address?.hostAddress ?: "-"
            val mask = ipv4Link?.prefixLength?.let { prefixToSubnetMask(it) } ?: "-"
            val ipv6 = ipv6Link?.address?.hostAddress?.substringBefore('%') ?: "-"

            val gateway = linkProps.routes
                .firstOrNull { it.isDefaultRoute && it.gateway is Inet4Address }
                ?.gateway?.hostAddress
                ?: linkProps.routes.firstOrNull { it.gateway is Inet4Address }?.gateway?.hostAddress
                ?: "-"

            val dns = linkProps.dnsServers
                .filterIsInstance<Inet4Address>()
                .mapNotNull { it.hostAddress }
                .take(2)
                .joinToString(", ")
                .ifBlank { "-" }

            return LinkDetails(ipv4, ipv6, gateway, dns, mask)
        }

        // Legacy fallback using DhcpInfo
        @Suppress("DEPRECATION")
        val dhcp = runCatching { wm.dhcpInfo }.getOrNull()
        return if (dhcp != null && dhcp.ipAddress != 0) {
            LinkDetails(
                ipv4 = intToIpv4(dhcp.ipAddress),
                ipv6 = "-",
                gateway = intToIpv4(dhcp.gateway),
                dns = intToIpv4(dhcp.dns1),
                subnetMask = if (dhcp.netmask != 0) intToIpv4(dhcp.netmask) else "255.255.255.0"
            )
        } else {
            LinkDetails("-", "-", "-", "-", "-")
        }
    }

    private fun mapScanResult(sr: ScanResult): WifiAccessPoint? {
        val freq = sr.frequency
        val ch = SignalConverters.wifiFrequencyToChannel(freq) ?: return null
        val bw = when (sr.channelWidth) {
            ScanResult.CHANNEL_WIDTH_20MHZ -> 20
            ScanResult.CHANNEL_WIDTH_40MHZ -> 40
            ScanResult.CHANNEL_WIDTH_80MHZ -> 80
            ScanResult.CHANNEL_WIDTH_160MHZ,
            ScanResult.CHANNEL_WIDTH_80MHZ_PLUS_MHZ -> 160
            else -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && sr.channelWidth == ScanResult.CHANNEL_WIDTH_320MHZ) 320 else 20
        }
        val centerFreq = if (sr.centerFreq0 > 0) sr.centerFreq0 else freq
        val centerCh = SignalConverters.wifiFrequencyToChannel(centerFreq) ?: ch

        val std = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            mapWifiStandardInt(sr.wifiStandard)
        } else {
            inferStandardFromFreq(freq)
        }

        val ssidText = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            sr.wifiSsid?.toString()?.removePrefix("\"")?.removeSuffix("\"") ?: ""
        } else {
            @Suppress("DEPRECATION")
            sr.SSID ?: ""
        }

        return WifiAccessPoint(
            ssid = ssidText,
            bssid = sr.BSSID ?: "-",
            rssi = sr.level,
            frequencyMhz = freq,
            channel = ch,
            centerChannel = centerCh,
            bandwidthMhz = bw,
            wifiStandard = std,
            band = SignalConverters.wifiFrequencyToBand(freq),
            capabilities = sr.capabilities ?: ""
        )
    }

    private fun mapWifiStandardInt(std: Int): Int {
        return when (std) {
            ScanResult.WIFI_STANDARD_11N -> 4
            ScanResult.WIFI_STANDARD_11AC -> 5
            ScanResult.WIFI_STANDARD_11AX -> 6
            else -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                    std == ScanResult.WIFI_STANDARD_11BE
                ) {
                    7
                } else {
                    4
                }
            }
        }
    }

    private fun inferStandardFromFreq(freq: Int?): Int {
        if (freq == null) return 4
        return when {
            freq >= 5925 -> 6
            freq >= 4900 -> 5
            else -> 4
        }
    }

    private fun formatStandardLabel(std: Int): String = when (std) {
        7 -> "802.11BE (Wi-Fi 7)"
        6 -> "802.11AX (Wi-Fi 6)"
        5 -> "802.11AC (Wi-Fi 5)"
        4 -> "802.11N (Wi-Fi 4)"
        else -> "802.11"
    }

    private fun parseSecurityType(caps: String?): String {
        if (caps.isNullOrBlank()) return "PSK / 加密"
        return when {
            caps.contains("SAE", ignoreCase = true) -> "WPA3-SAE"
            caps.contains("WPA2", ignoreCase = true) && caps.contains("EAP", ignoreCase = true) -> "WPA2-EAP"
            caps.contains("WPA2", ignoreCase = true) -> "WPA2-PSK"
            caps.contains("WPA", ignoreCase = true) -> "WPA-PSK"
            caps.contains("WEP", ignoreCase = true) -> "WEP"
            else -> "开放网络"
        }
    }

    private fun prefixToSubnetMask(prefix: Int): String {
        if (prefix !in 0..32) return "-"
        val mask = if (prefix == 0) 0 else (-1 shl (32 - prefix))
        return "${(mask ushr 24) and 0xFF}.${(mask ushr 16) and 0xFF}.${(mask ushr 8) and 0xFF}.${mask and 0xFF}"
    }

    private fun intToIpv4(ip: Int): String {
        return "${ip and 0xFF}.${(ip ushr 8) and 0xFF}.${(ip ushr 16) and 0xFF}.${(ip ushr 24) and 0xFF}"
    }
}
