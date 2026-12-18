package com.signaldetection.app.data.util

import com.signaldetection.app.data.model.BatteryInfo
import com.signaldetection.app.data.model.ConnectedWifiInfo
import com.signaldetection.app.data.model.DeviceTabState
import com.signaldetection.app.data.model.GnssConstellation
import com.signaldetection.app.data.model.HardwareInfo
import com.signaldetection.app.data.model.LocationTabState
import com.signaldetection.app.data.model.NeighborCellInfo
import com.signaldetection.app.data.model.NmeaEntry
import com.signaldetection.app.data.model.SatelliteInfo
import com.signaldetection.app.data.model.ServingCellInfo
import com.signaldetection.app.data.model.SignalSample
import com.signaldetection.app.data.model.SimSlotState
import com.signaldetection.app.data.model.SystemInfo
import com.signaldetection.app.data.model.WifiAccessPoint
import com.signaldetection.app.data.model.WifiBandFilter
import com.signaldetection.app.data.model.WifiRssiSample
import com.signaldetection.app.data.model.WifiTabState
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Generates realistic, smoothly evolving offline demo telemetry for previewing all 4 modules
 * on emulators, WiFi-only tablets, or before granting permissions.
 */
object DemoDataProvider {

    fun buildSimSlots(tick: Int, prevSlots: List<SimSlotState>): List<SimSlotState> {
        val now = System.currentTimeMillis()
        val wave1 = (sin(tick * 0.45) * 3.5).roundToInt()
        val wave2 = (sin(tick * 0.35 + 1.2) * 4.0).roundToInt()

        val slot1Rsrp = (-91 + wave1).coerceIn(-118, -68)
        val slot1Rsrq = (-10 + (wave1 / 2)).coerceIn(-18, -5)
        val slot1Sinr = (11.5f + wave1 * 0.9f).coerceIn(-2f, 24f)

        val slot2Rsrp = (-98 + wave2).coerceIn(-120, -72)
        val slot2Rsrq = (-12 + (wave2 / 2)).coerceIn(-20, -6)
        val slot2Sinr = (6.2f + wave2 * 0.8f).coerceIn(-4f, 20f)

        val prevHist1 = prevSlots.getOrNull(0)?.history.orEmpty()
        val hist1 = if (prevHist1.isEmpty()) {
            seedCellularHistory(now, -92, -10, 11.2f)
        } else {
            (prevHist1 + SignalSample(now, slot1Rsrp, slot1Rsrq, slot1Sinr)).takeLast(32)
        }

        val prevHist2 = prevSlots.getOrNull(1)?.history.orEmpty()
        val hist2 = if (prevHist2.isEmpty()) {
            seedCellularHistory(now, -99, -12, 6.0f)
        } else {
            (prevHist2 + SignalSample(now, slot2Rsrp, slot2Rsrq, slot2Sinr)).takeLast(32)
        }

        return listOf(
            SimSlotState(
                slotIndex = 0,
                subscriptionId = 1,
                hasSim = true,
                carrierName = "中国移动",
                simDisplayName = "卡槽 1",
                mcc = "460",
                mnc = "00",
                countryIso = "CN",
                isRoaming = false,
                isDefaultData = true,
                servingCell = ServingCellInfo(
                    dataNetworkType = "5G NR",
                    cellType = "5G NR SA",
                    band = "N41",
                    arfcn = 504990,
                    pci = 318,
                    tac = 28419,
                    ci = 194827312L,
                    enbId = 11891L,
                    bandwidthKhz = 100_000,
                    rssi = slot1Rsrp + 19,
                    rsrp = slot1Rsrp,
                    rsrq = slot1Rsrq,
                    sinr = slot1Sinr,
                    timingAdvance = 4
                ),
                neighborCells = listOf(
                    NeighborCellInfo("NR", "N41", 504990, 142, null, slot1Rsrp - 5, slot1Rsrq - 1),
                    NeighborCellInfo("NR", "N28", 154570, 89, null, slot1Rsrp - 7, slot1Rsrq - 2),
                    NeighborCellInfo("LTE", "B39", 38400, 215, -78, -96 + wave1 / 2, -11),
                    NeighborCellInfo("LTE", "B40", 38950, 412, -82, -101, -13),
                    NeighborCellInfo("LTE", "B3", 1300, 77, -85, -105, -14),
                    NeighborCellInfo("LTE", "B8", 3685, 304, -89, -108, -15),
                    NeighborCellInfo("NR", "N79", 720000, 501, null, -113, -17)
                ),
                history = hist1
            ),
            SimSlotState(
                slotIndex = 1,
                subscriptionId = 2,
                hasSim = true,
                carrierName = "中国电信",
                simDisplayName = "卡槽 2",
                mcc = "460",
                mnc = "11",
                countryIso = "CN",
                isRoaming = false,
                isDefaultData = false,
                servingCell = ServingCellInfo(
                    dataNetworkType = "LTE",
                    cellType = "LTE",
                    band = "B3",
                    arfcn = 1825,
                    pci = 164,
                    tac = 31024,
                    ci = 68241930L,
                    enbId = 266570L,
                    bandwidthKhz = 20_000,
                    rssi = slot2Rsrp + 20,
                    rsrp = slot2Rsrp,
                    rsrq = slot2Rsrq,
                    sinr = slot2Sinr,
                    timingAdvance = 7
                ),
                neighborCells = listOf(
                    NeighborCellInfo("LTE", "B1", 100, 208, -81, -100, -11),
                    NeighborCellInfo("LTE", "B5", 2452, 41, -79, -97, -10),
                    NeighborCellInfo("LTE", "B3", 1825, 331, -86, -106, -14),
                    NeighborCellInfo("NR", "N78", 633984, 512, null, -109, -15)
                ),
                history = hist2
            )
        )
    }

