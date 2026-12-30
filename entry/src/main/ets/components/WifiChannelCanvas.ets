import { WifiAccessPoint, WifiBandFilter } from '../model/SignalModels';
import { SignalConverters } from '../utils/SignalConverters';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';

interface LabelCluster {
  channel: number;
  band: WifiBandFilter;
  label: string;
  peakRssi: number;
  color: string;
}

interface PlacedLabel {
  x: number;
  y: number;
}

interface AxisChannelSlot {
  key: string;
  band: WifiBandFilter;
  bandRank: number;
  channel: number;
  label: string;
}

@Component
export struct WifiChannelCanvas {
  @Prop @Watch('onRedrawNeeded') accessPoints: WifiAccessPoint[] = [];
  @Prop @Watch('onRedrawNeeded') bandFilter: WifiBandFilter = WifiBandFilter.ALL;
  @Prop @Watch('onRedrawNeeded') privacyMask: boolean = false;
  @Prop @Watch('onRedrawNeeded') darkMode: boolean = false;
  @Prop @Watch('onVisibilityChanged') isVisible: boolean = true;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isReady: boolean = false;
  private needsRedraw: boolean = false;

  private requestDraw(): void {
    if (!this.isReady) {
      return;
    }
    if (!this.isVisible) {
      this.needsRedraw = true;
      return;
    }
    this.needsRedraw = false;
    this.draw();
  }

  onVisibilityChanged(): void {
    if (this.isVisible && this.isReady && this.needsRedraw) {
      this.needsRedraw = false;
      this.draw();
    }
  }

  onRedrawNeeded(): void {
    this.requestDraw();
  }

  private getFilteredAps(): WifiAccessPoint[] {
    const list: WifiAccessPoint[] = [];
    for (let i = 0; i < this.accessPoints.length; i++) {
      const ap: WifiAccessPoint = this.accessPoints[i];
      if (!Number.isFinite(ap.rssi) || !Number.isFinite(ap.channel)) {
        continue;
      }
      if (this.bandFilter === WifiBandFilter.ALL || ap.band === this.bandFilter) {
        list.push(ap);
      }
    }
    return list;
  }

  private hashKey(str: string): number {
    let h: number = 0;
    for (let i = 0; i < str.length; i++) {
      h = ((h << 5) - h + str.charCodeAt(i)) | 0;
    }
    return h >>> 0;
  }

  private bandRank(band: WifiBandFilter): number {
    if (band === WifiBandFilter.BAND_24G) return 0;
    if (band === WifiBandFilter.BAND_5G) return 1;
    if (band === WifiBandFilter.BAND_6G) return 2;
    return 3;
  }

  private slotKey(band: WifiBandFilter, ch: number): string {
    return `${band.toString()}:${ch}`;
  }

