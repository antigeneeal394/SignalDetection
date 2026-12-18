import {
  GnssConstellation,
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

  static lteEarfcnToBand(earfcn: number | null): string {
    if (earfcn === null || earfcn < 0) {
      return '-';
    }
    if (earfcn <= 599) return 'B1';
    if (earfcn <= 1199) return 'B2';
    if (earfcn <= 1949) return 'B3';
    if (earfcn <= 2399) return 'B4';
    if (earfcn <= 2649) return 'B5';
    if (earfcn >= 2750 && earfcn <= 3449) return 'B7';
    if (earfcn >= 3450 && earfcn <= 3799) return 'B8';
    if (earfcn >= 9210 && earfcn <= 9659) return 'B28';
    if (earfcn >= 37750 && earfcn <= 38249) return 'B38';
    if (earfcn >= 38250 && earfcn <= 38649) return 'B39';
    if (earfcn >= 38650 && earfcn <= 39649) return 'B40';
    if (earfcn >= 39650 && earfcn <= 41589) return 'B41';
    return 'LTE';
  }

  static nrArfcnToBand(nrarfcn: number | null): string {
    if (nrarfcn === null || nrarfcn < 0) {
      return '-';
    }
    if (nrarfcn >= 422000 && nrarfcn <= 434000) return 'N1';
    if (nrarfcn >= 361000 && nrarfcn <= 376000) return 'N3';
    if (nrarfcn >= 173800 && nrarfcn <= 178800) return 'N5';
    if (nrarfcn >= 185000 && nrarfcn <= 192000) return 'N8';
    if (nrarfcn >= 151600 && nrarfcn <= 160600) return 'N28';
    if (nrarfcn >= 499200 && nrarfcn <= 537999) return 'N41';
    if (nrarfcn >= 620000 && nrarfcn <= 653333) return 'N78';
    if (nrarfcn >= 693334 && nrarfcn <= 733333) return 'N79';
    if (nrarfcn >= 620000 && nrarfcn <= 680000) return 'N77';
    return 'NR';
  }

  static wifiFrequencyToChannel(freqMhz: number | null): number | null {
    if (freqMhz === null || freqMhz <= 0) {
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
    if (ipNum === 0) {
      return '-';
    }
    const b1: number = (ipNum >>> 24) & 0xFF;
    const b2: number = (ipNum >>> 16) & 0xFF;
    const b3: number = (ipNum >>> 8) & 0xFF;
    const b4: number = ipNum & 0xFF;
    return `${b1}.${b2}.${b3}.${b4}`;
  }

  static gradeRsrp(rsrp: number | null): SignalQuality {
    if (rsrp === null || rsrp < -160 || rsrp > -30) {
      return SignalQuality.UNKNOWN;
    }
    if (rsrp >= -85) return SignalQuality.EXCELLENT;
    if (rsrp >= -100) return SignalQuality.GOOD;
    if (rsrp >= -112) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static gradeRsrq(rsrq: number | null): SignalQuality {
    if (rsrq === null || rsrq < -40 || rsrq > 0) {
      return SignalQuality.UNKNOWN;
    }
    if (rsrq >= -8) return SignalQuality.EXCELLENT;
    if (rsrq >= -12) return SignalQuality.GOOD;
    if (rsrq >= -16) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static gradeSinr(sinr: number | null): SignalQuality {
    if (sinr === null || sinr < -30 || sinr > 50) {
      return SignalQuality.UNKNOWN;
    }
    if (sinr >= 15) return SignalQuality.EXCELLENT;
    if (sinr >= 8) return SignalQuality.GOOD;
    if (sinr >= 0) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static gradeWifiRssi(rssi: number | null): SignalQuality {
    if (rssi === null || rssi <= -127 || rssi > 0) {
      return SignalQuality.UNKNOWN;
    }
    if (rssi >= -55) return SignalQuality.EXCELLENT;
    if (rssi >= -68) return SignalQuality.GOOD;
    if (rssi >= -80) return SignalQuality.FAIR;
    return SignalQuality.POOR;
  }

  static rsrpToBars(rsrp: number | null, fallbackLevel: number = 0): number {
    if (rsrp === null) {
      return Math.max(0, Math.min(4, fallbackLevel));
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
      if (aps[i].band === WifiBandFilter.BAND_24G) {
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
      nodes.sort((a: WifiAccessPoint, b: WifiAccessPoint) => b.rssi - a.rssi);
      const display: string = key === '<隐藏网络>' ? key : SignalConverters.maskIfPrivate(key, privacyEnabled, 3);
      groups.push({
        ssidKey: key,
        displayName: display,
        primaryAp: nodes[0],
        nodes: nodes
      });
    });

    groups.sort((a: WifiApGroup, b: WifiApGroup) => b.primaryAp.rssi - a.primaryAp.rssi);
    return groups;
  }

  static bearingToCompass(bearingDeg: number | null): string {
    if (bearingDeg === null) {
      return '-';
    }
    const normalized: number = ((bearingDeg % 360) + 360) % 360;
    const labels: string[] = ['北', '东北', '东', '东南', '南', '西南', '西', '西北'];
    const idx: number = Math.floor((normalized + 22.5) / 45) % 8;
    return `${Math.round(normalized)}° ${labels[idx]}`;
  }

  static maskIfPrivate(value: string, privacyEnabled: boolean, keepPrefix: number = 2): string {
    if (!privacyEnabled || value === '-' || value.trim().length === 0) {
      return value;
    }
    if (value.indexOf(':') >= 0 && value.length >= 12) {
      return `${value.slice(0, 5)}:**:**:${value.slice(value.length - 2)}`;
    }
    const dots: string[] = value.split('.');
    if (dots.length === 4) {
      return `${dots[0]}.${dots[1]}.*.*`;
    }
    if (value.length <= keepPrefix + 2) {
      return '****';
    }
    return `${value.slice(0, keepPrefix)}****${value.slice(value.length - 1)}`;
  }

  static maskCoordinate(coord: number | null, privacyEnabled: boolean): string {
    if (coord === null) {
      return '-';
    }
    const formatted: string = coord.toFixed(6);
    if (!privacyEnabled) {
      return formatted;
    }
    const dotIdx: number = formatted.indexOf('.');
    return dotIdx > 0 ? `${formatted.slice(0, dotIdx)}.******` : '***.******';
  }

  static carrierBrandTag(carrierName: string, mnc: string): string {
    const lower: string = carrierName.toLowerCase();
    if (lower.indexOf('移动') >= 0 || lower.indexOf('cmcc') >= 0 || lower.indexOf('china mobile') >= 0 ||
      mnc === '00' || mnc === '02' || mnc === '04' || mnc === '07' || mnc === '08') {
      return '移动';
    }
    if (lower.indexOf('联通') >= 0 || lower.indexOf('unicom') >= 0 ||
      mnc === '01' || mnc === '06' || mnc === '09') {
      return '联通';
    }
    if (lower.indexOf('电信') >= 0 || lower.indexOf('telecom') >= 0 ||
      mnc === '03' || mnc === '05' || mnc === '11') {
      return '电信';
    }
    if (lower.indexOf('广电') >= 0 || lower.indexOf('broadnet') >= 0 || mnc === '15') {
      return '广电';
    }
    return 'SIM';
  }

  static formatTimeHms(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    const hh: string = d.getHours().toString().padStart(2, '0');
    const mm: string = d.getMinutes().toString().padStart(2, '0');
    const ss: string = d.getSeconds().toString().padStart(2, '0');
    return `${hh}:${mm}:${ss}`;
  }

  static formatDateTime(timestampMs: number): string {
    const d: Date = new Date(timestampMs);
    const yyyy: string = d.getFullYear().toString();
    const mo: string = (d.getMonth() + 1).toString().padStart(2, '0');
    const dd: string = d.getDate().toString().padStart(2, '0');
    return `${yyyy}-${mo}-${dd} ${SignalConverters.formatTimeHms(timestampMs)}`;
  }

  static constellationShort(c: GnssConstellation): string {
    return c.toString();
  }
}
