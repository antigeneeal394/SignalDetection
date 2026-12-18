package com.signaldetection.app.data.util

import com.signaldetection.app.data.model.SignalQuality
import com.signaldetection.app.data.model.WifiAccessPoint
import com.signaldetection.app.data.model.WifiBandFilter
import kotlin.math.abs

/**
 * Pure offline radio-frequency and signal-quality utilities.
 */
object SignalConverters {

    /**
     * Maps LTE EARFCN (Downlink) to standard 3GPP Band name (e.g., "B1", "B3", "B41").
     */
    fun lteEarfcnToBand(earfcn: Int?): String {
        if (earfcn == null || earfcn < 0 || earfcn == Int.MAX_VALUE) return "-"
        return when (earfcn) {
            in 0..599 -> "B1"
            in 600..1199 -> "B2"
            in 1200..1949 -> "B3"
            in 1950..2399 -> "B4"
            in 2400..2649 -> "B5"
            in 2750..3449 -> "B7"
            in 3450..3799 -> "B8"
            in 3800..4149 -> "B9"
            in 5010..5179 -> "B12"
            in 5180..5279 -> "B13"
            in 5730..5849 -> "B17"
            in 5850..5999 -> "B18"
            in 6000..6149 -> "B19"
            in 6150..6449 -> "B20"
            in 8690..9039 -> "B26"
            in 9210..9659 -> "B28"
            in 36000..36199 -> "B33"
            in 36200..36349 -> "B34"
            in 37750..38249 -> "B38"
            in 38250..38649 -> "B39"
            in 38650..39649 -> "B40"
            in 39650..41589 -> "B41"
            in 41590..43589 -> "B42"
            in 43590..45589 -> "B43"
            in 46790..54539 -> "B46"
            in 65536..66435 -> "B65"
            in 66436..67335 -> "B66"
            in 68586..68935 -> "B71"
            else -> "LTE"
        }
    }

    /**
     * Maps 5G NR-ARFCN (Downlink) to common 3GPP NR Band name (e.g., "N1", "N28", "N41", "N78", "N79").
     */
    fun nrArfcnToBand(nrarfcn: Int?): String {
        if (nrarfcn == null || nrarfcn < 0 || nrarfcn == Int.MAX_VALUE) return "-"
        return when (nrarfcn) {
            in 422000..434000 -> "N1"
            in 361000..376000 -> "N3"
            in 173800..178800 -> "N5"
            in 185000..192000 -> "N8"
            in 151600..160600 -> "N28"
            in 499200..537999 -> "N41"
            in 620000..653333 -> "N78"
            in 693334..733333 -> "N79"
            in 620000..680000 -> "N77"
            in 123400..130400 -> "N71"
            in 460000..480000 -> "N40"
            in 514000..524000 -> "N38"
            else -> "NR"
        }
    }

    /**
     * Converts WiFi frequency in MHz to IEEE 802.11 channel number (2.4G / 5G / 6G).
     */
    fun wifiFrequencyToChannel(freqMhz: Int?): Int? {
        if (freqMhz == null || freqMhz <= 0) return null
        return when {
            freqMhz == 2484 -> 14
            freqMhz in 2412..2472 -> (freqMhz - 2407) / 5
            freqMhz in 5170..5895 -> (freqMhz - 5000) / 5
            freqMhz == 5935 -> 2
            freqMhz in 5955..7115 -> (freqMhz - 5950) / 5
            else -> null
        }
    }

    fun wifiFrequencyToBand(freqMhz: Int): WifiBandFilter {
        return when {
            freqMhz in 2400..2500 -> WifiBandFilter.BAND_24G
            freqMhz in 4900..5900 -> WifiBandFilter.BAND_5G
            freqMhz in 5925..7125 -> WifiBandFilter.BAND_6G
            else -> WifiBandFilter.ALL
        }
    }

    /**
     * Evaluates cellular RSRP quality according to standard 3GPP RF thresholds.
     */
    fun gradeRsrp(rsrp: Int?): SignalQuality {
        if (rsrp == null || rsrp == Int.MAX_VALUE || rsrp < -160 || rsrp > -30) {
            return SignalQuality.UNKNOWN
        }
        return when {
            rsrp >= -85 -> SignalQuality.EXCELLENT
            rsrp >= -100 -> SignalQuality.GOOD
            rsrp >= -112 -> SignalQuality.FAIR
            else -> SignalQuality.POOR
        }
    }

    fun gradeRsrq(rsrq: Int?): SignalQuality {
        if (rsrq == null || rsrq == Int.MAX_VALUE || rsrq < -40 || rsrq > 0) {
            return SignalQuality.UNKNOWN
        }
        return when {
            rsrq >= -8 -> SignalQuality.EXCELLENT
            rsrq >= -12 -> SignalQuality.GOOD
            rsrq >= -16 -> SignalQuality.FAIR
            else -> SignalQuality.POOR
        }
    }

    fun gradeSinr(sinr: Float?): SignalQuality {
        if (sinr == null || sinr.isNaN() || sinr < -30f || sinr > 50f) {
            return SignalQuality.UNKNOWN
        }
        return when {
            sinr >= 15f -> SignalQuality.EXCELLENT
            sinr >= 8f -> SignalQuality.GOOD
            sinr >= 0f -> SignalQuality.FAIR
            else -> SignalQuality.POOR
        }
    }

