import { GnssConstellation, SatelliteInfo } from '../model/SignalModels';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';

@Component
export struct SatelliteBarChartCanvas {
  @Prop @Watch('onRedrawNeeded') satellites: SatelliteInfo[] = [];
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

  private draw(): void {
    const w: number = this.ctx.width;
    const h: number = this.ctx.height;
    if (w <= 0 || h <= 0) {
      return;
    }

    const palette: FreshPalette = FreshTheme.palette(this.darkMode);
    this.ctx.clearRect(0, 0, w, h);

    const valid: SatelliteInfo[] = [];
    for (let i = 0; i < this.satellites.length; i++) {
      const sat: SatelliteInfo = this.satellites[i];
      if (Number.isFinite(sat.cn0DbHz) && sat.cn0DbHz >= 0) {
        valid.push(sat);
      }
    }

    if (valid.length === 0) {
      this.ctx.font = '12vp sans-serif';
      this.ctx.fillStyle = palette.textMuted;
      this.ctx.textAlign = 'center';
      this.ctx.textBaseline = 'middle';
      this.ctx.fillText('暂无卫星信噪比数据', w / 2, h / 2);
      return;
    }

    valid.sort((a: SatelliteInfo, b: SatelliteInfo) => {
      if (a.usedInFix !== b.usedInFix) {
        return a.usedInFix ? -1 : 1;
      }
      return b.cn0DbHz - a.cn0DbHz;
    });

    const maxBars: number = Math.min(18, valid.length);
    const shown: SatelliteInfo[] = valid.slice(0, maxBars);

    const padL: number = 30;
    const padR: number = 10;
    const padT: number = 18;
    const padB: number = 32;
    const chartW: number = Math.max(1, w - padL - padR);
    const chartH: number = Math.max(1, h - padT - padB);
    const baseY: number = padT + chartH;
    const maxCn0: number = 50;

    const yForCn0 = (cn0: number): number => {
      const clamped: number = Math.max(0, Math.min(maxCn0, cn0));
      return baseY - (clamped / maxCn0) * chartH;
    };

    // Horizontal reference grid lines (0, 20, 30, 40 dB-Hz)
    const levels: number[] = [0, 20, 30, 40, 50];
    this.ctx.font = '9.5vp sans-serif';
    this.ctx.textAlign = 'right';
    this.ctx.textBaseline = 'middle';
    for (let i = 0; i < levels.length; i++) {
      const lvl: number = levels[i];
      const y: number = yForCn0(lvl);
      this.ctx.save();
      this.ctx.beginPath();
      if (lvl > 0) {
        this.ctx.setLineDash([4, 4]);
      }
      this.ctx.strokeStyle = palette.divider;
      this.ctx.lineWidth = 1;
      this.ctx.moveTo(padL, y);
      this.ctx.lineTo(w - padR, y);
      this.ctx.stroke();
      this.ctx.restore();

      if (lvl === 0 || lvl === 20 || lvl === 30 || lvl === 40) {
        this.ctx.fillStyle = palette.textMuted;
        this.ctx.fillText(lvl.toString(), padL - 5, y);
      }
    }

    const slotW: number = chartW / Math.max(1, shown.length);
    const barW: number = Math.max(4, Math.min(18, slotW * 0.64));
    const showAllLabels: boolean = slotW >= 18;
    const labelStep: number = showAllLabels ? 1 : Math.ceil(18 / Math.max(1, slotW));

    for (let i = 0; i < shown.length; i++) {
      const sat: SatelliteInfo = shown[i];
      const cx: number = padL + i * slotW + slotW / 2;
      const topY: number = yForCn0(sat.cn0DbHz);
      const barH: number = Math.max(sat.cn0DbHz > 0 ? 2 : 0, baseY - topY);
      const color: string = FreshTheme.constellationColor(palette, sat.constellation);
      const leftX: number = cx - barW / 2;

      if (barH > 0) {
        this.ctx.beginPath();
        this.ctx.rect(leftX, topY, barW, barH);
        if (sat.usedInFix) {
          this.ctx.fillStyle = color;
          this.ctx.fill();
        } else {
          this.ctx.fillStyle = FreshTheme.hexToRgba(color, this.darkMode ? 0.24 : 0.16);
          this.ctx.fill();
          this.ctx.strokeStyle = color;
          this.ctx.lineWidth = 1.2;
          this.ctx.stroke();
        }
      }

      if (i % labelStep === 0) {
        this.ctx.font = 'bold 8.5vp sans-serif';
        this.ctx.textAlign = 'center';
        this.ctx.textBaseline = 'bottom';
        this.ctx.fillStyle = sat.usedInFix ? color : palette.textMuted;
        if (sat.cn0DbHz > 0) {
          this.ctx.fillText(Math.round(sat.cn0DbHz).toString(), cx, Math.max(10, topY - 2));
        }

        const shortTag: string = this.constellationShort(sat.constellation);
        this.ctx.font = '8.5vp sans-serif';
        this.ctx.textBaseline = 'top';
        this.ctx.fillStyle = palette.textPrimary;
        this.ctx.fillText(`${sat.svid}`, cx, baseY + 4);
        this.ctx.font = '8vp sans-serif';
        this.ctx.fillStyle = color;
        this.ctx.fillText(shortTag, cx, baseY + 15);
      }
    }
  }

  private constellationShort(c: GnssConstellation): string {
    switch (c) {
      case GnssConstellation.GPS:
        return 'G';
      case GnssConstellation.BEIDOU:
        return 'B';
      case GnssConstellation.GLONASS:
        return 'R';
      case GnssConstellation.GALILEO:
        return 'E';
      case GnssConstellation.QZSS:
        return 'Q';
      case GnssConstellation.SBAS:
        return 'S';
      default:
        return 'O';
    }
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height(190)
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
