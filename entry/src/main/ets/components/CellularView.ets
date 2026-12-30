import {
  CellularMetricType,
  createEmptySimSlot,
  NeighborCellInfo,
  SignalQuality,
  SimSlotState
} from '../model/SignalModels';
import { SignalConverters } from '../utils/SignalConverters';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';
import { SignalTrendCanvas } from './SignalTrendCanvas';
import { FreshMetricTile, FreshSectionTitle, FreshSignalBars } from './FreshComponents';

@Component
struct SignalSelectorTile {
  @Prop label: string = '';
  @Prop valText: string = '-';
  @Prop unit: string = '';
  @Prop selected: boolean = false;
  @Prop quality: SignalQuality = SignalQuality.UNKNOWN;
  @Prop darkMode: boolean = false;
  onSelect: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Column({ space: 3 }) {
      Text(this.label)
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.selected ? this.palette().primary : this.palette().textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.valText)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.valText === '-' ? this.palette().textMuted : FreshTheme.qualityFg(this.palette(), this.quality))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.unit)
        .fontSize(10)
        .fontColor(this.palette().textMuted)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding({ top: 10, bottom: 10, left: 8, right: 8 })
    .borderRadius(14)
    .backgroundColor(this.selected ? this.palette().primarySoft : this.palette().subtleTile)
    .border({
      width: this.selected ? 1.5 : 0.8,
      color: this.selected ? this.palette().primary : this.palette().border
    })
    .scale({ x: 1, y: 1 })
    .opacity(1)
    .stateStyles({
      normal: {
        .scale({ x: 1, y: 1 })
        .opacity(1)
      },
      pressed: {
        .scale({ x: 0.96, y: 0.96 })
        .opacity(0.86)
      }
    })
    .animation({ duration: 150, curve: Curve.EaseOut })
    .onClick(() => {
      this.onSelect();
    })
  }
}

@Component
export struct CellularView {
  @Prop simSlots: SimSlotState[] = [];
  @Prop selectedSimSlot: number = 0;
  @Prop selectedMetric: CellularMetricType = CellularMetricType.RSRP;
  @Prop latitude: number | null = null;
  @Prop longitude: number | null = null;
  @Prop privacyMask: boolean = false;
  @Prop darkMode: boolean = false;
  @Prop hasLocationPermission: boolean = false;
  @Prop refreshIntervalSec: number = 2;
  @Prop isActive: boolean = true;
  @Prop isCompact: boolean = false;

  onSelectSlot: (idx: number) => void = () => {};
  onSelectMetric: (metric: CellularMetricType) => void = () => {};
  onShowMetricGuide: () => void = () => {};
  onExportText: () => void = () => {};
  onCopyReport: () => void = () => {};
  onRequestPermission: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  private currentSlot(): SimSlotState {
    if (this.selectedSimSlot >= 0 && this.selectedSimSlot < this.simSlots.length) {
      return this.simSlots[this.selectedSimSlot];
    }
    if (this.simSlots.length > 0) {
      return this.simSlots[0];
    }
    return createEmptySimSlot(0);
  }

  private chartSeries(): number[] {
    const slot: SimSlotState = this.currentSlot();
    const out: number[] = [];
    for (let i = 0; i < slot.history.length; i++) {
      const sample = slot.history[i];
      if (this.selectedMetric === CellularMetricType.RSRP && sample.rsrp !== null) {
        out.push(sample.rsrp);
      } else if (this.selectedMetric === CellularMetricType.RSRQ && sample.rsrq !== null) {
        out.push(sample.rsrq);
      } else if (this.selectedMetric === CellularMetricType.SINR && sample.sinr !== null) {
        out.push(sample.sinr);
      }
    }
    if (out.length > 30) {
      return out.slice(out.length - 30);
    }
    return out;
  }

  private formatSinr(val: number | null): string {
    return val !== null ? val.toFixed(1) : '-';
  }

  private trendSummaryText(): string {
    const stats = SignalConverters.summarizeSeries(this.chartSeries());
    if (stats === null) {
      return '';
    }
    const unit: string = this.selectedMetric === CellularMetricType.RSRP ? 'dBm' : 'dB';
    return `最低 ${stats.min.toFixed(1)}  ·  平均 ${stats.avg.toFixed(1)}  ·  最高 ${stats.max.toFixed(1)} ${unit}`;
  }

