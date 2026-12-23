import { wifiManager } from '@kit.ConnectivityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import {
  ConnectedWifiInfo,
  WifiAccessPoint,
  WifiBandFilter,
  WifiRssiSample,
  WifiTabState
} from '../model/SignalModels';
import { SignalConverters } from '../utils/SignalConverters';

/**
 * Pure offline HarmonyOS Wi-Fi connection and channel spectrum collector using public @kit.ConnectivityKit APIs.
 */
export class WifiCollector {
  private static mapChannelWidthMhz(widthEnum: number): number {
    switch (widthEnum) {
      case 0:
        return 20;
      case 1:
        return 40;
      case 2:
        return 80;
      case 3:
        return 160;
      case 4:
        return 160;
      default:
        return 20;
    }
  }

  private static mapWifiStandardInt(stdEnum: number, freqMhz: number): number {
    switch (stdEnum) {
      case 4:
        return 4; // 802.11n
      case 5:
        return 5; // 802.11ac
      case 6:
        return 6; // 802.11ax
      case 7:
        return 7; // 802.11be / ad
      default:
        if (freqMhz >= 5925) return 6;
        if (freqMhz >= 4900) return 5;
        return 4;
    }
  }

  private static mapStandardName(stdInt: number): string {
    switch (stdInt) {
      case 7:
        return '802.11BE (Wi-Fi 7)';
      case 6:
        return '802.11AX (Wi-Fi 6)';
      case 5:
        return '802.11AC (Wi-Fi 5)';
      case 4:
        return '802.11N (Wi-Fi 4)';
      default:
        return '802.11';
    }
  }

  private static mapSecurityType(secType: number, caps: string): string {
    switch (secType) {
      case 1:
        return '开放网络';
      case 2:
        return 'WEP';
      case 3:
        return 'WPA2-PSK';
      case 4:
        return 'WPA3-SAE';
      case 5:
        return 'EAP';
      case 6:
        return 'EAP-Suite-B';
      case 7:
        return 'OWE';
      case 8:
        return 'WAPI-CERT';
      case 9:
        return 'WAPI-PSK';
      default:
        if (caps.indexOf('SAE') >= 0) return 'WPA3-SAE';
        if (caps.indexOf('WPA2') >= 0) return 'WPA2-PSK';
        if (caps.indexOf('WPA') >= 0) return 'WPA-PSK';
        return 'PSK / 加密';
    }
  }

  private static mapCategoryToStandard(category: number, freqMhz: number): number {
    switch (category) {
      case 2:
        return 6; // WIFI6
      case 3:
        return 6; // WIFI6_PLUS
      case 4:
        return 7; // WIFI7
      case 5:
        return 7; // WIFI7_PLUS
      default:
        if (freqMhz >= 5925) return 6;
        if (freqMhz >= 4900) return 5;
        return 4;
    }
  }

  async collect(previous: WifiTabState, canScanNearby: boolean = false): Promise<WifiTabState> {
    const now: number = Date.now();
    let wifiEnabled: boolean = false;
    try {
      wifiEnabled = wifiManager.isWifiActive();
    } catch (_err) {
      wifiEnabled = false;
    }

    const scanList: WifiAccessPoint[] = this.collectScanResults(wifiEnabled, canScanNearby);
    const connected: ConnectedWifiInfo = await this.collectConnectedInfo(wifiEnabled, scanList);

    let nextHistory: WifiRssiSample[] = previous.history.slice();
    if (connected.isConnected && connected.rssi !== null) {
      nextHistory.push({ timestampMs: now, rssi: connected.rssi });
      if (nextHistory.length > 32) {
        nextHistory = nextHistory.slice(nextHistory.length - 32);
      }
    }

    return {
      wifiEnabled: wifiEnabled,
      connected: connected,
      history: nextHistory,
      scanResults: scanList,
      lastScanTimeMs: scanList.length > 0 ? now : previous.lastScanTimeMs
    };
  }

  private collectScanResults(wifiEnabled: boolean, canScanNearby: boolean): WifiAccessPoint[] {
    if (!wifiEnabled || !canScanNearby) {
      return [];
    }
    try {
      const rawList: Array<wifiManager.WifiScanInfo> = wifiManager.getScanInfoList();
      const mapped: WifiAccessPoint[] = [];
      for (let i = 0; i < rawList.length; i++) {
        const item: wifiManager.WifiScanInfo = rawList[i];
        const freq: number = item.frequency;
        const ch: number | null = SignalConverters.wifiFrequencyToChannel(freq);
        if (ch === null) {
          continue;
        }
        const centerFreq: number = item.centerFrequency0 > 0 ? item.centerFrequency0 : freq;
        const centerCh: number = SignalConverters.wifiFrequencyToChannel(centerFreq) ?? ch;
        const bwMhz: number = WifiCollector.mapChannelWidthMhz(Number(item.channelWidth));
        const band: WifiBandFilter = SignalConverters.wifiFrequencyToBand(freq);
        const stdInt: number = WifiCollector.mapCategoryToStandard(Number(item.supportedWifiCategory), freq);
        mapped.push({
          ssid: item.ssid ?? '',
          bssid: item.bssid && item.bssid.length > 0 ? item.bssid : '-',
          rssi: item.rssi,
          frequencyMhz: freq,
          channel: ch,
          centerChannel: centerCh,
          bandwidthMhz: bwMhz,
          wifiStandard: stdInt,
          band: band,
          securityLabel: WifiCollector.mapSecurityType(Number(item.securityType), item.capabilities ?? '')
        });
      }
      mapped.sort((a: WifiAccessPoint, b: WifiAccessPoint) => b.rssi - a.rssi);
      return mapped;
    } catch (_err) {
      return [];
    }
  }