  private buildAxisSlots(filtered: WifiAccessPoint[]): AxisChannelSlot[] {
    const slotMap: Map<string, AxisChannelSlot> = new Map<string, AxisChannelSlot>();
    const addSlot = (band: WifiBandFilter, ch: number): void => {
      const key: string = this.slotKey(band, ch);
      if (!slotMap.has(key)) {
        const label: string = (this.bandFilter === WifiBandFilter.ALL && band === WifiBandFilter.BAND_6G)
          ? `6G-${ch}`
          : ch.toString();
        slotMap.set(key, {
          key: key,
          band: band,
          bandRank: this.bandRank(band),
          channel: ch,
          label: label
        });
      }
    };

    if (this.bandFilter === WifiBandFilter.BAND_24G) {
      for (let c = 1; c <= 13; c++) {
        addSlot(WifiBandFilter.BAND_24G, c);
      }
    } else if (this.bandFilter === WifiBandFilter.BAND_5G) {
      const defaults: number[] = [36, 40, 44, 48, 52, 64, 149, 153, 157, 161, 165];
      for (let i = 0; i < defaults.length; i++) {
        addSlot(WifiBandFilter.BAND_5G, defaults[i]);
      }
      for (let i = 0; i < filtered.length; i++) {
        addSlot(WifiBandFilter.BAND_5G, filtered[i].channel);
      }
    } else if (this.bandFilter === WifiBandFilter.BAND_6G) {
      const defaults6: number[] = [1, 33, 65, 97];
      for (let i = 0; i < defaults6.length; i++) {
        addSlot(WifiBandFilter.BAND_6G, defaults6[i]);
      }
      for (let i = 0; i < filtered.length; i++) {
        addSlot(WifiBandFilter.BAND_6G, filtered[i].channel);
      }
    } else {
      const base24: number[] = [1, 3, 6, 9, 11, 13];
      for (let i = 0; i < base24.length; i++) {
        addSlot(WifiBandFilter.BAND_24G, base24[i]);
      }
      let hasHighBand: boolean = false;
      for (let i = 0; i < filtered.length; i++) {
        if (filtered[i].band === WifiBandFilter.BAND_5G || filtered[i].band === WifiBandFilter.BAND_6G) {
          addSlot(filtered[i].band, filtered[i].channel);
          hasHighBand = true;
        }
      }
      if (!hasHighBand) {
        addSlot(WifiBandFilter.BAND_5G, 36);
        addSlot(WifiBandFilter.BAND_5G, 44);
        addSlot(WifiBandFilter.BAND_5G, 149);
        addSlot(WifiBandFilter.BAND_5G, 157);
      }
    }

    const sorted: AxisChannelSlot[] = [];
    slotMap.forEach((slot: AxisChannelSlot) => {
      sorted.push(slot);
    });
    sorted.sort((a: AxisChannelSlot, b: AxisChannelSlot) => {
      if (a.bandRank !== b.bandRank) {
        return a.bandRank - b.bandRank;
      }
      return a.channel - b.channel;
    });
    return sorted;
  }

  private draw(): void {
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }

    const palette: FreshPalette = FreshTheme.palette(this.darkMode);
    this.ctx.clearRect(0, 0, w, h);

    const filtered: WifiAccessPoint[] = this.getFilteredAps();
    if (filtered.length === 0) {
      this.ctx.font = '12vp sans-serif';
      this.ctx.fillStyle = palette.textMuted;
      this.ctx.textAlign = 'center';
      this.ctx.textBaseline = 'middle';
      this.ctx.fillText('当前频段暂无扫描到的 WiFi 信号', w / 2, h / 2);
      return;
    }

    const axisSlots: AxisChannelSlot[] = this.buildAxisSlots(filtered);
    const padL: number = 34;
    const padR: number = 12;
    const padT: number = 22;
    const padB: number = 24;
    const chartW: number = Math.max(1, w - padL - padR);
    const chartH: number = Math.max(1, h - padT - padB);
    const baseY: number = padT + chartH;

    const minDbm: number = -100;
    const maxDbm: number = -30;

    const yForDbm = (dbm: number): number => {
      const clamped: number = Math.max(minDbm, Math.min(maxDbm, dbm));
      const ratio: number = (clamped - minDbm) / (maxDbm - minDbm);
      return baseY - ratio * chartH;
    };

    const clampX = (x: number): number => Math.max(padL, Math.min(w - padR, x));

    const xForSlot = (band: WifiBandFilter, ch: number): number => {
      if (axisSlots.length <= 1) {
        return padL + chartW / 2;
      }
      const targetKey: string = this.slotKey(band, ch);
      let pos: number = -1;
      for (let i = 0; i < axisSlots.length; i++) {
        if (axisSlots[i].key === targetKey) {
          pos = i;
          break;
        }
      }
      if (pos < 0) {
        const targetRank: number = this.bandRank(band);
        let lowerIdx: number = -1;
        let upperIdx: number = -1;
        for (let i = 0; i < axisSlots.length; i++) {
          const s: AxisChannelSlot = axisSlots[i];
          if (s.bandRank < targetRank || (s.bandRank === targetRank && s.channel < ch)) {
            lowerIdx = i;
          } else if (upperIdx < 0) {
            upperIdx = i;
          }
        }
        if (lowerIdx < 0) {
          pos = 0;
        } else if (upperIdx < 0) {
          pos = axisSlots.length - 1;
        } else if (axisSlots[lowerIdx].bandRank === targetRank && axisSlots[upperIdx].bandRank === targetRank) {
          const frac: number = (ch - axisSlots[lowerIdx].channel) /
            Math.max(1, axisSlots[upperIdx].channel - axisSlots[lowerIdx].channel);
          pos = lowerIdx + frac;
        } else {
          pos = (lowerIdx + upperIdx) / 2;
        }
      }
      const padSlots: number = 1.1;
      return padL + ((pos + padSlots * 0.5) / (axisSlots.length - 1 + padSlots)) * chartW;
    };