    fun buildWifi(tick: Int, prev: WifiTabState): WifiTabState {
        val now = System.currentTimeMillis()
        val delta = (sin(tick * 0.5) * 2.5).roundToInt()
        val rssi = (-59 + delta).coerceIn(-85, -38)

        val hist = if (prev.history.isEmpty()) {
            (18 downTo 0).map { i ->
                WifiRssiSample(
                    timestampMs = now - i * 2000L,
                    rssi = (-60 + (sin(i * 0.4) * 3).roundToInt())
                )
            }
        } else {
            (prev.history + WifiRssiSample(now, rssi)).takeLast(32)
        }

        val aps = listOf(
            WifiAccessPoint("GZCYB-5G", "60:a3:e3:0d:7c:ec", rssi, 5180, 36, 42, 80, 6, WifiBandFilter.BAND_5G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("GZCYB-5G", "60:a3:e3:0d:83:eb", rssi - 3, 5180, 36, 42, 80, 6, WifiBandFilter.BAND_5G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("GZCYB-5G", "60:a3:e3:0d:85:20", rssi - 5, 5180, 36, 42, 80, 6, WifiBandFilter.BAND_5G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("cybn", "c4:70:ab:5d:ca:73", -55 + (delta / 2), 5785, 157, 155, 80, 5, WifiBandFilter.BAND_5G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("TP-LINK_1E67", "38:83:45:1e:67:b2", -77, 5745, 149, 155, 80, 5, WifiBandFilter.BAND_5G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("", "c4:70:ab:5d:ca:72", -44 + (delta / 2), 2462, 11, 11, 20, 4, WifiBandFilter.BAND_24G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("GZCYB-CF", "60:a3:e3:0d:7c:e1", -62, 2452, 9, 9, 20, 4, WifiBandFilter.BAND_24G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("iTV-4ZdC", "a4:56:cc:41:2b:09", -78, 2462, 11, 11, 40, 4, WifiBandFilter.BAND_24G, "[WPA2-PSK-CCMP][ESS]"),
            WifiAccessPoint("Studio-Mint", "bc:24:11:9a:4f:02", -67, 2412, 1, 1, 20, 6, WifiBandFilter.BAND_24G, "[WPA3-SAE][ESS]")
        ).sortedByDescending { it.rssi }

        return WifiTabState(
            wifiEnabled = true,
            connected = ConnectedWifiInfo(
                isConnected = true,
                ssid = "GZCYB-5G",
                bssid = "60:a3:e3:0d:7c:ec",
                rssi = rssi,
                linkSpeedMbps = 866 + delta * 12,
                txLinkSpeedMbps = 866,
                rxLinkSpeedMbps = 780,
                frequencyMhz = 5180,
                channel = 36,
                bandwidthMhz = 80,
                wifiStandard = 6,
                wifiStandardName = "802.11AX (Wi-Fi 6)",
                securityType = "WPA2-PSK",
                deviceName = "ANDROID",
                ipv4Address = "192.168.2.39",
                ipv6Address = "fe80::88a0:80ff:fe06:3ebc",
                gatewayIp = "192.168.2.1",
                dnsServers = "192.168.2.1",
                subnetMask = "255.255.255.0"
            ),
            history = hist,
            scanResults = aps,
            lastScanTimeMs = now
        )
    }

    fun buildLocation(tick: Int): LocationTabState {
        val now = System.currentTimeMillis()
        val drift = sin(tick * 0.3) * 0.000012
        val sats = listOf(
            SatelliteInfo(1, GnssConstellation.GPS, 142.1f, 48.5f, 36.2f, 1575.42f, true, true, true),
            SatelliteInfo(7, GnssConstellation.GPS, 301.9f, 75.1f, 41.8f, 1575.42f, true, true, true),
            SatelliteInfo(8, GnssConstellation.GPS, 33.9f, 42.3f, 34.0f, 1575.42f, true, true, true),
            SatelliteInfo(14, GnssConstellation.GPS, 302.9f, 22.4f, 27.5f, 1176.45f, true, true, false),
            SatelliteInfo(22, GnssConstellation.GPS, 281.4f, 16.0f, 23.1f, 1575.42f, true, true, false),
            SatelliteInfo(6, GnssConstellation.BEIDOU, 78.2f, 64.0f, 43.4f, 1561.10f, true, true, true),
            SatelliteInfo(10, GnssConstellation.BEIDOU, 108.5f, 52.8f, 39.1f, 1561.10f, true, true, true),
            SatelliteInfo(24, GnssConstellation.BEIDOU, 352.0f, 44.2f, 38.0f, 1575.42f, true, true, true),
            SatelliteInfo(29, GnssConstellation.BEIDOU, 206.3f, 26.7f, 29.4f, 1176.45f, true, true, true),
            SatelliteInfo(34, GnssConstellation.BEIDOU, 198.1f, 19.5f, 25.0f, 1561.10f, true, false, false),
            SatelliteInfo(16, GnssConstellation.GLONASS, 355.0f, 21.8f, 31.2f, 1602.00f, true, true, true),
            SatelliteInfo(19, GnssConstellation.GLONASS, 185.4f, 14.3f, 24.6f, 1600.88f, true, true, false),
            SatelliteInfo(27, GnssConstellation.GALILEO, 48.6f, 33.9f, 33.5f, 1575.42f, true, true, true),
            SatelliteInfo(13, GnssConstellation.GALILEO, 141.2f, 24.1f, 28.0f, 1176.45f, true, true, false),
            SatelliteInfo(194, GnssConstellation.QZSS, 74.5f, 37.6f, 35.1f, 1575.42f, true, true, true),
            SatelliteInfo(196, GnssConstellation.QZSS, 168.0f, 12.2f, 22.8f, 1575.42f, true, true, false)
        )

        val nmea = listOf(
            NmeaEntry(now - 3000, "\$GNGGA,073512.00,2637.2962,N,10644.9281,E,1,10,0.9,1084.2,M,-28.4,M,,*64"),
            NmeaEntry(now - 2000, "\$GNRMC,073513.00,A,2637.2962,N,10644.9281,E,0.12,346.0,181226,,,A*71"),
            NmeaEntry(now - 1000, "\$GPGSA,A,3,01,07,08,,,,,,,,,,1.4,0.9,1.1*32"),
            NmeaEntry(now, "\$BDGSV,2,1,05,06,64,078,43,10,53,109,39,24,44,352,38,29,27,206,29*6A")
        )

        return LocationTabState(
            coordinateType = "WGS-84",
            longitude = 106.748801 + drift,
            latitude = 26.621604 + drift,
            provider = "GPS + BDS",
            accuracyMeters = 4.2f,
            altitudeMeters = 1084.2,
            bearingDeg = 346f,
            speedMps = 0.2f,
            gnssHardware = "Dual-Band GNSS (L1+L5)",
            fixTimestampMs = now,
            locationServiceEnabled = true,
            satellites = sats,
            nmeaLogs = nmea
        )
    }

    fun buildDeviceFallback(realDevice: DeviceTabState): DeviceTabState {
        // Always show real hardware/battery/system when available; only fill if zeroed
        if (realDevice.hardware.ramTotalGb > 0.1) return realDevice
        return DeviceTabState(
            hardware = HardwareInfo(
                brand = "ANDROID",
                model = "SignalClear Demo",
                hardware = "arm64-v8a",
                socModel = "Octa-Core SoC",
                supportedAbis = "arm64-v8a, armeabi-v7a",
                buildId = "AP4A.250105.002",
                display = "SignalClear Offline 1.0",
                board = "generic",
                product = "signal_demo",
                device = "demo",
                baseband = "21C70SPC321CP0000",
                screenSizeInches = "6.67 inches",
                screenResolution = "1260 × 2720 px",
                screenDensityDpi = "440 dpi",
                maxRefreshRateHz = "120 Hz",
                ramUsedGb = 6.42,
                ramTotalGb = 12.00,
                storageUsedGb = 148.60,
                storageTotalGb = 256.00
            ),
            battery = BatteryInfo(
                status = "放电中",
                technology = "Li-poly",
                health = "良好",
                powerSource = "电池",
                levelPercent = 76f,
                voltageVolts = 3.92f,
                temperatureCelsius = 27.5f,
                capacityMah = "5000 mAh"
            ),
            system = SystemInfo(
                sdkInt = 35,
                release = "15",
                versionName = "VANILLA ICE CREAM",
                securityPatch = "2026-11-05",
                bootloader = "unknown",
                javaVm = "ART 2.1.0",
                osArchitecture = "aarch64",
                osVersion = "6.6.30",
                runtimeVersion = "0.9"
            )
        )
    }

    private fun seedCellularHistory(
        now: Long,
        baseRsrp: Int,
        baseRsrq: Int,
        baseSinr: Float
    ): List<SignalSample> {
        return (18 downTo 0).map { i ->
            val w = (sin(i * 0.45) * 3.0).roundToInt()
            SignalSample(
                timestampMs = now - i * 2000L,
                rsrp = baseRsrp + w,
                rsrq = baseRsrq + w / 2,
                sinr = baseSinr + w * 0.8f
            )
        }
    }
}
