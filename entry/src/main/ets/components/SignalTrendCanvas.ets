import { FreshPalette, FreshTheme } from '../theme/FreshTheme';

interface Point2D {
  x: number;
  y: number;
}

@Component
export struct SignalTrendCanvas {
  @Prop @Watch('onRedrawNeeded') values: number[] = [];
  @Prop @Watch('onRedrawNeeded') minValue: number = -125;
  @Prop @Watch('onRedrawNeeded') maxValue: number = -60;
  @Prop @Watch('onRedrawNeeded') gridLevels: number[] = [-65, -90, -115];
  @Prop @Watch('onRedrawNeeded') unit: string = 'dBm';
  @Prop @Watch('onRedrawNeeded') accentColor: string = '#0B7A70';
  @Prop @Watch('onRedrawNeeded') darkMode: boolean = false;
  @Prop @Watch('onRedrawNeeded') refreshIntervalSec: number = 2;
  @Prop @Watch('onVisibilityChanged') isVisible: boolean = true;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private isReady: boolean = false;
  private needsRedraw: boolean = false;

  private timeSpanSec(): number {
    const sec: number = Number.isFinite(this.refreshIntervalSec) ? Math.max(1, Math.min(10, this.refreshIntervalSec)) : 2;
    return Math.round(30 * sec);
  }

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

    const padL: number = 34;
    const padR: number = 12;
    const padT: number = 10;
    const padB: number = 10;
    const chartW: number = Math.max(1, w - padL - padR);
    const chartH: number = Math.max(1, h - padT - padB);
    const range: number = Math.max(1, this.maxValue - this.minValue);

    const yFor = (v: number): number => {
      const clamped: number = Math.max(this.minValue, Math.min(this.maxValue, v));
      const norm: number = (clamped - this.minValue) / range;
      return padT + chartH - norm * chartH;
    };

    // Dashed horizontal grid lines & Y-axis labels
    this.ctx.font = '10vp sans-serif';
    this.ctx.textAlign = 'right';
    this.ctx.textBaseline = 'middle';
    for (let i = 0; i < this.gridLevels.length; i++) {
      const lvl: number = this.gridLevels[i];
      if (!Number.isFinite(lvl)) {
        continue;
      }
      const y: number = yFor(lvl);

      this.ctx.save();
      this.ctx.beginPath();
      this.ctx.setLineDash([4, 4]);
      this.ctx.strokeStyle = palette.divider;
      this.ctx.lineWidth = 1;
      this.ctx.moveTo(padL, y);
      this.ctx.lineTo(w - padR, y);
      this.ctx.stroke();
      this.ctx.restore();

      this.ctx.fillStyle = palette.textMuted;
      const lbl: string = Number.isInteger(lvl) ? lvl.toString() : lvl.toFixed(1);
      this.ctx.fillText(lbl, padL - 6, y);
    }

    const finiteValues: number[] = [];
    for (let i = 0; i < this.values.length; i++) {
      if (Number.isFinite(this.values[i])) {
        finiteValues.push(this.values[i]);
      }
    }
    if (finiteValues.length === 0) {
      return;
    }

    const maxPoints: number = 30;
    const pts: number[] = finiteValues.length > maxPoints
      ? finiteValues.slice(finiteValues.length - maxPoints)
      : finiteValues;
    const stepX: number = chartW / Math.max(1, maxPoints - 1);
    const startX: number = padL + chartW - (pts.length - 1) * stepX;

    const coords: Point2D[] = [];
    for (let i = 0; i < pts.length; i++) {
      const px: number = Math.max(padL, Math.min(padL + chartW, startX + i * stepX));
      coords.push({ x: px, y: yFor(pts[i]) });
    }

    if (coords.length === 1) {
      const p: Point2D = coords[0];
      this.ctx.beginPath();
      this.ctx.fillStyle = FreshTheme.hexToRgba(this.accentColor, 0.22);
      this.ctx.arc(p.x, p.y, 7, 0, Math.PI * 2);
      this.ctx.fill();

      this.ctx.beginPath();
      this.ctx.fillStyle = this.accentColor;
      this.ctx.arc(p.x, p.y, 3.5, 0, Math.PI * 2);
      this.ctx.fill();
      return;
    }