    // Grid lines
    const dbmLines: number[] = [-40, -60, -80, -100];
    this.ctx.font = '10vp sans-serif';
    this.ctx.textAlign = 'right';
    this.ctx.textBaseline = 'middle';
    for (let i = 0; i < dbmLines.length; i++) {
      const lvl: number = dbmLines[i];
      const y: number = yForDbm(lvl);
      this.ctx.save();
      this.ctx.beginPath();
      if (lvl !== -100) {
        this.ctx.setLineDash([4, 4]);
      }
      this.ctx.strokeStyle = palette.divider;
      this.ctx.lineWidth = 1;
      this.ctx.moveTo(padL, y);
      this.ctx.lineTo(w - padR, y);
      this.ctx.stroke();
      this.ctx.restore();

      this.ctx.fillStyle = palette.textMuted;
      this.ctx.fillText(lvl.toString(), padL - 6, y);
    }

    const slotW: number = chartW / Math.max(2, axisSlots.length + 1);
    const clusterMap: Map<string, LabelCluster> = new Map<string, LabelCluster>();
    const clusterCountMap: Map<string, number> = new Map<string, number>();

    const curveColors: string[] = FreshTheme.channelColors(this.darkMode);

    for (let i = 0; i < filtered.length; i++) {
      const ap: WifiAccessPoint = filtered[i];
      const keyForColor: string = ap.ssid.length > 0 ? ap.ssid : ap.bssid;
      const color: string = curveColors[this.hashKey(keyForColor) % curveColors.length];

      const cx: number = xForSlot(ap.band, ap.channel);
      const peakY: number = yForDbm(ap.rssi);
      let halfSpan: number = Math.max(14, Math.min(chartW * 0.10, slotW * 0.78));
      if (ap.bandwidthMhz >= 160) {
        halfSpan = Math.max(26, Math.min(chartW * 0.24, slotW * 2.0));
      } else if (ap.bandwidthMhz >= 80) {
        halfSpan = Math.max(20, Math.min(chartW * 0.18, slotW * 1.4));
      } else if (ap.bandwidthMhz >= 40) {
        halfSpan = Math.max(16, Math.min(chartW * 0.14, slotW * 1.1));
      }

      const startX: number = clampX(cx - halfSpan);
      const endX: number = clampX(cx + halfSpan);
      const c1x: number = clampX(cx - halfSpan * 0.45);
      const c2x: number = clampX(cx - halfSpan * 0.35);
      const c3x: number = clampX(cx + halfSpan * 0.35);
      const c4x: number = clampX(cx + halfSpan * 0.45);

      const grad: CanvasGradient = this.ctx.createLinearGradient(0, peakY, 0, baseY);
      grad.addColorStop(0, FreshTheme.hexToRgba(color, this.darkMode ? 0.28 : 0.20));
      grad.addColorStop(1, FreshTheme.hexToRgba(color, 0.02));

      this.ctx.beginPath();
      this.ctx.moveTo(startX, baseY);
      this.ctx.bezierCurveTo(c1x, baseY, c2x, peakY, cx, peakY);
      this.ctx.bezierCurveTo(c3x, peakY, c4x, baseY, endX, baseY);
      this.ctx.closePath();
      this.ctx.fillStyle = grad;
      this.ctx.fill();

      this.ctx.beginPath();
      this.ctx.moveTo(startX, baseY);
      this.ctx.bezierCurveTo(c1x, baseY, c2x, peakY, cx, peakY);
      this.ctx.bezierCurveTo(c3x, peakY, c4x, baseY, endX, baseY);
      this.ctx.strokeStyle = color;
      this.ctx.lineWidth = 1.8;
      this.ctx.stroke();

      const rawName: string = ap.ssid.trim().length > 0 ? ap.ssid : '<隐藏>';
      const clusterKey: string = `${ap.band}_${ap.channel}_${rawName}`;
      const prevCount: number = clusterCountMap.get(clusterKey) ?? 0;
      clusterCountMap.set(clusterKey, prevCount + 1);

      const existing: LabelCluster | undefined = clusterMap.get(clusterKey);
      if (existing === undefined || ap.rssi > existing.peakRssi) {
        const masked: string = rawName === '<隐藏>' ? rawName : SignalConverters.maskIfPrivate(rawName, this.privacyMask, 3);
        const shortName: string = masked.length > 10 ? `${masked.slice(0, 9)}…` : masked;
        clusterMap.set(clusterKey, {
          channel: ap.channel,
          band: ap.band,
          label: shortName,
          peakRssi: ap.rssi,
          color: color
        });
      }
    }

