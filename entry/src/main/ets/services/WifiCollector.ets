import { wifiManager } from '@kit.ConnectivityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import {
  ConnectedWifiInfo,
  createEmptyWifiState,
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

  private static mapWifiStandardEnum(stdEnum: number): number {
    switch (stdEnum) {
      case 4:
        return 4; // 802.11n (Wi-Fi 4)
      case 5:
        return 5; // 802.11ac (Wi-Fi 5)
      case 6:
        return 6; // 802.11ax (Wi-Fi 6)
      default:
        return 0; // 11a/b/g/ad or unknown (do NOT map 7=11ad to Wi-Fi 7!)
    }
  }

  private static mapWifiStandardEnumName(stdEnum: number): string {
    switch (stdEnum) {
      case 1:
        return '802.11A';
      case 2:
        return '802.11B';
      case 3:
        return '802.11G';
      case 4:
        return '802.11N (Wi-Fi 4)';
      case 5:
        return '802.11AC (Wi-Fi 5)';
      case 6:
        return '802.11AX (Wi-Fi 6)';
      case 7:
        return '802.11AD (WiGig)';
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

    let nextHistory: WifiRssiSample[] = [];
    if (connected.isConnected) {
      const hasValidBssid: boolean = connected.bssid !== '-' && connected.bssid !== '00:00:00:00:00:00';
      const sameAp: boolean = previous.connected.isConnected && (hasValidBssid
        ? previous.connected.bssid === connected.bssid
        : previous.connected.ssid === connected.ssid);
      nextHistory = sameAp ? previous.history.slice() : [];
      if (connected.rssi !== null) {
        nextHistory.push({ timestampMs: now, rssi: connected.rssi });
        if (nextHistory.length > 32) {
          nextHistory = nextHistory.slice(nextHistory.length - 32);
        }
      }
    }

    return {
      wifiEnabled: wifiEnabled,
      connected: connected,
      history: nextHistory,
      scanResults: scanList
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
        const rssi: number = item.rssi;
        if (!Number.isFinite(freq) || !Number.isFinite(rssi) || rssi <= -127 || rssi >= 0) {
          continue;
        }
        const ch: number | null = SignalConverters.wifiFrequencyToChannel(freq);
        if (ch === null) {
          continue;
        }
        const bwMhz: number = WifiCollector.mapChannelWidthMhz(Number(item.channelWidth));
        const band: WifiBandFilter = SignalConverters.wifiFrequencyToBand(freq);
        const stdInt: number = WifiCollector.mapCategoryToStandard(Number(item.supportedWifiCategory), freq);
        mapped.push({
          ssid: item.ssid ?? '',
          bssid: item.bssid && item.bssid.length > 0 ? item.bssid : '-',
          rssi: rssi,
          frequencyMhz: freq,
          channel: ch,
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

    const empty: ConnectedWifiInfo = createEmptyWifiState().connected;
    empty.ssid = wifiEnabled ? '未连接 WiFi' : 'WiFi 已关闭';
    empty.deviceName = brand;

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
      const freq: number | null = Number.isFinite(linked.frequency) && linked.frequency > 0 ? linked.frequency : null;
      const ch: number | null = SignalConverters.wifiFrequencyToChannel(freq);
      const bwMhz: number = WifiCollector.mapChannelWidthMhz(Number(linked.channelWidth));
      const rawStdEnum: number = Number(linked.wifiStandard);
      let stdInt: number = WifiCollector.mapWifiStandardEnum(rawStdEnum);
      let stdName: string = WifiCollector.mapWifiStandardEnumName(rawStdEnum);

      let ipv4: string = SignalConverters.intToIpv4(linked.ipAddress);
      let gateway: string = '-';
      let netmask: string = '-';
      let dns: string = '-';
      let ipv6: string = '-';

      try {
        const ipInfo: wifiManager.IpInfo = wifiManager.getIpInfo();
        if (Number.isFinite(ipInfo.ipAddress) && ipInfo.ipAddress !== 0) {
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

      let matchedSecurity: string = '-';
      const validLinkedBssid: boolean = Boolean(linked.bssid) && linked.bssid !== '-' && linked.bssid !== '00:00:00:00:00:00';
      if (validLinkedBssid) {
        const lowerLinkedBssid: string = linked.bssid.toLowerCase();
        for (let i = 0; i < aps.length; i++) {
          if (aps[i].bssid.toLowerCase() === lowerLinkedBssid) {
            matchedSecurity = aps[i].securityLabel;
            if (aps[i].wifiStandard === 7 && stdInt === 0) {
              stdInt = 7;
              stdName = '802.11BE (Wi-Fi 7)';
            }
            break;
          }
        }
      }

      const validRssi: number | null = Number.isFinite(linked.rssi) && linked.rssi < 0 && linked.rssi > -127
        ? linked.rssi
        : null;
      const validLinkSpeed: number | null = Number.isFinite(linked.linkSpeed) && linked.linkSpeed > 0
        ? linked.linkSpeed
        : null;
      return {
        isConnected: true,
        ssid: linked.ssid && linked.ssid.length > 0 ? linked.ssid : '已连接 WiFi',
        bssid: linked.bssid && linked.bssid.length > 0 ? linked.bssid : '-',
        rssi: validRssi,
        linkSpeedMbps: validLinkSpeed,
        frequencyMhz: freq,
        channel: ch,
        bandwidthMhz: bwMhz,
        wifiStandard: stdInt,
        wifiStandardName: stdName,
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
