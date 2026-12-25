import {
  SignalQuality,
  WifiAccessPoint,
  WifiApGroup,
  WifiBandFilter
} from '../model/SignalModels';

export interface ChannelScore {
  channel: number;
  score: number;
}

/**
 * Pure offline RF, channel, signal quality, and privacy masking helpers (strict ArkTS).
 */
export class SignalConverters {
  static qualityLabel(quality: SignalQuality): string {
    switch (quality) {
      case SignalQuality.EXCELLENT:
        return '极佳';
      case SignalQuality.GOOD:
        return '良好';
      case SignalQuality.FAIR:
        return '一般';
      case SignalQuality.POOR:
        return '较差';
      default:
        return '未知';
    }
  }

  static wifiFrequencyToChannel(freqMhz: number | null): number | null {
    if (freqMhz === null || !Number.isFinite(freqMhz) || freqMhz <= 0) {
      return null;
    }
    if (freqMhz === 2484) {
      return 14;
    }
    if (freqMhz >= 2412 && freqMhz <= 2472) {
      return Math.floor((freqMhz - 2407) / 5);
    }
    if (freqMhz >= 5170 && freqMhz <= 5895) {
      return Math.floor((freqMhz - 5000) / 5);
    }
    if (freqMhz === 5935) {
      return 2;
    }
    if (freqMhz >= 5955 && freqMhz <= 7115) {
      return Math.floor((freqMhz - 5950) / 5);
    }
    return null;
  }

  static wifiFrequencyToBand(freqMhz: number): WifiBandFilter {
    if (!Number.isFinite(freqMhz)) {
      return WifiBandFilter.ALL;
    }
    if (freqMhz >= 2400 && freqMhz <= 2500) {
      return WifiBandFilter.BAND_24G;
    }
    if (freqMhz >= 4900 && freqMhz <= 5900) {
      return WifiBandFilter.BAND_5G;
    }
    if (freqMhz >= 5925 && freqMhz <= 7125) {
      return WifiBandFilter.BAND_6G;
    }
    return WifiBandFilter.ALL;
  }

  static intToIpv4(ipNum: number): string {
    if (!Number.isFinite(ipNum) || ipNum === 0) {
      return '-';
    }
    const b1: number = (ipNum >>> 24) & 0xFF;
    const b2: number = (ipNum >>> 16) & 0xFF;
    const b3: number = (ipNum >>> 8) & 0xFF;
    const b4: number = ipNum & 0xFF;
    return `${b1}.${b2}.${b3}.${b4}`;
  }

