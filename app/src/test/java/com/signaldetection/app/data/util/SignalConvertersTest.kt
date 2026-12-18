package com.signaldetection.app.data.util

import com.signaldetection.app.data.model.AppSettings
import com.signaldetection.app.data.model.SignalQuality
import com.signaldetection.app.data.model.SignalUiState
import com.signaldetection.app.data.model.WifiAccessPoint
import com.signaldetection.app.data.model.WifiBandFilter
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SignalConvertersTest {

    @Test
    fun lteAndNrArfcnBandMappingWorksOffline() {
        assertEquals("B1", SignalConverters.lteEarfcnToBand(100))
        assertEquals("B3", SignalConverters.lteEarfcnToBand(1825))
        assertEquals("B39", SignalConverters.lteEarfcnToBand(38400))
        assertEquals("B41", SignalConverters.lteEarfcnToBand(40936))
        assertEquals("-", SignalConverters.lteEarfcnToBand(null))

        assertEquals("N28", SignalConverters.nrArfcnToBand(154570))
        assertEquals("N41", SignalConverters.nrArfcnToBand(504990))
        assertEquals("N78", SignalConverters.nrArfcnToBand(633984))
        assertEquals("N79", SignalConverters.nrArfcnToBand(720000))
    }

    @Test
    fun wifiFrequencyToChannelCovers24G5GAnd6G() {
        assertEquals(1, SignalConverters.wifiFrequencyToChannel(2412))
        assertEquals(11, SignalConverters.wifiFrequencyToChannel(2462))
        assertEquals(14, SignalConverters.wifiFrequencyToChannel(2484))
        assertEquals(36, SignalConverters.wifiFrequencyToChannel(5180))
        assertEquals(157, SignalConverters.wifiFrequencyToChannel(5785))
        assertEquals(1, SignalConverters.wifiFrequencyToChannel(5955))
        assertEquals(WifiBandFilter.BAND_24G, SignalConverters.wifiFrequencyToBand(2462))
        assertEquals(WifiBandFilter.BAND_5G, SignalConverters.wifiFrequencyToBand(5180))
        assertEquals(WifiBandFilter.BAND_6G, SignalConverters.wifiFrequencyToBand(5955))
    }

    @Test
    fun signalQualityGradesMatchRfThresholds() {
        assertEquals(SignalQuality.EXCELLENT, SignalConverters.gradeRsrp(-80))
        assertEquals(SignalQuality.GOOD, SignalConverters.gradeRsrp(-95))
        assertEquals(SignalQuality.FAIR, SignalConverters.gradeRsrp(-108))
        assertEquals(SignalQuality.POOR, SignalConverters.gradeRsrp(-120))

        assertEquals(SignalQuality.EXCELLENT, SignalConverters.gradeWifiRssi(-48))
        assertEquals(SignalQuality.GOOD, SignalConverters.gradeWifiRssi(-61))
        assertEquals(SignalQuality.FAIR, SignalConverters.gradeWifiRssi(-75))
        assertEquals(SignalQuality.POOR, SignalConverters.gradeWifiRssi(-88))
    }

    @Test
    fun wifi24GRecommenderAvoidsCongestedChannel11() {
        val aps = listOf(
            WifiAccessPoint("Strong11A", "aa:bb:cc:dd:ee:01", -42, 2462, 11, 11, 20, 4, WifiBandFilter.BAND_24G),
            WifiAccessPoint("Strong11B", "aa:bb:cc:dd:ee:02", -46, 2462, 11, 11, 20, 4, WifiBandFilter.BAND_24G),
            WifiAccessPoint("Mid9", "aa:bb:cc:dd:ee:03", -58, 2452, 9, 9, 20, 4, WifiBandFilter.BAND_24G)
        )
        val recommended = SignalConverters.recommendBest24GChannels(aps)
        assertTrue(recommended.contains(1))
        assertFalse(recommended.contains(11))
    }

    @Test
    fun privacyMaskHidesIpMacAndCoordinates() {
        assertEquals("192.168.*.*", SignalConverters.maskIfPrivate("192.168.2.39", true))
        assertEquals("60:a3:**:**:ec", SignalConverters.maskIfPrivate("60:a3:e3:0d:7c:ec", true))
        assertEquals("106.******", SignalConverters.maskCoordinate(106.748801, true))
        assertEquals("106.748801", SignalConverters.maskCoordinate(106.748801, false))
    }

    @Test
    fun offlineReportIncludesAllFourModulesAndRespectsPrivacyMask() {
        val demoState = SignalUiState(
            simSlots = DemoDataProvider.buildSimSlots(1, emptyList()),
            wifi = DemoDataProvider.buildWifi(1, com.signaldetection.app.data.model.WifiTabState()),
            location = DemoDataProvider.buildLocation(1),
            settings = AppSettings(privacyMaskEnabled = true, demoMode = true)
        )
        val report = OfflineExporter.buildFullTextReport(demoState)
        assertTrue(report.contains("【一、蜂窝移动网络信号】"))
        assertTrue(report.contains("【二、WiFi 无线信号】"))
        assertTrue(report.contains("【三、位置与 GNSS 卫星】"))
        assertTrue(report.contains("【四、设备与系统信息】"))
        assertTrue(report.contains("192.168.*.*"))
        assertFalse(report.contains("192.168.2.39"))
        assertFalse(report.contains("106.748801"))
    }
}