  private async collectConnectedInfo(wifiEnabled: boolean, aps: WifiAccessPoint[]): Promise<ConnectedWifiInfo> {
    let brand: string = 'HarmonyOS';
    try {
      if (deviceInfo.brand && deviceInfo.brand.length > 0) {
        brand = deviceInfo.brand.toUpperCase();
      }
    } catch (_err) {
      brand = 'HarmonyOS';
    }

    const empty: ConnectedWifiInfo = {
      isConnected: false,
      ssid: wifiEnabled ? '未连接 WiFi' : 'WiFi 已关闭',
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
      deviceName: brand,
      ipv4Address: '-',
      ipv6Address: '-',
      gatewayIp: '-',
      dnsServers: '-',
      subnetMask: '-'
    };

    if (!wifiEnabled) {
      return empty;
    }

    let connectedFlag: boolean = false;
    try {
      connectedFlag = wifiManager.isConnected();
    } catch (_err) {
      connectedFlag = false;
    }
    if (!connectedFlag) {
      return empty;
    }

    try {
      const linked: wifiManager.WifiLinkedInfo = await wifiManager.getLinkedInfo();
      const freq: number | null = linked.frequency > 0 ? linked.frequency : null;
      const ch: number | null = SignalConverters.wifiFrequencyToChannel(freq);
      const bwMhz: number = WifiCollector.mapChannelWidthMhz(Number(linked.channelWidth));
      const stdInt: number = WifiCollector.mapWifiStandardInt(Number(linked.wifiStandard), freq ?? 2412);

      let ipv4: string = SignalConverters.intToIpv4(linked.ipAddress);
      let gateway: string = '-';
      let netmask: string = '-';
      let dns: string = '-';
      let ipv6: string = '-';

      try {
        const ipInfo: wifiManager.IpInfo = wifiManager.getIpInfo();
        if (ipInfo.ipAddress !== 0) {
          ipv4 = SignalConverters.intToIpv4(ipInfo.ipAddress);
        }
        gateway = SignalConverters.intToIpv4(ipInfo.gateway);
        netmask = SignalConverters.intToIpv4(ipInfo.netmask);
        const dnsList: string[] = [];
        const pDns: string = SignalConverters.intToIpv4(ipInfo.primaryDns);
        const sDns: string = SignalConverters.intToIpv4(ipInfo.secondDns);
        if (pDns !== '-') dnsList.push(pDns);
        if (sDns !== '-' && sDns !== pDns) dnsList.push(sDns);
        dns = dnsList.length > 0 ? dnsList.join(', ') : '-';
      } catch (_err) {
        // Keep defaults
      }

      try {
        const ipv6Info: wifiManager.Ipv6Info = wifiManager.getIpv6Info();
        if (ipv6Info.linkIpv6Address && ipv6Info.linkIpv6Address.length > 0) {
          ipv6 = ipv6Info.linkIpv6Address;
        } else if (ipv6Info.globalIpv6Address && ipv6Info.globalIpv6Address.length > 0) {
          ipv6 = ipv6Info.globalIpv6Address;
        }
      } catch (_err) {
        ipv6 = '-';
      }

      let matchedSecurity: string = 'WPA2 / WPA3';
      for (let i = 0; i < aps.length; i++) {
        if (linked.bssid && aps[i].bssid.toLowerCase() === linked.bssid.toLowerCase()) {
          matchedSecurity = aps[i].securityLabel;
          break;
        }
      }

      return {
        isConnected: true,
        ssid: linked.ssid && linked.ssid.length > 0 ? linked.ssid : '已连接 WiFi',
        bssid: linked.bssid && linked.bssid.length > 0 ? linked.bssid : '-',
        rssi: linked.rssi,
        linkSpeedMbps: linked.linkSpeed > 0 ? linked.linkSpeed : null,
        txLinkSpeedMbps: linked.linkSpeed > 0 ? linked.linkSpeed : null,
        rxLinkSpeedMbps: linked.rxLinkSpeed > 0 ? linked.rxLinkSpeed : null,
        frequencyMhz: freq,
        channel: ch,
        bandwidthMhz: bwMhz,
        wifiStandard: stdInt,
        wifiStandardName: WifiCollector.mapStandardName(stdInt),
        securityType: matchedSecurity,
        deviceName: brand,
        ipv4Address: ipv4,
        ipv6Address: ipv6,
        gatewayIp: gateway,
        dnsServers: dns,
        subnetMask: netmask
      };
    } catch (_err) {
      return empty;
    }
  }
}