    // Area fill gradient
    const grad: CanvasGradient = this.ctx.createLinearGradient(0, padT, 0, padT + chartH);
    grad.addColorStop(0, FreshTheme.hexToRgba(this.accentColor, this.darkMode ? 0.30 : 0.22));
    grad.addColorStop(1, FreshTheme.hexToRgba(this.accentColor, 0.01));

    this.ctx.beginPath();
    this.ctx.moveTo(coords[0].x, coords[0].y);
    for (let i = 0; i < coords.length - 1; i++) {
      const p0: Point2D = coords[i];
      const p1: Point2D = coords[i + 1];
      const mx: number = (p0.x + p1.x) / 2;
      this.ctx.bezierCurveTo(mx, p0.y, mx, p1.y, p1.x, p1.y);
    }
    this.ctx.lineTo(coords[coords.length - 1].x, padT + chartH);
    this.ctx.lineTo(coords[0].x, padT + chartH);
    this.ctx.closePath();
    this.ctx.fillStyle = grad;
    this.ctx.fill();

    // Smooth curve stroke
    this.ctx.beginPath();
    this.ctx.moveTo(coords[0].x, coords[0].y);
    for (let i = 0; i < coords.length - 1; i++) {
      const p0: Point2D = coords[i];
      const p1: Point2D = coords[i + 1];
      const mx: number = (p0.x + p1.x) / 2;
      this.ctx.bezierCurveTo(mx, p0.y, mx, p1.y, p1.x, p1.y);
    }
    this.ctx.strokeStyle = this.accentColor;
    this.ctx.lineWidth = 2.4;
    this.ctx.lineCap = 'round';
    this.ctx.lineJoin = 'round';
    this.ctx.stroke();

    // Current rightmost indicator dot
    const last: Point2D = coords[coords.length - 1];
    this.ctx.beginPath();
    this.ctx.fillStyle = FreshTheme.hexToRgba(this.accentColor, 0.22);
    this.ctx.arc(last.x, last.y, 7, 0, Math.PI * 2);
    this.ctx.fill();

    this.ctx.beginPath();
    this.ctx.fillStyle = palette.card;
    this.ctx.arc(last.x, last.y, 4.2, 0, Math.PI * 2);
    this.ctx.fill();

    this.ctx.beginPath();
    this.ctx.fillStyle = this.accentColor;
    this.ctx.arc(last.x, last.y, 2.8, 0, Math.PI * 2);
    this.ctx.fill();
  }

  build() {
    Column({ space: 4 }) {
      Canvas(this.ctx)
        .width('100%')
        .height(140)
        .onReady(() => {
          this.isReady = true;
          this.requestDraw();
        })
        .onAreaChange((oldArea: Area, newArea: Area) => {
          if (this.isReady && (oldArea.width !== newArea.width || oldArea.height !== newArea.height)) {
            this.requestDraw();
          }
        })

      Row() {
        Text(`${this.timeSpanSec()}s前`).fontSize(10).fontColor(FreshTheme.palette(this.darkMode).textMuted).maxLines(1)
        Blank()
        Text(`${Math.round((this.timeSpanSec() * 2) / 3)}s前`).fontSize(10).fontColor(FreshTheme.palette(this.darkMode).textMuted).maxLines(1)
        Blank()
        Text(`${Math.round(this.timeSpanSec() / 3)}s前`).fontSize(10).fontColor(FreshTheme.palette(this.darkMode).textMuted).maxLines(1)
        Blank()
        Text(`现在 (${this.unit})`).fontSize(10).fontColor(FreshTheme.palette(this.darkMode).textMuted).maxLines(1)
      }
      .width('100%')
      .padding({ left: 34, right: 8 })
    }
    .width('100%')
  }
}
