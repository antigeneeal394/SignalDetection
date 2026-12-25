import { GnssConstellation, SignalQuality } from '../model/SignalModels';

export interface FreshPalette {
  isDark: boolean;
  canvas: string;
  card: string;
  subtleTile: string;
  border: string;
  divider: string;
  primary: string;
  primarySoft: string;
  onPrimary: string;
  secondary: string;
  secondarySoft: string;
  textPrimary: string;
  textSecondary: string;
  textMuted: string;
  excellent: string;
  excellentBg: string;
  good: string;
  goodBg: string;
  fair: string;
  fairBg: string;
  poor: string;
  poorBg: string;
}

export const LIGHT_PALETTE: FreshPalette = {
  isDark: false,
  canvas: '#F3F8F7',
  card: '#FFFFFF',
  subtleTile: '#F6FAFA',
  border: '#DCEBE8',
  divider: '#EAF2F0',
  primary: '#0B7A70',
  primarySoft: '#EAF8F6',
  onPrimary: '#FFFFFF',
  secondary: '#0369A1',
  secondarySoft: '#E0F2FE',
  textPrimary: '#0F292A',
  textSecondary: '#415E61',
  textMuted: '#527073',
  excellent: '#047857',
  excellentBg: '#ECFDF5',
  good: '#0B7A70',
  goodBg: '#F0FDFA',
  fair: '#B45309',
  fairBg: '#FFFBEB',
  poor: '#BE123C',
  poorBg: '#FFF1F2'
};

export const DARK_PALETTE: FreshPalette = {
  isDark: true,
  canvas: '#0B1517',
  card: '#122124',
  subtleTile: '#172A2E',
  border: '#20383D',
  divider: '#1B3035',
  primary: '#2DD4BF',
  primarySoft: '#122F30',
  onPrimary: '#042F2E',
  secondary: '#38BDF8',
  secondarySoft: '#0F2E42',
  textPrimary: '#EAF6F5',
  textSecondary: '#97B5B8',
  textMuted: '#7E9EA1',
  excellent: '#34D399',
  excellentBg: '#0E2F26',
  good: '#2DD4BF',
  goodBg: '#103130',
  fair: '#FBBF24',
  fairBg: '#332710',
  poor: '#FB7185',
  poorBg: '#381620'
};

export const CHANNEL_CURVE_COLORS: string[] = [
  '#0B7A70',
  '#0369A1',
  '#047857',
  '#B45309',
  '#6D28D9',
  '#BE123C',
  '#0E7490',
  '#BE185D'
];

export const CHANNEL_CURVE_COLORS_DARK: string[] = [
  '#2DD4BF',
  '#38BDF8',
  '#34D399',
  '#FBBF24',
  '#A78BFA',
  '#FB7185',
  '#22D3EE',
  '#F472B6'
];

export class FreshTheme {
  static palette(darkMode: boolean): FreshPalette {
    return darkMode ? DARK_PALETTE : LIGHT_PALETTE;
  }

  static channelColors(darkMode: boolean): string[] {
    return darkMode ? CHANNEL_CURVE_COLORS_DARK : CHANNEL_CURVE_COLORS;
  }

  static qualityFg(palette: FreshPalette, quality: SignalQuality): string {
    switch (quality) {
      case SignalQuality.EXCELLENT:
        return palette.excellent;
      case SignalQuality.GOOD:
        return palette.good;
      case SignalQuality.FAIR:
        return palette.fair;
      case SignalQuality.POOR:
        return palette.poor;
      default:
        return palette.textMuted;
    }
  }

  static qualityBg(palette: FreshPalette, quality: SignalQuality): string {
    switch (quality) {
      case SignalQuality.EXCELLENT:
        return palette.excellentBg;
      case SignalQuality.GOOD:
        return palette.goodBg;
      case SignalQuality.FAIR:
        return palette.fairBg;
      case SignalQuality.POOR:
        return palette.poorBg;
      default:
        return palette.subtleTile;
    }
  }

  static constellationColor(palette: FreshPalette, c: GnssConstellation): string {
    switch (c) {
      case GnssConstellation.GPS:
        return palette.isDark ? '#38BDF8' : '#0369A1';
      case GnssConstellation.BEIDOU:
        return palette.isDark ? '#FB7185' : '#BE123C';
      case GnssConstellation.GLONASS:
        return palette.isDark ? '#A78BFA' : '#6D28D9';
      case GnssConstellation.GALILEO:
        return palette.isDark ? '#2DD4BF' : '#0B7A70';
      case GnssConstellation.QZSS:
        return palette.isDark ? '#FBBF24' : '#B45309';
      default:
        return palette.textMuted;
    }
  }

  static hexToRgba(hex: string, alpha: number): string {
    const safeAlpha: number = Number.isFinite(alpha) ? Math.max(0, Math.min(1, alpha)) : 1;
    const clean: string = hex.replace('#', '');
    if (!/^[0-9A-Fa-f]{6}$/.test(clean)) {
      return `rgba(11, 122, 112, ${safeAlpha})`;
    }
    const r: number = parseInt(clean.slice(0, 2), 16);
    const g: number = parseInt(clean.slice(2, 4), 16);
    const b: number = parseInt(clean.slice(4, 6), 16);
    return `rgba(${r}, ${g}, ${b}, ${safeAlpha})`;
  }
}
