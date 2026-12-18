import {
  DeviceTabState,
  GnssConstellation,
  LocationTabState,
  NeighborCellInfo,
  NmeaEntry,
  SatelliteInfo,
  SignalSample,
  SimSlotState,
  WifiAccessPoint,
  WifiBandFilter,
  WifiRssiSample,
  WifiTabState
} from '../model/SignalModels';

/**
 * Generates realistic offline demo telemetry across all 4 modules for previewing charts and tables
 * in DevEco Previewer, emulators, or devices without SIM cards.
 */
export class DemoDataProvider {
  private static seedCellularHistory(now: number, baseRsrp: number, baseRsrq: number, baseSinr: number): SignalSample[] {
    const list: SignalSample[] = [];
    for (let i = 18; i >= 0; i--) {
      const wave: number = Math.round(Math.sin(i * 0.45) * 3.0);
      list.push({
        timestampMs: now - i * 2000,
        rsrp: baseRsrp + wave,
        rsrq: baseRsrq + Math.trunc(wave / 2),
        sinr: Number((baseSinr + wave * 0.8).toFixed(1))
      });
    }
    return list;
  }

  static buildSimSlots(tick: number, prevSlots: SimSlotState[]): SimSlotState[] {
    const now: number = Date.now();
    const wave1: number = Math.round(Math.sin(tick * 0.45) * 3.5);
    const wave2: number = Math.round(Math.sin(tick * 0.35 + 1.2) * 4.0);

    const slot1Rsrp: number = Math.max(-118, Math.min(-68, -91 + wave1));
    const slot1Rsrq: number = Math.max(-18, Math.min(-5, -10 + Math.trunc(wave1 / 2)));
    const slot1Sinr: number = Number(Math.max(-2, Math.min(24, 11.5 + wave1 * 0.9)).toFixed(1));

    const slot2Rsrp: number = Math.max(-120, Math.min(-72, -98 + wave2));
    const slot2Rsrq: number = Math.max(-20, Math.min(-6, -12 + Math.trunc(wave2 / 2)));
    const slot2Sinr: number = Number(Math.max(-4, Math.min(20, 6.2 + wave2 * 0.8)).toFixed(1));

    const prev1: SignalSample[] = prevSlots.length > 0 ? prevSlots[0].history : [];
    let hist1: SignalSample[] = [];
    if (prev1.length === 0) {
      hist1 = DemoDataProvider.seedCellularHistory(now, -92, -10, 11.2);
    } else {
      hist1 = prev1.slice();
      const s1: SignalSample = { timestampMs: now, rsrp: slot1Rsrp, rsrq: slot1Rsrq, sinr: slot1Sinr };
      hist1.push(s1);
      if (hist1.length > 32) {
        hist1 = hist1.slice(hist1.length - 32);
      }
    }

    const prev2: SignalSample[] = prevSlots.length > 1 ? prevSlots[1].history : [];
    let hist2: SignalSample[] = [];
    if (prev2.length === 0) {
      hist2 = DemoDataProvider.seedCellularHistory(now, -99, -12, 6.0);
    } else {
      hist2 = prev2.slice();
      const s2: SignalSample = { timestampMs: now, rsrp: slot2Rsrp, rsrq: slot2Rsrq, sinr: slot2Sinr };
      hist2.push(s2);
      if (hist2.length > 32) {
        hist2 = hist2.slice(hist2.length - 32);
      }
    }

    const neighbors1: NeighborCellInfo[] = [
      { cellType: 'NR', band: 'N41', arfcn: 504990, pci: 142, rssi: null, rsrp: slot1Rsrp - 5, rsrq: slot1Rsrq - 1 },
      { cellType: 'NR', band: 'N28', arfcn: 154570, pci: 89, rssi: null, rsrp: slot1Rsrp - 7, rsrq: slot1Rsrq - 2 },
      { cellType: 'LTE', band: 'B39', arfcn: 38400, pci: 215, rssi: -78, rsrp: -96 + Math.trunc(wave1 / 2), rsrq: -11 },
      { cellType: 'LTE', band: 'B40', arfcn: 38950, pci: 412, rssi: -82, rsrp: -101, rsrq: -13 },
      { cellType: 'LTE', band: 'B3', arfcn: 1300, pci: 77, rssi: -85, rsrp: -105, rsrq: -14 },
      { cellType: 'LTE', band: 'B8', arfcn: 3685, pci: 304, rssi: -89, rsrp: -108, rsrq: -15 },
      { cellType: 'NR', band: 'N79', arfcn: 720000, pci: 501, rssi: null, rsrp: -113, rsrq: -17 }
    ];

    const neighbors2: NeighborCellInfo[] = [
      { cellType: 'LTE', band: 'B5', arfcn: 2452, pci: 41, rssi: -79, rsrp: -97, rsrq: -10 },
      { cellType: 'LTE', band: 'B1', arfcn: 100, pci: 208, rssi: -81, rsrp: -100, rsrq: -11 },
      { cellType: 'LTE', band: 'B3', arfcn: 1825, pci: 331, rssi: -86, rsrp: -106, rsrq: -14 },
      { cellType: 'NR', band: 'N78', arfcn: 633984, pci: 512, rssi: null, rsrp: -109, rsrq: -15 }
    ];

    const slot1: SimSlotState = {
      slotIndex: 0,
      hasSim: true,
      carrierName: '中国移动',
      mcc: '460',
      mnc: '00',
      countryIso: 'CN',
      isRoaming: false,
      isDefaultData: true,
      regStateLabel: '正常服务',
      servingCell: {
        dataNetworkType: '5G NR',
        cellType: '5G NR SA',
        band: 'N41',
        arfcn: 504990,
        pci: 318,
        tac: 28419,
        ci: '194827312',
        enbId: '11891',
        bandwidthMhz: '100 MHz',
        rsrp: slot1Rsrp,
        rsrq: slot1Rsrq,
        sinr: slot1Sinr,
        signalLevel: 4,
        nsaStatus: 'SA 独立组网',
        isCaActive: true,
        apiRestrictedHint: false
      },
      neighborCells: neighbors1,
      history: hist1
    };

    const slot2: SimSlotState = {
      slotIndex: 1,
      hasSim: true,
      carrierName: '中国电信',
      mcc: '460',
      mnc: '11',
      countryIso: 'CN',
      isRoaming: false,
      isDefaultData: false,
      regStateLabel: '正常服务',
      servingCell: {
        dataNetworkType: 'LTE',
        cellType: 'LTE',
        band: 'B3',
        arfcn: 1825,
        pci: 164,
        tac: 31024,
        ci: '68241930',
        enbId: '266570',
        bandwidthMhz: '20 MHz',
        rsrp: slot2Rsrp,
        rsrq: slot2Rsrq,
        sinr: slot2Sinr,
        signalLevel: 3,
        nsaStatus: '未连接',
        isCaActive: false,
        apiRestrictedHint: false
      },
      neighborCells: neighbors2,
      history: hist2
    };

    return [slot1, slot2];
  }