  static gradeRsrp(rsrp: number | null): SignalQuality {
    if (rsrp === null || !Number.isFinite(rsrp) || rsrp < -160 || rsrp > -30) {
      return SignalQuality.UNKNOWN;
    }
    if (rsrp >= -85) return SignalQuality.EXCELLENT;
    if (rsrp >= -100) return SignalQuality.GOOD;
    if (rsrp >= -112) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static gradeRsrq(rsrq: number | null): SignalQuality {
    if (rsrq === null || !Number.isFinite(rsrq) || rsrq < -40 || rsrq > 0) {
      return SignalQuality.UNKNOWN;
    }
    if (rsrq >= -8) return SignalQuality.EXCELLENT;
    if (rsrq >= -12) return SignalQuality.GOOD;
    if (rsrq >= -16) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static gradeSinr(sinr: number | null): SignalQuality {
    if (sinr === null || !Number.isFinite(sinr) || sinr < -30 || sinr > 50) {
      return SignalQuality.UNKNOWN;
    }
    if (sinr >= 15) return SignalQuality.EXCELLENT;
    if (sinr >= 8) return SignalQuality.GOOD;
    if (sinr >= 0) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static gradeWifiRssi(rssi: number | null): SignalQuality {
    if (rssi === null || !Number.isFinite(rssi) || rssi <= -127 || rssi >= 0) {
      return SignalQuality.UNKNOWN;
    }
    if (rssi >= -55) return SignalQuality.EXCELLENT;
    if (rssi >= -68) return SignalQuality.GOOD;
    if (rssi >= -80) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static rsrpToBars(rsrp: number | null, fallbackLevel: number = 0): number {
    if (rsrp === null || !Number.isFinite(rsrp)) {
      const safeFallback: number = Number.isFinite(fallbackLevel) ? fallbackLevel : 0;
      return Math.max(0, Math.min(4, Math.floor(safeFallback)));
    }
    if (rsrp >= -85) return 4;
    if (rsrp >= -98) return 3;
    if (rsrp >= -110) return 2;
    if (rsrp >= -122) return 1;
    return 0;
  }

  static recommendBest24GChannels(aps: WifiAccessPoint[]): number[] {
    const band24: WifiAccessPoint[] = [];
    for (let i = 0; i < aps.length; i++) {
      if (aps[i].band === WifiBandFilter.BAND_24G && Number.isFinite(aps[i].rssi) && Number.isFinite(aps[i].channel)) {
        band24.push(aps[i]);
      }
    }
    const candidates: number[] = [1, 6, 11];
    if (band24.length === 0) {
      return candidates;
    }

    const scores: ChannelScore[] = [];
    for (let c = 0; c < candidates.length; c++) {
      const ch: number = candidates[c];
      let sum: number = 0;
      for (let i = 0; i < band24.length; i++) {
        const ap: WifiAccessPoint = band24[i];
        const dist: number = Math.abs(ap.channel - ch);
        let overlap: number = 0;
        if (dist === 0) {
          overlap = 4.0;
        } else if (dist <= 2) {
          overlap = 2.5;
        } else if (dist <= 4) {
          overlap = 1.0;
        }
        const clampedStrength: number = Math.max(5, Math.min(65, ap.rssi + 100));
        sum += overlap * (clampedStrength / 20.0);
      }
      scores.push({ channel: ch, score: sum });
    }

    scores.sort((a: ChannelScore, b: ChannelScore) => a.score - b.score);
    const minScore: number = scores[0].score;
    const result: number[] = [];
    for (let i = 0; i < scores.length; i++) {
      if (scores[i].score <= minScore + 2.5 && result.length < 2) {
        result.push(scores[i].channel);
      }
    }
    return result;
  }

  static groupWifiAccessPoints(aps: WifiAccessPoint[], privacyEnabled: boolean): WifiApGroup[] {
    const map: Map<string, WifiAccessPoint[]> = new Map<string, WifiAccessPoint[]>();
    for (let i = 0; i < aps.length; i++) {
      const ap: WifiAccessPoint = aps[i];
      const key: string = ap.ssid.trim().length > 0 ? ap.ssid : '<隐藏网络>';
      const list: WifiAccessPoint[] | undefined = map.get(key);
      if (list !== undefined) {
        list.push(ap);
      } else {
        map.set(key, [ap]);
      }
    }

    const groups: WifiApGroup[] = [];
    map.forEach((nodes: WifiAccessPoint[], key: string) => {
      nodes.sort((a: WifiAccessPoint, b: WifiAccessPoint) => {
        const ar: number = Number.isFinite(a.rssi) ? a.rssi : -999;
        const br: number = Number.isFinite(b.rssi) ? b.rssi : -999;
        return br - ar;
      });
      const display: string = key === '<隐藏网络>' ? key : SignalConverters.maskIfPrivate(key, privacyEnabled, 3);
      groups.push({
        ssidKey: key,
        displayName: display,
        primaryAp: nodes[0],
        nodes: nodes
      });
    });

    groups.sort((a: WifiApGroup, b: WifiApGroup) => {
      const ar: number = Number.isFinite(a.primaryAp.rssi) ? a.primaryAp.rssi : -999;
      const br: number = Number.isFinite(b.primaryAp.rssi) ? b.primaryAp.rssi : -999;
      return br - ar;
    });
    return groups;
  }

  static bearingToCompass(bearingDeg: number | null): string {
    if (bearingDeg === null || !Number.isFinite(bearingDeg)) {
      return '-';
    }
    const normalized: number = ((bearingDeg % 360) + 360) % 360;
    const labels: string[] = ['北', '东北', '东', '东南', '南', '西南', '西', '西北'];
    const idx: number = Math.floor((normalized + 22.5) / 45) % 8;
    return `${Math.round(normalized) % 360}° ${labels[idx]}`;
  }

  private static isIpv4Address(val: string): boolean {
    const dots: string[] = val.split('.');
    if (dots.length !== 4) {
      return false;
    }
    for (let i = 0; i < 4; i++) {
      if (!/^\d{1,3}$/.test(dots[i])) {
        return false;
      }
      const octet: number = Number(dots[i]);
      if (octet < 0 || octet > 255) {
        return false;
      }
    }
    return true;
  }

  private static isIpv6Address(val: string): boolean {
    return val.indexOf(':') >= 0 && /^[0-9A-Fa-f:%.\-_]+$/.test(val) && val.split(':').length >= 3;
  }

  static maskIfPrivate(value: string, privacyEnabled: boolean, keepPrefix: number = 2): string {
    if (!privacyEnabled || value === '-' || value.trim().length === 0) {
      return value;
    }
    if (value.indexOf(',') >= 0) {
      const parts: string[] = value.split(',');
      let allIps: boolean = true;
      for (let i = 0; i < parts.length; i++) {
        const trimmed: string = parts[i].trim();
        if (trimmed.length === 0 || (!SignalConverters.isIpv4Address(trimmed) && !SignalConverters.isIpv6Address(trimmed))) {
          allIps = false;
          break;
        }
      }
      if (allIps) {
        const maskedParts: string[] = [];
        for (let i = 0; i < parts.length; i++) {
          maskedParts.push(SignalConverters.maskIfPrivate(parts[i].trim(), true, keepPrefix));
        }
        return maskedParts.join(', ');
      }
    }
    if (/^[0-9A-Fa-f:]{12,}$/.test(value) && value.indexOf(':') >= 0) {
      const prefix: string = value.slice(0, 5).replace(/:+$/, '');
      return `${prefix}:**:**:${value.slice(value.length - 2)}`;
    }
    if (SignalConverters.isIpv4Address(value)) {
      const dots: string[] = value.split('.');
      return `${dots[0]}.${dots[1]}.*.*`;
    }
    if (value.length <= keepPrefix + 2) {
      return '****';
    }
    return `${value.slice(0, keepPrefix)}****${value.slice(value.length - 1)}`;
  }

  static maskCoordinate(coord: number | null, privacyEnabled: boolean): string {
    if (coord === null || !Number.isFinite(coord)) {
      return '-';
    }
    const formatted: string = coord.toFixed(6);
    if (!privacyEnabled) {
      return formatted;
    }
    const dotIdx: number = formatted.indexOf('.');
    return dotIdx > 0 ? `${formatted.slice(0, dotIdx)}.******` : '***.******';
  }

  static carrierBrandTag(carrierName: string, mnc: string, mcc: string = '460'): string {
    const lower: string = carrierName.toLowerCase();
    const isChinaMcc: boolean = mcc === '460' || mcc === '';
    if (lower.indexOf('移动') >= 0 || lower.indexOf('cmcc') >= 0 || lower.indexOf('china mobile') >= 0 ||
      (isChinaMcc && (mnc === '00' || mnc === '02' || mnc === '04' || mnc === '07' || mnc === '08'))) {
      return '移动';
    }
    if (lower.indexOf('联通') >= 0 || lower.indexOf('unicom') >= 0 ||
      (isChinaMcc && (mnc === '01' || mnc === '06' || mnc === '09'))) {
      return '联通';
    }
    if (lower.indexOf('电信') >= 0 || lower.indexOf('telecom') >= 0 ||
      (isChinaMcc && (mnc === '03' || mnc === '05' || mnc === '11'))) {
      return '电信';
    }
    if (lower.indexOf('广电') >= 0 || lower.indexOf('broadnet') >= 0 || (isChinaMcc && mnc === '15')) {
      return '广电';
    }
    return 'SIM';
  }

  static formatTimeHms(timestampMs: number): string {
    if (!Number.isFinite(timestampMs)) {
      return '-';
    }
    const d: Date = new Date(timestampMs);
    const hh: string = d.getHours().toString().padStart(2, '0');
    const mm: string = d.getMinutes().toString().padStart(2, '0');
    const ss: string = d.getSeconds().toString().padStart(2, '0');
    return `${hh}:${mm}:${ss}`;
  }

  static formatDateTime(timestampMs: number): string {
    if (!Number.isFinite(timestampMs)) {
      return '-';
    }
    const d: Date = new Date(timestampMs);
    const yyyy: string = d.getFullYear().toString();
    const mo: string = (d.getMonth() + 1).toString().padStart(2, '0');
    const dd: string = d.getDate().toString().padStart(2, '0');
    return `${yyyy}-${mo}-${dd} ${SignalConverters.formatTimeHms(timestampMs)}`;
  }
}