    // Build sorted non-overlapping labels
    const clusters: LabelCluster[] = [];
    clusterMap.forEach((c: LabelCluster, key: string) => {
      const cnt: number = clusterCountMap.get(key) ?? 1;
      clusters.push({
        channel: c.channel,
        band: c.band,
        label: cnt > 1 ? `${c.label} ×${cnt}` : c.label,
        peakRssi: c.peakRssi,
        color: c.color
      });
    });
    clusters.sort((a: LabelCluster, b: LabelCluster) => b.peakRssi - a.peakRssi);

    const placed: PlacedLabel[] = [];
    this.ctx.font = 'bold 10vp sans-serif';
    this.ctx.textAlign = 'center';
    this.ctx.textBaseline = 'bottom';
    const maxLabels: number = Math.min(10, clusters.length);
    for (let i = 0; i < maxLabels; i++) {
      const item: LabelCluster = clusters[i];
      const cx: number = Math.max(padL + 26, Math.min(w - padR - 26, xForSlot(item.band, item.channel)));
      let ly: number = yForDbm(item.peakRssi) - 4;

      for (let attempt = 0; attempt < 4; attempt++) {
        let collision: boolean = false;
        for (let p = 0; p < placed.length; p++) {
          if (Math.abs(placed[p].x - cx) < 46 && Math.abs(placed[p].y - ly) < 12) {
            collision = true;
            break;
          }
        }
        if (!collision) {
          break;
        }
        ly -= 12;
      }

      ly = Math.max(12, ly);
      let finalCollision: boolean = false;
      for (let p = 0; p < placed.length; p++) {
        if (Math.abs(placed[p].x - cx) < 46 && Math.abs(placed[p].y - ly) < 12) {
          finalCollision = true;
          break;
        }
      }
      if (finalCollision) {
        continue;
      }
      placed.push({ x: cx, y: ly });
      this.ctx.fillStyle = item.color;
      this.ctx.fillText(item.label, cx, ly);
    }

    // X-axis channel ticks
    this.ctx.font = '10vp sans-serif';
    this.ctx.fillStyle = palette.textMuted;
    this.ctx.textAlign = 'center';
    this.ctx.textBaseline = 'top';
    const maxTicks: number = 9;
    const step: number = axisSlots.length > maxTicks ? Math.ceil(axisSlots.length / maxTicks) : 1;
    const lastIdx: number = axisSlots.length - 1;
    const lastTickX: number = lastIdx >= 0 ? xForSlot(axisSlots[lastIdx].band, axisSlots[lastIdx].channel) : 0;
    const minTickGap: number = 30;
    let prevTickX: number = -9999;
    for (let i = 0; i < axisSlots.length; i++) {
      const slot: AxisChannelSlot = axisSlots[i];
      const tx: number = xForSlot(slot.band, slot.channel);
      if (i === lastIdx) {
        this.ctx.fillText(slot.label, tx, baseY + 6);
      } else if (i % step === 0 && tx - prevTickX >= minTickGap && lastTickX - tx >= minTickGap) {
        this.ctx.fillText(slot.label, tx, baseY + 6);
        prevTickX = tx;
      }
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(205)
      .onReady(() => {
        this.isReady = true;
        this.requestDraw();
      })
      .onAreaChange((oldArea: Area, newArea: Area) => {
        if (this.isReady && (oldArea.width !== newArea.width || oldArea.height !== newArea.height)) {
          this.requestDraw();
        }
      })
  }
}