  static buildWifi(tick: number, prev: WifiTabState): WifiTabState {
    const now: number = Date.now();
    const delta: number = Math.round(Math.sin(tick * 0.5) * 2.5);
    const rssi: number = Math.max(-85, Math.min(-38, -59 + delta));

    let hist: WifiRssiSample[] = [];
    if (prev.history.length === 0) {
      for (let i = 18; i >= 0; i--) {
        hist.push({
          timestampMs: now - i * 2000,
          rssi: -60 + Math.round(Math.sin(i * 0.4) * 3)
        });
      }
    } else {
      hist = prev.history.slice();
      const sample: WifiRssiSample = { timestampMs: now, rssi: rssi };
      hist.push(sample);
      if (hist.length > 32) {
        hist = hist.slice(hist.length - 32);
      }
    }

    const aps: WifiAccessPoint[] = [
      { ssid: '', bssid: 'c4:70:ab:5d:ca:72', rssi: -44 + Math.trunc(delta / 2), frequencyMhz: 2462, channel: 11, centerChannel: 11, bandwidthMhz: 20, wifiStandard: 4, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2-PSK' },
      { ssid: 'cybn', bssid: 'c4:70:ab:5d:ca:73', rssi: -55 + Math.trunc(delta / 2), frequencyMhz: 5785, channel: 157, centerChannel: 155, bandwidthMhz: 80, wifiStandard: 5, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA2-PSK' },
      { ssid: 'GZCYB-5G', bssid: '60:a3:e3:0d:7c:ec', rssi: rssi, frequencyMhz: 5180, channel: 36, centerChannel: 42, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA2-PSK' },
      { ssid: 'GZCYB-5G', bssid: '60:a3:e3:0d:83:eb', rssi: rssi - 3, frequencyMhz: 5180, channel: 36, centerChannel: 42, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA2-PSK' },
      { ssid: 'GZCYB-5G', bssid: '60:a3:e3:0d:85:20', rssi: rssi - 5, frequencyMhz: 5180, channel: 36, centerChannel: 42, bandwidthMhz: 80, wifiStandard: 6, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA2-PSK' },
      { ssid: 'GZCYB-CF', bssid: '60:a3:e3:0d:7c:e1', rssi: -62, frequencyMhz: 2452, channel: 9, centerChannel: 9, bandwidthMhz: 20, wifiStandard: 4, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2-PSK' },
      { ssid: 'Studio-Mint', bssid: 'bc:24:11:9a:4f:02', rssi: -67, frequencyMhz: 2412, channel: 1, centerChannel: 1, bandwidthMhz: 20, wifiStandard: 6, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA3-SAE' },
      { ssid: 'TP-LINK_1E67', bssid: '38:83:45:1e:67:b2', rssi: -77, frequencyMhz: 5745, channel: 149, centerChannel: 155, bandwidthMhz: 80, wifiStandard: 5, band: WifiBandFilter.BAND_5G, securityLabel: 'WPA2-PSK' },
      { ssid: 'iTV-4ZdC', bssid: 'a4:56:cc:41:2b:09', rssi: -78, frequencyMhz: 2462, channel: 11, centerChannel: 11, bandwidthMhz: 40, wifiStandard: 4, band: WifiBandFilter.BAND_24G, securityLabel: 'WPA2-PSK' }
    ];
    aps.sort((a: WifiAccessPoint, b: WifiAccessPoint) => b.rssi - a.rssi);

    return {
      wifiEnabled: true,
      connected: {
        isConnected: true,
        ssid: 'GZCYB-5G',
        bssid: '60:a3:e3:0d:7c:ec',
        rssi: rssi,
        linkSpeedMbps: 866 + delta * 12,
        txLinkSpeedMbps: 866,
        rxLinkSpeedMbps: 780,
        frequencyMhz: 5180,
        channel: 36,
        bandwidthMhz: 80,
        wifiStandard: 6,
        wifiStandardName: '802.11AX (Wi-Fi 6)',
        securityType: 'WPA2-PSK',
        deviceName: 'HUAWEI',
        ipv4Address: '192.168.2.39',
        ipv6Address: 'fe80::88a0:80ff:fe06:3ebc',
        gatewayIp: '192.168.2.1',
        dnsServers: '192.168.2.1',
        subnetMask: '255.255.255.0'
      },
      history: hist,
      scanResults: aps,
      lastScanTimeMs: now
    };
  }

  static buildLocation(tick: number): LocationTabState {
    const now: number = Date.now();
    const drift: number = Math.sin(tick * 0.3) * 0.000012;
    const sats: SatelliteInfo[] = [
      { svid: 1, constellation: GnssConstellation.GPS, azimuthDeg: 142.1, elevationDeg: 48.5, cn0DbHz: 36.2, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 7, constellation: GnssConstellation.GPS, azimuthDeg: 301.9, elevationDeg: 75.1, cn0DbHz: 41.8, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 8, constellation: GnssConstellation.GPS, azimuthDeg: 33.9, elevationDeg: 42.3, cn0DbHz: 34.0, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 14, constellation: GnssConstellation.GPS, azimuthDeg: 302.9, elevationDeg: 22.4, cn0DbHz: 27.5, carrierFrequencyMhz: 1176.45, hasAlmanac: true, hasEphemeris: true, usedInFix: false },
      { svid: 6, constellation: GnssConstellation.BEIDOU, azimuthDeg: 78.2, elevationDeg: 64.0, cn0DbHz: 43.4, carrierFrequencyMhz: 1561.10, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 10, constellation: GnssConstellation.BEIDOU, azimuthDeg: 108.5, elevationDeg: 52.8, cn0DbHz: 39.1, carrierFrequencyMhz: 1561.10, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 24, constellation: GnssConstellation.BEIDOU, azimuthDeg: 352.0, elevationDeg: 44.2, cn0DbHz: 38.0, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 29, constellation: GnssConstellation.BEIDOU, azimuthDeg: 206.3, elevationDeg: 26.7, cn0DbHz: 29.4, carrierFrequencyMhz: 1176.45, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 34, constellation: GnssConstellation.BEIDOU, azimuthDeg: 198.1, elevationDeg: 19.5, cn0DbHz: 25.0, carrierFrequencyMhz: 1561.10, hasAlmanac: true, hasEphemeris: false, usedInFix: false },
      { svid: 16, constellation: GnssConstellation.GLONASS, azimuthDeg: 355.0, elevationDeg: 21.8, cn0DbHz: 31.2, carrierFrequencyMhz: 1602.00, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 19, constellation: GnssConstellation.GLONASS, azimuthDeg: 185.4, elevationDeg: 14.3, cn0DbHz: 24.6, carrierFrequencyMhz: 1600.88, hasAlmanac: true, hasEphemeris: true, usedInFix: false },
      { svid: 27, constellation: GnssConstellation.GALILEO, azimuthDeg: 48.6, elevationDeg: 33.9, cn0DbHz: 33.5, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true },
      { svid: 13, constellation: GnssConstellation.GALILEO, azimuthDeg: 141.2, elevationDeg: 24.1, cn0DbHz: 28.0, carrierFrequencyMhz: 1176.45, hasAlmanac: true, hasEphemeris: true, usedInFix: false },
      { svid: 194, constellation: GnssConstellation.QZSS, azimuthDeg: 74.5, elevationDeg: 37.6, cn0DbHz: 35.1, carrierFrequencyMhz: 1575.42, hasAlmanac: true, hasEphemeris: true, usedInFix: true }
    ];

    const nmea: NmeaEntry[] = [
      { timestampMs: now - 3000, sentence: '$GNGGA,073512.00,2637.2962,N,10644.9281,E,1,10,0.9,1084.2,M,-28.4,M,,*64' },
      { timestampMs: now - 2000, sentence: '$GNRMC,073513.00,A,2637.2962,N,10644.9281,E,0.12,346.0,181226,,,A*71' },
      { timestampMs: now - 1000, sentence: '$GPGSA,A,3,01,07,08,,,,,,,,,,1.4,0.9,1.1*32' },
      { timestampMs: now, sentence: '$BDGSV,2,1,05,06,64,078,43,10,53,109,39,24,44,352,38,29,27,206,29*6A' }
    ];

    return {
      coordinateType: 'WGS-84',
      longitude: 106.748801 + drift,
      latitude: 26.621604 + drift,
      provider: 'GPS + BDS',
      accuracyMeters: 4.2,
      altitudeMeters: 1084.2,
      bearingDeg: 346,
      speedMps: 0.2,
      gnssHardware: 'Dual-Band GNSS (L1+L5)',
      fixTimestampMs: now,
      locationServiceEnabled: true,
      satellites: sats,
      nmeaLogs: nmea
    };
  }

  static buildDeviceFallback(realDevice: DeviceTabState): DeviceTabState {
    if (realDevice.hardware.storageTotalGb > 0.1 && realDevice.hardware.brand !== '-') {
      return realDevice;
    }
    return {
      hardware: {
        brand: 'HUAWEI',
        manufacture: 'HUAWEI',
        marketName: 'HUAWEI Mate 60 Pro',
        model: 'ALN-AL00',
        hardwareModel: 'kirin9000s',
        abiList: 'arm64-v8a',
        displayVersion: 'ALN-AL00 6.0.0.120',
        productSeries: 'ALN',
        softwareModel: 'ALN-AL00',
        deviceType: 'phone',
        screenSizeInches: '6.82 inches',
        screenResolution: '1260 × 2720 px',
        screenDensityDpi: '440 dpi',
        maxRefreshRateHz: '120 Hz',
        storageUsedGb: 186.4,
        storageTotalGb: 512.0
      },
      battery: {
        status: '放电中',
        technology: 'Li-poly',
        health: '良好',
        powerSource: '电池',
        levelPercent: 72,
        voltageVolts: 3.92,
        temperatureCelsius: 26.5,
        nowCurrentMa: '-310 mA'
      },
      system: {
        distributionOSName: 'HarmonyOS',
        distributionOSVersion: '6.0.0',
        osFullName: 'OpenHarmony-6.0.0.48',
        sdkApiVersion: 26,
        firstApiVersion: 12,
        osReleaseType: 'Release',
        securityPatchTag: '2026-11-01',
        bootloaderVersion: 'bootloader',
        versionId: 'HarmonyOS/6.0.0',
        buildType: 'default'
      }
    };
  }
}
