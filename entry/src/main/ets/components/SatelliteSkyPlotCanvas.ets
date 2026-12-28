import { SatelliteInfo } from '../model/SignalModels';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';

@Component
export struct SatelliteSkyPlotCanvas {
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

    const cx: number = w / 2;
    const cy: number = h / 2;
    const maxR: number = Math.min(w, h) / 2 - 20;
    if (maxR <= 10) {
      return;
    }

    // Concentric radar discs
    this.ctx.beginPath();
    this.ctx.fillStyle = FreshTheme.hexToRgba(palette.primary, this.darkMode ? 0.14 : 0.10);
    this.ctx.arc(cx, cy, maxR, 0, Math.PI * 2);
    this.ctx.fill();

    this.ctx.beginPath();
    this.ctx.fillStyle = palette.card;
    this.ctx.arc(cx, cy, maxR * 0.666, 0, Math.PI * 2);
    this.ctx.fill();

    this.ctx.beginPath();
    this.ctx.fillStyle = FreshTheme.hexToRgba(palette.primary, this.darkMode ? 0.18 : 0.12);
    this.ctx.arc(cx, cy, maxR * 0.333, 0, Math.PI * 2);
    this.ctx.fill();

    // Elevation circles (0°, 30°, 60°)
    this.ctx.beginPath();
    this.ctx.strokeStyle = palette.border;
    this.ctx.lineWidth = 1.4;
    this.ctx.arc(cx, cy, maxR, 0, Math.PI * 2);
    this.ctx.stroke();

    const innerRadii: number[] = [maxR * 0.666, maxR * 0.333];
    for (let i = 0; i < innerRadii.length; i++) {
      this.ctx.save();
      this.ctx.beginPath();
      this.ctx.setLineDash([4, 4]);
      this.ctx.strokeStyle = palette.border;
      this.ctx.lineWidth = 1;
      this.ctx.arc(cx, cy, innerRadii[i], 0, Math.PI * 2);
      this.ctx.stroke();
      this.ctx.restore();
    }

    // Azimuth spokes every 45°
    for (let deg = 0; deg < 360; deg += 45) {
      const rad: number = ((deg - 90) * Math.PI) / 180;
      const ex: number = cx + maxR * Math.cos(rad);
      const ey: number = cy + maxR * Math.sin(rad);
      this.ctx.beginPath();
      this.ctx.strokeStyle = palette.divider;
      this.ctx.lineWidth = deg % 90 === 0 ? 1.2 : 0.8;
      this.ctx.moveTo(cx, cy);
      this.ctx.lineTo(ex, ey);
      this.ctx.stroke();
    }

    // Cardinal compass labels
    this.ctx.font = 'bold 11vp sans-serif';
    this.ctx.textAlign = 'center';
    this.ctx.textBaseline = 'middle';
    this.ctx.fillStyle = palette.primary;
    this.ctx.fillText('N', cx, cy - maxR - 10);
    this.ctx.fillStyle = palette.textSecondary;
    this.ctx.fillText('S', cx, cy + maxR + 11);
    this.ctx.fillText('E', cx + maxR + 11, cy);
    this.ctx.fillText('W', cx - maxR - 11, cy);

    // Satellites
    this.ctx.font = 'bold 8.5vp sans-serif';
    this.ctx.textAlign = 'center';
    this.ctx.textBaseline = 'middle';

    for (let i = 0; i < this.satellites.length; i++) {
      const sat: SatelliteInfo = this.satellites[i];
      if (!Number.isFinite(sat.elevationDeg) || !Number.isFinite(sat.azimuthDeg)) {
        continue;
      }
      const elev: number = Math.max(0, Math.min(90, sat.elevationDeg));
      const r: number = maxR * ((90 - elev) / 90);
      const azRad: number = ((sat.azimuthDeg - 90) * Math.PI) / 180;
      const px: number = cx + r * Math.cos(azRad);
      const py: number = cy + r * Math.sin(azRad);
      const satColor: string = FreshTheme.constellationColor(palette, sat.constellation);

      const isLongSvid: boolean = sat.svid >= 100;
      const usedR: number = isLongSvid ? 9 : 7.5;
      const haloR: number = isLongSvid ? 13 : 11.5;
      const idleR: number = isLongSvid ? 8.5 : 7;

      if (sat.usedInFix) {
        this.ctx.beginPath();
        this.ctx.fillStyle = FreshTheme.hexToRgba(satColor, 0.26);
        this.ctx.arc(px, py, haloR, 0, Math.PI * 2);
        this.ctx.fill();

        this.ctx.beginPath();
        this.ctx.fillStyle = satColor;
        this.ctx.arc(px, py, usedR, 0, Math.PI * 2);
        this.ctx.fill();

        const dotInk: string = this.darkMode ? '#0B1517' : '#FFFFFF';
        this.ctx.beginPath();
        this.ctx.strokeStyle = dotInk;
        this.ctx.lineWidth = 1.2;
        this.ctx.arc(px, py, usedR, 0, Math.PI * 2);
        this.ctx.stroke();

        this.ctx.fillStyle = dotInk;
      } else {
        this.ctx.beginPath();
        this.ctx.fillStyle = palette.card;
        this.ctx.arc(px, py, idleR, 0, Math.PI * 2);
        this.ctx.fill();

        this.ctx.beginPath();
        this.ctx.strokeStyle = satColor;
        this.ctx.lineWidth = 1.8;
        this.ctx.arc(px, py, idleR, 0, Math.PI * 2);
        this.ctx.stroke();

        this.ctx.fillStyle = satColor;
      }

      this.ctx.fillText(sat.svid.toString(), px, py + 0.5);
    }
  }

  build() {
    Row() {
      Canvas(this.ctx)
        .width('100%')
        .constraintSize({ maxWidth: 260 })
        .aspectRatio(1)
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
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }
}
