import {
  CellularMetricType,
  NeighborCellInfo,
  SignalQuality,
  SimSlotState
} from '../model/SignalModels';
import { SignalConverters } from '../utils/SignalConverters';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';
import { SignalTrendCanvas } from './SignalTrendCanvas';

@Component
export struct CellularView {
  @Prop simSlots: SimSlotState[] = [];
  @Prop selectedSimSlot: number = 0;
  @Prop selectedMetric: CellularMetricType = CellularMetricType.RSRP;
  @Prop latitude: number | null = null;
  @Prop longitude: number | null = null;
  @Prop privacyMask: boolean = false;
  @Prop darkMode: boolean = false;
  @Prop demoMode: boolean = false;
  @Prop hasLocationPermission: boolean = false;

  onSelectSlot: (idx: number) => void = () => {};
  onSelectMetric: (metric: CellularMetricType) => void = () => {};
  onShowMetricGuide: () => void = () => {};
  onExportText: () => void = () => {};
  onCopyReport: () => void = () => {};
  onRequestPermission: () => void = () => {};
  onEnableDemoMode: () => void = () => {};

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
    return {
      slotIndex: 0,
      hasSim: false,
      carrierName: '未插卡',
      mcc: '-',
      mnc: '-',
      countryIso: '-',
      isRoaming: false,
      isDefaultData: false,
      regStateLabel: '未注册',
      servingCell: {
        dataNetworkType: '-',
        cellType: '-',
        band: '-',
        arfcn: null,
        pci: null,
        tac: null,
        ci: '-',
        enbId: '-',
        bandwidthMhz: '-',
        rsrp: null,
        rsrq: null,
        sinr: null,
        signalLevel: 0,
        nsaStatus: '-',
        isCaActive: false,
        apiRestrictedHint: false
      },
      neighborCells: [],
      history: []
    };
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
    return out;
  }

  private formatSinr(val: number | null): string {
    return val !== null ? val.toFixed(1) : '-';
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
    if (tag === '移动') return '#0284C7';
    if (tag === '联通') return '#E11D48';
    if (tag === '电信') return '#2563EB';
    if (tag === '广电') return '#059669';
    return this.palette().primary;
  }

  @Builder
  private SectionTitle(title: string, subtitle: string = '') {
    Row({ space: 8 }) {
      Column()
        .width(4)
        .height(16)
        .borderRadius(4)
        .backgroundColor(this.palette().primary)

      Column({ space: 2 }) {
        Text(title)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().textPrimary)
        if (subtitle.length > 0) {
          Text(subtitle)
            .fontSize(11)
            .fontColor(this.palette().textMuted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private MetricTileBox(label: string, value: string, highlight: boolean = false) {
    Column({ space: 4 }) {
      Text(label)
        .fontSize(11)
        .fontColor(this.palette().textMuted)
        .maxLines(1)
      Text(value)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(highlight ? this.palette().primary : this.palette().textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .borderRadius(14)
    .backgroundColor(this.palette().subtleTile)
    .border({ width: 0.8, color: this.palette().divider })
  }

  @Builder
  private SignalSelectorCard(metric: CellularMetricType, label: string, valText: string, unit: string, quality: SignalQuality) {
    Column({ space: 3 }) {
      Text(label)
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.selectedMetric === metric ? this.palette().primary : this.palette().textSecondary)
      Text(valText)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(valText === '-' ? this.palette().textMuted : FreshTheme.qualityFg(this.palette(), quality))
      Text(unit)
        .fontSize(10)
        .fontColor(this.palette().textMuted)
    }
    .layoutWeight(1)
    .padding({ top: 10, bottom: 10, left: 8, right: 8 })
    .borderRadius(14)
    .backgroundColor(this.selectedMetric === metric ? this.palette().primarySoft : this.palette().subtleTile)
    .border({
      width: this.selectedMetric === metric ? 1.5 : 0.8,
      color: this.selectedMetric === metric ? this.palette().primary : this.palette().border
    })
    .onClick(() => {
      this.onSelectMetric(metric);
    })
  }

  @Builder
  private SignalBars(bars: number, activeColor: string) {
    Row({ space: 2.5 }) {
      Column().width(4).height(6).borderRadius(2).backgroundColor(bars >= 1 ? activeColor : this.palette().border)
      Column().width(4).height(10).borderRadius(2).backgroundColor(bars >= 2 ? activeColor : this.palette().border)
      Column().width(4).height(14).borderRadius(2).backgroundColor(bars >= 3 ? activeColor : this.palette().border)
      Column().width(4).height(18).borderRadius(2).backgroundColor(bars >= 4 ? activeColor : this.palette().border)
    }
    .alignItems(VerticalAlign.Bottom)
    .height(18)
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        // Permission banner if real mode & location not granted yet
        if (!this.demoMode && !this.hasLocationPermission) {
          Column({ space: 10 }) {
            Text('建议授予本地位置权限以启用完整信号检测')
              .fontSize(14)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().textPrimary)
            Text('鸿蒙系统读取周边 WiFi 列表与 GNSS 卫星星空图需要本地位置权限。本应用未声明网络权限，全程 100% 离线运行。')
              .fontSize(12)
              .lineHeight(18)
              .fontColor(this.palette().textSecondary)
            Row({ space: 10 }) {
              Button('立即授权')
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.palette().onPrimary)
                .backgroundColor(this.palette().primary)
                .borderRadius(12)
                .onClick(() => {
                  this.onRequestPermission();
                })
              Button('体验演示数据')
                .layoutWeight(1)
                .height(38)
                .fontSize(13)
                .fontColor(this.palette().textPrimary)
                .backgroundColor(this.palette().subtleTile)
                .border({ width: 1, color: this.palette().border })
                .borderRadius(12)
                .onClick(() => {
                  this.onEnableDemoMode();
                })
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding(16)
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
            .onClick(() => {
              this.onSelectSlot(slot.slotIndex);
            })
          }, (slot: SimSlotState) => `sim_${slot.slotIndex}`)
        }
        .width('100%')
        .padding(4)
        .borderRadius(17)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Operator Hero Card
        Column({ space: 14 }) {
          Row() {
            this.SectionTitle('网络运营商')
            Blank()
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
              }
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
            }
          }
          .width('100%')

          Row({ space: 12 }) {
            // Carrier badge
            Column() {
              Text(this.currentSlot().hasSim
                ? SignalConverters.carrierBrandTag(this.currentSlot().carrierName, this.currentSlot().mnc)
                : '空')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.brandFg(SignalConverters.carrierBrandTag(this.currentSlot().carrierName, this.currentSlot().mnc)))
            }
            .width(48)
            .height(48)
            .borderRadius(16)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.brandBg(SignalConverters.carrierBrandTag(this.currentSlot().carrierName, this.currentSlot().mnc)))

            Column({ space: 4 }) {
              Row({ space: 6 }) {
                Text(this.currentSlot().hasSim ? this.currentSlot().carrierName : `卡槽 ${this.currentSlot().slotIndex + 1} 未插卡`)
                  .fontSize(17)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().textPrimary)
                  .maxLines(1)
                if (this.currentSlot().isRoaming) {
                  Text('漫游')
                    .fontSize(10)
                    .fontColor(this.palette().fair)
                    .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                    .borderRadius(6)
                    .backgroundColor(this.palette().fairBg)
                }
              }
              Text(
                `MCC ${SignalConverters.maskIfPrivate(this.currentSlot().mcc, this.privacyMask, 1)}  ·  ` +
                `MNC ${SignalConverters.maskIfPrivate(this.currentSlot().mnc, this.privacyMask, 1)}  ·  ` +
                `${this.currentSlot().regStateLabel}`
              )
                .fontSize(12)
                .fontColor(this.palette().textSecondary)
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            if (this.currentSlot().hasSim) {
              Column({ space: 4 }) {
                this.SignalBars(
                  SignalConverters.rsrpToBars(this.currentSlot().servingCell.rsrp, this.currentSlot().servingCell.signalLevel),
                  FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp))
                )
                Text(this.currentSlot().servingCell.rsrp !== null ? `${this.currentSlot().servingCell.rsrp} dBm` : '--')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)))
              }
              .alignItems(HorizontalAlign.End)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .width('100%')
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Serving Cell Card
        Column({ space: 10 }) {
          Row() {
            this.SectionTitle('服务小区', this.coordSummary())
            Blank()
            if (this.currentSlot().servingCell.band !== '-') {
              Text(this.currentSlot().servingCell.band)
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
                .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                .borderRadius(10)
                .backgroundColor(this.palette().primarySoft)
            }
          }
          .width('100%')

          Row({ space: 8 }) {
            this.MetricTileBox('数据网', this.currentSlot().servingCell.dataNetworkType, true)
            this.MetricTileBox('小区类型', this.currentSlot().servingCell.cellType)
            this.MetricTileBox('频段', this.currentSlot().servingCell.band)
          }
          .width('100%')

          Row({ space: 8 }) {
            this.MetricTileBox('频点 (ARFCN)', this.currentSlot().servingCell.arfcn !== null ? `${this.currentSlot().servingCell.arfcn}` : '-')
            this.MetricTileBox('PCI', this.currentSlot().servingCell.pci !== null ? `${this.currentSlot().servingCell.pci}` : '-')
            this.MetricTileBox('带宽', this.currentSlot().servingCell.bandwidthMhz)
          }
          .width('100%')

          Row({ space: 8 }) {
            this.MetricTileBox(
              'TAC / LAC',
              SignalConverters.maskIfPrivate(this.currentSlot().servingCell.tac !== null ? `${this.currentSlot().servingCell.tac}` : '-', this.privacyMask)
            )
            this.MetricTileBox(
              'CI / 小区ID',
              SignalConverters.maskIfPrivate(this.currentSlot().servingCell.ci, this.privacyMask)
            )
            this.MetricTileBox(
              '组网 / CA',
              this.currentSlot().servingCell.isCaActive ? `${this.currentSlot().servingCell.nsaStatus} · CA` : this.currentSlot().servingCell.nsaStatus
            )
          }
          .width('100%')

          if (this.currentSlot().servingCell.apiRestrictedHint) {
            Text('提示：鸿蒙系统开放接口保护底层基站 PCI / 频点 / 邻小区标识，已通过官方公共接口持续监测运营商、制式与实时 dBm 信号强度（可在设置中切换演示模式预览完整字段）。')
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
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Signal Trend Chart Card
        Column({ space: 12 }) {
          Row() {
            this.SectionTitle('信号强度', '点击下方指标卡片切换 60 秒实时曲线')
            Blank()
            Text('指标说明')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.palette().primary)
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(this.palette().primarySoft)
              .onClick(() => {
                this.onShowMetricGuide();
              })
          }
          .width('100%')

          Row({ space: 8 }) {
            this.SignalSelectorCard(
              CellularMetricType.RSRP,
              'RSRP',
              this.currentSlot().servingCell.rsrp !== null ? `${this.currentSlot().servingCell.rsrp}` : '-',
              'dBm',
              SignalConverters.gradeRsrp(this.currentSlot().servingCell.rsrp)
            )
            this.SignalSelectorCard(
              CellularMetricType.RSRQ,
              'RSRQ',
              this.currentSlot().servingCell.rsrq !== null ? `${this.currentSlot().servingCell.rsrq}` : '-',
              'dB',
              SignalConverters.gradeRsrq(this.currentSlot().servingCell.rsrq)
            )
            this.SignalSelectorCard(
              CellularMetricType.SINR,
              'SINR',
              this.formatSinr(this.currentSlot().servingCell.sinr),
              'dB',
              SignalConverters.gradeSinr(this.currentSlot().servingCell.sinr)
            )
          }
          .width('100%')

          SignalTrendCanvas({
            values: this.chartSeries(),
            minValue: this.selectedMetric === CellularMetricType.RSRP ? -125 : (this.selectedMetric === CellularMetricType.RSRQ ? -22 : -10),
            maxValue: this.selectedMetric === CellularMetricType.RSRP ? -60 : (this.selectedMetric === CellularMetricType.RSRQ ? -2 : 30),
            gridLevels: this.selectedMetric === CellularMetricType.RSRP ? [-65, -90, -115] : (this.selectedMetric === CellularMetricType.RSRQ ? [-5, -12, -19] : [25, 10, -5]),
            unit: this.selectedMetric === CellularMetricType.RSRP ? 'dBm' : 'dB',
            accentColor: this.selectedMetric === CellularMetricType.RSRP ? this.palette().primary : (this.selectedMetric === CellularMetricType.RSRQ ? this.palette().secondary : this.palette().excellent),
            darkMode: this.darkMode
          })
        }
        .width('100%')
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Neighbor Cells Card
        Column({ space: 10 }) {
          Row() {
            this.SectionTitle('邻小区')
            Blank()
            Text(`共 ${this.currentSlot().neighborCells.length} 个`)
              .fontSize(11)
              .fontColor(this.palette().textSecondary)
              .padding({ left: 10, right: 10, top: 3, bottom: 3 })
              .borderRadius(50)
              .backgroundColor(this.palette().subtleTile)
              .border({ width: 0.8, color: this.palette().border })
          }
          .width('100%')

          if (this.currentSlot().neighborCells.length === 0) {
            Text('当前无公开邻小区列表数据（开启设置中的演示模式可查看效果）')
              .fontSize(12)
              .fontColor(this.palette().textMuted)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 18, bottom: 18 })
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
          } else {
            Row() {
              Text('BAND').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.05)
              Text('频点').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.25).textAlign(TextAlign.Center)
              Text('PCI').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.9).textAlign(TextAlign.Center)
              Text('RSSI').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.95).textAlign(TextAlign.Center)
              Text('RSRP').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.15).textAlign(TextAlign.Center)
              Text('RSRQ').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.95).textAlign(TextAlign.Center)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 7, bottom: 7 })
            .borderRadius(10)
            .backgroundColor(this.palette().subtleTile)

            ForEach(this.currentSlot().neighborCells, (nc: NeighborCellInfo, idx: number) => {
              Column() {
                Row() {
                  Text(nc.band).fontSize(12).fontWeight(FontWeight.Bold).fontColor(this.palette().primary).layoutWeight(1.05)
                  Text(nc.arfcn !== null ? `${nc.arfcn}` : '-').fontSize(12).fontColor(this.palette().textPrimary).layoutWeight(1.25).textAlign(TextAlign.Center)
                  Text(nc.pci !== null ? `${nc.pci}` : '-').fontSize(12).fontColor(this.palette().textPrimary).layoutWeight(0.9).textAlign(TextAlign.Center)
                  Text(nc.rssi !== null ? `${nc.rssi}` : '-').fontSize(12).fontColor(this.palette().textPrimary).layoutWeight(0.95).textAlign(TextAlign.Center)
                  Row() {
                    Text(nc.rsrp !== null ? `${nc.rsrp}` : '-')
                      .fontSize(12)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeRsrp(nc.rsrp)))
                      .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                      .borderRadius(6)
                      .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeRsrp(nc.rsrp)))
                  }
                  .layoutWeight(1.15)
                  .justifyContent(FlexAlign.Center)

                  Text(nc.rsrq !== null ? `${nc.rsrq}` : '-').fontSize(12).fontColor(this.palette().textPrimary).layoutWeight(0.95).textAlign(TextAlign.Center)
                }
                .width('100%')
                .padding({ left: 8, right: 8, top: 8, bottom: 8 })

                if (idx < this.currentSlot().neighborCells.length - 1) {
                  Divider().strokeWidth(0.6).color(this.palette().divider)
                }
              }
            }, (nc: NeighborCellInfo, idx: number) => `nc_${idx}_${nc.band}_${nc.pci}`)
          }
        }
        .width('100%')
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Offline Export Bar (matching Screenshot 4 bottom export button)
        Row({ space: 10 }) {
          Button('当前状态导出（离线文本）')
            .layoutWeight(1)
            .height(46)
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().onPrimary)
            .backgroundColor(this.palette().primary)
            .borderRadius(16)
            .onClick(() => {
              this.onExportText();
            })

          Button('复制')
            .width(76)
            .height(46)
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
      .padding({ left: 16, right: 16, top: 12, bottom: 12 })
    }
    .scrollBar(BarState.Off)
    .width('100%')
    .height('100%')
  }
}