    /**
     * Evaluates WiFi RSSI signal quality.
     */
    fun gradeWifiRssi(rssi: Int?): SignalQuality {
        if (rssi == null || rssi <= -127 || rssi > 0) return SignalQuality.UNKNOWN
        return when {
            rssi >= -55 -> SignalQuality.EXCELLENT
            rssi >= -68 -> SignalQuality.GOOD
            rssi >= -80 -> SignalQuality.FAIR
            else -> SignalQuality.POOR
        }
    }

    /**
     * Converts cellular RSRP into 0..4 visual signal bars.
     */
    fun rsrpToBars(rsrp: Int?): Int {
        if (rsrp == null) return 0
        return when {
            rsrp >= -85 -> 4
            rsrp >= -98 -> 3
            rsrp >= -110 -> 2
            rsrp >= -122 -> 1
            else -> 0
        }
    }

    /**
     * Offline 2.4GHz WiFi channel congestion recommender (evaluates non-overlapping 1, 6, 11).
     */
    fun recommendBest24GChannels(aps: List<WifiAccessPoint>): List<Int> {
        val band24 = aps.filter { it.band == WifiBandFilter.BAND_24G }
        val candidates = listOf(1, 6, 11)
        if (band24.isEmpty()) return candidates

        val scores = candidates.associateWith { ch ->
            band24.sumOf { ap ->
                val dist = abs(ap.channel - ch)
                val overlapWeight = when {
                    dist == 0 -> 4.0
                    dist <= 2 -> 2.5
                    dist <= 4 -> 1.0
                    else -> 0.0
                }
                val strengthWeight = ((ap.rssi + 100).coerceIn(5, 65)) / 20.0
                overlapWeight * strengthWeight
            }
        }
        val minScore = scores.values.minOrNull() ?: 0.0
        return scores.entries
            .sortedBy { it.value }
            .filter { it.value <= minScore + 2.5 }
            .map { it.key }
            .take(2)
    }

    /**
     * Converts bearing angle in degrees to concise Chinese compass direction.
     */
    fun bearingToCompass(bearingDeg: Float?): String {
        if (bearingDeg == null) return "-"
        val normalized = ((bearingDeg % 360f) + 360f) % 360f
        val labels = listOf("北", "东北", "东", "东南", "南", "西南", "西", "西北")
        val index = (((normalized + 22.5f) / 45f).toInt()) % 8
        return "${normalized.toInt()}° ${labels[index]}"
    }

    /**
     * Masks sensitive values when privacy mode is enabled so users can share clean screenshots.
     */
    fun maskIfPrivate(value: String, privacyEnabled: Boolean, keepPrefix: Int = 2): String {
        if (!privacyEnabled || value == "-" || value.isBlank()) return value
        if (value.contains(":") && value.length >= 12) {
            // MAC / IPv6 style
            val prefix = value.take(5)
            val suffix = value.takeLast(2)
            return "$prefix:**:**:$suffix"
        }
        if (value.count { it == '.' } == 3) {
            // IPv4 style
            val parts = value.split(".")
            if (parts.size == 4) return "${parts[0]}.${parts[1]}.*.*"
        }
        if (value.length <= keepPrefix + 2) return "****"
        return value.take(keepPrefix) + "****" + value.takeLast(1)
    }

    fun maskCoordinate(coord: Double?, privacyEnabled: Boolean): String {
        if (coord == null) return "-"
        val formatted = String.format(java.util.Locale.US, "%.6f", coord)
        if (!privacyEnabled) return formatted
        val dotIdx = formatted.indexOf('.')
        return if (dotIdx > 0) "${formatted.substring(0, dotIdx)}.******" else "***.******"
    }

    fun mapAndroidVersionName(sdkInt: Int): String {
        return when (sdkInt) {
            26 -> "OREO"
            27 -> "OREO MR1"
            28 -> "PIE"
            29 -> "ANDROID 10"
            30 -> "RED VELVET CAKE"
            31 -> "SNOW CONE"
            32 -> "SNOW CONE V2"
            33 -> "TIRAMISU"
            34 -> "UPSIDE DOWN CAKE"
            35 -> "VANILLA ICE CREAM"
            36 -> "BAKLAVA"
            else -> "API $sdkInt"
        }
    }

    fun formatBandwidthMhz(bandwidthKhz: Int?): String {
        if (bandwidthKhz == null || bandwidthKhz <= 0 || bandwidthKhz == Int.MAX_VALUE) return "-"
        val mhz = bandwidthKhz / 1000.0
        return if (mhz == mhz.toInt().toDouble()) {
            "${mhz.toInt()} MHz"
        } else {
            String.format(java.util.Locale.US, "%.1f MHz", mhz)
        }
    }

    fun carrierBrandKey(carrierName: String, mnc: String): String {
        val lower = carrierName.lowercase()
        return when {
            lower.contains("移动") || lower.contains("cmcc") || lower.contains("china mobile") ||
                mnc in setOf("00", "02", "04", "07", "08") -> "CMCC"
            lower.contains("联通") || lower.contains("unicom") ||
                mnc in setOf("01", "06", "09") -> "CUCC"
            lower.contains("电信") || lower.contains("telecom") ||
                mnc in setOf("03", "05", "11") -> "CTCC"
            lower.contains("广电") || lower.contains("broadnet") || mnc == "15" -> "CBN"
            else -> "OTHER"
        }
    }
}