  private coordSummary(): string {
    if (this.longitude === null || this.latitude === null) {
      return '位置: 等待离线卫星定位';
    }
    return `位置: ${SignalConverters.maskCoordinate(this.longitude, this.privacyMask)}, ${SignalConverters.maskCoordinate(this.latitude, this.privacyMask)}`;
  }

  private brandBg(tag: string): string {
    if (this.darkMode) {
      return this.palette().primarySoft;
    }
    if (tag === '移动') return '#E0F2FE';
    if (tag === '联通') return '#FFF1F2';
    if (tag === '电信') return '#EFF6FF';
    if (tag === '广电') return '#ECFDF5';
    return this.palette().primarySoft;
  }

  private brandFg(tag: string): string {
    if (this.darkMode) {
      return this.palette().primary;
    }
    if (tag === '移动') return '#0369A1';
    if (tag === '联通') return '#BE123C';
    if (tag === '电信') return '#1D4ED8';
    if (tag === '广电') return '#047857';
    return this.palette().primary;
  }

  build() {
    Scroll() {
      Column() {
        Column({ space: 12 }) {
        // Permission banner if location not granted yet
        if (!this.hasLocationPermission) {
          Column({ space: 10 }) {
            Text('建议授予本地位置权限以启用完整信号检测')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().textPrimary)
            Text('鸿蒙系统读取周边 WiFi 列表与 GNSS 卫星星空图需要本地位置权限。本应用未声明网络权限，全程 100% 离线运行。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textSecondary)
            Button('立即授权')
              .width('100%')
              .constraintSize({ minHeight: 38 })
              .padding({ top: 8, bottom: 8 })
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette().onPrimary)
              .backgroundColor(this.palette().primary)
              .borderRadius(12)
              .onClick(() => {
                this.onRequestPermission();
              })
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(this.isCompact ? 12 : 16)
          .borderRadius(20)
          .backgroundColor(this.palette().card)
          .border({ width: 1, color: this.palette().border })
        }

        // Dual SIM Segmented Switcher (卡槽 1 / 卡槽 2)
        Row({ space: 6 }) {
          ForEach(this.simSlots, (slot: SimSlotState) => {
            Column({ space: 2 }) {
              Text(`卡槽 ${slot.slotIndex + 1}${slot.isDefaultData && slot.hasSim ? ' · 主卡' : ''}`)
                .fontSize(13)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.selectedSimSlot === slot.slotIndex ? this.palette().onPrimary : this.palette().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(slot.hasSim ? slot.carrierName : '未插卡')
                .fontSize(11)
                .fontColor(this.selectedSimSlot === slot.slotIndex ? this.palette().onPrimary : this.palette().textMuted)
                .opacity(this.selectedSimSlot === slot.slotIndex ? 0.9 : 1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Center)
            .layoutWeight(1)
            .padding({ top: 9, bottom: 9, left: 10, right: 10 })
            .borderRadius(13)
            .backgroundColor(this.selectedSimSlot === slot.slotIndex ? this.palette().primary : Color.Transparent)
            .scale({ x: 1, y: 1 })
            .opacity(1)
            .stateStyles({
              normal: {
                .scale({ x: 1, y: 1 })
                .opacity(1)
              },
              pressed: {
                .scale({ x: 0.96, y: 0.96 })
                .opacity(0.84)
              }
            })
            .animation({ duration: 150, curve: Curve.EaseOut })
            .onClick(() => {
              this.onSelectSlot(slot.slotIndex);
            })
          }, (slot: SimSlotState) => `sim_${slot.slotIndex}_${slot.hasSim}_${slot.isDefaultData}_${slot.carrierName}_${this.selectedSimSlot === slot.slotIndex}_${this.darkMode}`)
        }
        .width('100%')
        .padding(4)
        .borderRadius(17)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Operator Hero Card
        Column({ space: 14 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({ title: '网络运营商', subtitle: '', darkMode: this.darkMode })
              .layoutWeight(1)
            if (this.currentSlot().hasSim) {
              Row({ space: 5 }) {
                Column()
                  .width(6)
                  .height(6)
                  .borderRadius(3)
                  .backgroundColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
                Text(SignalConverters.qualityLabel(SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
                  .maxLines(1)
              }
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Row({ space: 12 }) {
            // Carrier badge
            Column() {
              Text(this.currentSlot().hasSim
                ? SignalConverters.carrierBrandTag(this.currentSlot().carrierName, this.currentSlot().mnc, this.currentSlot().mcc)
                : '空')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.brandFg(SignalConverters.carrierBrandTag(this.currentSlot().carrierName, this.currentSlot().mnc, this.currentSlot().mcc)))
                .maxLines(1)
            }
            .constraintSize({ minWidth: 48, minHeight: 48 })
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .borderRadius(16)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.brandBg(SignalConverters.carrierBrandTag(this.currentSlot().carrierName, this.currentSlot().mnc, this.currentSlot().mcc)))

            Column({ space: 4 }) {
              Row({ space: 6 }) {
                Text(this.currentSlot().hasSim ? this.currentSlot().carrierName : `卡槽 ${this.currentSlot().slotIndex + 1} 未插卡`)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .flexShrink(1)
                if (this.currentSlot().isRoaming) {
                  Text('漫游')
                    .fontSize(10)
                    .fontColor(this.palette().fair)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor(this.palette().fairBg)
                    .maxLines(1)
                    .flexShrink(0)
                }
              }
              Text(
                `MCC ${SignalConverters.maskIfPrivate(this.currentSlot().mcc, this.privacyMask, 1)}  ·  ` +
                `MNC ${SignalConverters.maskIfPrivate(this.currentSlot().mnc, this.privacyMask, 1)}  ·  ` +
                `${this.currentSlot().regStateLabel}`
              )
                .fontSize(12)
                .fontColor(this.palette().textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            if (this.currentSlot().hasSim) {
              Column({ space: 4 }) {
                FreshSignalBars({
                  bars: SignalConverters.rsrpToBars(this.currentSlot().servingCell.rsrp, this.currentSlot().servingCell.signalLevel),
                  activeColor: FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)),
                  darkMode: this.darkMode
                })
                Text(this.currentSlot().servingCell.rsrp !== null ? `${this.currentSlot().servingCell.rsrp} dBm` : '--')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
                  .maxLines(1)
              }
              .alignItems(HorizontalAlign.End)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Serving Cell Card
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({ title: '服务小区', subtitle: this.coordSummary(), darkMode: this.darkMode })
              .layoutWeight(1)
            if (this.currentSlot().servingCell.band !== '-') {
              Text(this.currentSlot().servingCell.band)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
                .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                .borderRadius(10)
                .backgroundColor(this.palette().primarySoft)
                .maxLines(1)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '数据网',
              value: this.currentSlot().servingCell.dataNetworkType,
              highlight: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '小区类型',
              value: this.currentSlot().servingCell.cellType,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '频段',
              value: this.currentSlot().servingCell.band,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '频点 (ARFCN)',
              value: this.currentSlot().servingCell.arfcn !== null ? `${this.currentSlot().servingCell.arfcn}` : '-',
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: 'PCI',
              value: this.currentSlot().servingCell.pci !== null ? `${this.currentSlot().servingCell.pci}` : '-',
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '带宽',
              value: this.currentSlot().servingCell.bandwidthMhz,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          Row({ space: 8 }) {
            FreshMetricTile({
              label: 'TAC / LAC',
              value: SignalConverters.maskIfPrivate(
                this.currentSlot().servingCell.tac !== null ? `${this.currentSlot().servingCell.tac}` : '-',
                this.privacyMask
              ),
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: 'CI / 小区ID',
              value: SignalConverters.maskIfPrivate(this.currentSlot().servingCell.ci, this.privacyMask),
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '组网 / CA',
              value: this.currentSlot().servingCell.isCaActive
                ? (this.currentSlot().servingCell.nsaStatus !== '-'
                  ? `${this.currentSlot().servingCell.nsaStatus} · CA`
                  : 'CA')
                : this.currentSlot().servingCell.nsaStatus,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          if (this.currentSlot().servingCell.apiRestrictedHint) {
            Text('提示：鸿蒙系统开放接口保护底层基站 PCI / 频点 / 邻小区标识，已通过官方公共接口持续监测运营商、制式与实时 dBm 信号强度。')
              .fontSize(11)
              .lineHeight(16)
              .fontColor(this.palette().fair)
              .width('100%')
              .padding({ left: 12, right: 12, top: 9, bottom: 9 })
              .borderRadius(12)
              .backgroundColor(this.palette().fairBg)
          }
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Signal Trend Chart Card
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({
              title: '信号强度',
              subtitle: `点击下方指标卡片切换最近 ${this.refreshIntervalSec * 30} 秒曲线`,
              darkMode: this.darkMode
            })
              .layoutWeight(1)
            Row() {
              Text('指标说明')
                .fontSize(11.5)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette().primary)
                .maxLines(1)
            }
            .constraintSize({ minHeight: 32 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 11, right: 11, top: 4, bottom: 4 })
            .borderRadius(50)
            .backgroundColor(this.palette().primarySoft)
            .scale({ x: 1, y: 1 })
            .opacity(1)
            .stateStyles({
              normal: {
                .scale({ x: 1, y: 1 })
                .opacity(1)
              },
              pressed: {
                .scale({ x: 0.94, y: 0.94 })
                .opacity(0.82)
              }
            })
            .animation({ duration: 140, curve: Curve.EaseOut })
            .onClick(() => {
              this.onShowMetricGuide();
            })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Row({ space: 8 }) {
            SignalSelectorTile({
              label: 'RSRP',
              valText: this.currentSlot().servingCell.rsrp !== null ? `${this.currentSlot().servingCell.rsrp}` : '-',
              unit: 'dBm',
              selected: this.selectedMetric === CellularMetricType.RSRP,
              quality: SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp),
              darkMode: this.darkMode,
              onSelect: () => {
                this.onSelectMetric(CellularMetricType.RSRP);
              }
            }).layoutWeight(1)

            SignalSelectorTile({
              label: 'RSRQ',
              valText: this.currentSlot().servingCell.rsrq !== null ? `${this.currentSlot().servingCell.rsrq}` : '-',
              unit: 'dB',
              selected: this.selectedMetric === CellularMetricType.RSRQ,
              quality: SignalConverters.gradeRsrq(this.currentSlot().servingCell.rsrq),
              darkMode: this.darkMode,
              onSelect: () => {
                this.onSelectMetric(CellularMetricType.RSRQ);
              }
            }).layoutWeight(1)

            SignalSelectorTile({
              label: 'SINR',
              valText: this.formatSinr(this.currentSlot().servingCell.sinr),
              unit: 'dB',
              selected: this.selectedMetric === CellularMetricType.SINR,
              quality: SignalConverters.gradeSinr(this.currentSlot().servingCell.sinr),
              darkMode: this.darkMode,
              onSelect: () => {
                this.onSelectMetric(CellularMetricType.SINR);
              }
            }).layoutWeight(1)
          }
          .width('100%')

          SignalTrendCanvas({
            values: this.chartSeries(),
            minValue: this.selectedMetric === CellularMetricType.RSRP ? -125 : (this.selectedMetric === CellularMetricType.RSRQ ? -22 : -10),
            maxValue: this.selectedMetric === CellularMetricType.RSRP ? -60 : (this.selectedMetric === CellularMetricType.RSRQ ? -2 : 30),
            gridLevels: this.selectedMetric === CellularMetricType.RSRP ? [-65, -90, -115] : (this.selectedMetric === CellularMetricType.RSRQ ? [-5, -12, -19] : [25, 10, -5]),
            unit: this.selectedMetric === CellularMetricType.RSRP ? 'dBm' : 'dB',
            accentColor: this.selectedMetric === CellularMetricType.RSRP ? this.palette().primary : (this.selectedMetric === CellularMetricType.RSRQ ? this.palette().secondary : this.palette().excellent),
            darkMode: this.darkMode,
            refreshIntervalSec: this.refreshIntervalSec,
            isVisible: this.isActive
          })

          if (this.trendSummaryText().length > 0) {
            Text(this.trendSummaryText())
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette().textSecondary)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ left: 10, right: 10, top: 6, bottom: 6 })
              .borderRadius(10)
              .backgroundColor(this.palette().subtleTile)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Neighbor Cells Card
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({ title: '邻小区', subtitle: '', darkMode: this.darkMode })
              .layoutWeight(1)
            Text(`共 ${this.currentSlot().neighborCells.length} 个`)
              .fontSize(11)
              .fontColor(this.palette().textSecondary)
              .padding({ left: 10, right: 10, top: 3, bottom: 3 })
              .borderRadius(50)
              .backgroundColor(this.palette().subtleTile)
              .border({ width: 0.8, color: this.palette().border })
              .maxLines(1)
              .flexShrink(0)
          }
          .width('100%')

          if (this.currentSlot().neighborCells.length === 0) {
            Text('当前无公开邻小区列表数据')
              .fontSize(12)
              .fontColor(this.palette().textMuted)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 18, bottom: 18 })
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
          } else {
            Row() {
              Text('BAND').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.05).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('频点').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.25).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('PCI').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.9).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('RSSI').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.95).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('RSRP').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.15).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('RSRQ').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.95).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({ left: this.isCompact ? 4 : 8, right: this.isCompact ? 4 : 8, top: 7, bottom: 7 })
            .borderRadius(10)
            .backgroundColor(this.palette().subtleTile)

            ForEach(this.currentSlot().neighborCells, (nc: NeighborCellInfo, idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider().strokeWidth(0.6).color(this.palette().divider)
                }

                Row() {
                  Text(nc.band).fontSize(this.isCompact ? 11 : 12).fontWeight(FontWeight.Bold).fontColor(this.palette().primary).layoutWeight(1.05).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(nc.arfcn !== null ? `${nc.arfcn}` : '-').fontSize(this.isCompact ? 11 : 12).fontColor(this.palette().textPrimary).layoutWeight(1.25).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(nc.pci !== null ? `${nc.pci}` : '-').fontSize(this.isCompact ? 11 : 12).fontColor(this.palette().textPrimary).layoutWeight(0.9).textAlign(TextAlign.Center).maxLines(1)
                  Text(nc.rssi !== null ? `${nc.rssi}` : '-').fontSize(this.isCompact ? 11 : 12).fontColor(this.palette().textPrimary).layoutWeight(0.95).textAlign(TextAlign.Center).maxLines(1)
                  Row() {
                    Text(nc.rsrp !== null ? `${nc.rsrp}` : '-')
                      .fontSize(this.isCompact ? 11 : 12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(nc.rsrp)))
                      .padding({ left: 4, right: 4, top: 2, bottom: 2 })
                      .borderRadius(6)
                      .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeRsrp(nc.rsrp)))
                      .maxLines(1)
                  }
                  .layoutWeight(1.15)
                  .justifyContent(FlexAlign.Center)

                  Text(nc.rsrq !== null ? `${nc.rsrq}` : '-').fontSize(this.isCompact ? 11 : 12).fontColor(this.palette().textPrimary).layoutWeight(0.95).textAlign(TextAlign.Center).maxLines(1)
                }
                .width('100%')
                .padding({ left: this.isCompact ? 4 : 8, right: this.isCompact ? 4 : 8, top: 8, bottom: 8 })
              }
            }, (nc: NeighborCellInfo, idx: number) => `nc_${idx}_${nc.band}_${nc.arfcn}_${nc.pci}_${nc.rsrp}_${nc.rsrq}_${nc.rssi}_${this.darkMode}`)
          }
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Offline Export Bar
        Row({ space: 10 }) {
          Button('当前状态导出（离线文本）')
            .layoutWeight(1)
            .constraintSize({ minHeight: 46 })
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().onPrimary)
            .backgroundColor(this.palette().primary)
            .borderRadius(16)
            .onClick(() => {
              this.onExportText();
            })

          Button('复制')
            .constraintSize({ minWidth: 76, minHeight: 46 })
            .padding({ left: 12, right: 12, top: 10, bottom: 10 })
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette().primary)
            .backgroundColor(this.palette().card)
            .border({ width: 1, color: this.palette().border })
            .borderRadius(16)
            .onClick(() => {
              this.onCopyReport();
            })
        }
        .width('100%')
        .margin({ bottom: 12 })
      }
      .width('100%')
      .constraintSize({ maxWidth: 640 })
      .padding({ left: this.isCompact ? 12 : 16, right: this.isCompact ? 12 : 16, top: 12, bottom: 12 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)
    }
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .width('100%')
    .height('100%')
  }
}
