import {
  createEmptyLocationState,
  GnssConstellation,
  LocationChartMode,
  LocationTabState,
  SatelliteInfo
} from '../model/SignalModels';
import { SignalConverters } from '../utils/SignalConverters';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';
import { SatelliteSkyPlotCanvas } from './SatelliteSkyPlotCanvas';
import { SatelliteBarChartCanvas } from './SatelliteBarChartCanvas';
import { FreshMetricTile, FreshSectionTitle } from './FreshComponents';

interface ConstellationSummary {
  constellation: GnssConstellation;
  used: number;
  total: number;
}

@Component
export struct LocationView {
  @Prop location: LocationTabState = createEmptyLocationState();
  @Prop usedOnlyFilter: boolean = false;
  @Prop chartMode: LocationChartMode = LocationChartMode.SKYPLOT;
  @Prop privacyMask: boolean = false;
  @Prop darkMode: boolean = false;
  @Prop hasLocationPermission: boolean = false;
  @Prop isActive: boolean = true;
  @Prop isCompact: boolean = false;

  onToggleUsedOnly: (usedOnly: boolean) => void = () => {};
  onSelectChartMode: (mode: LocationChartMode) => void = () => {};
  onOpenNmea: () => void = () => {};
  onCopyCoordinates: () => void = () => {};
  onRequestPermission: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  private usedCount(): number {
    let c: number = 0;
    for (let i = 0; i < this.location.satellites.length; i++) {
      if (this.location.satellites[i].usedInFix) {
        c++;
      }
    }
    return c;
  }

  private displayedSatellites(): SatelliteInfo[] {
    if (!this.usedOnlyFilter) {
      return this.location.satellites;
    }
    const list: SatelliteInfo[] = [];
    for (let i = 0; i < this.location.satellites.length; i++) {
      if (this.location.satellites[i].usedInFix) {
        list.push(this.location.satellites[i]);
      }
    }
    return list;
  }

  private constellationSummaries(): ConstellationSummary[] {
    const order: GnssConstellation[] = [
      GnssConstellation.GPS,
      GnssConstellation.BEIDOU,
      GnssConstellation.GLONASS,
      GnssConstellation.GALILEO,
      GnssConstellation.QZSS
    ];
    const result: ConstellationSummary[] = [];
    for (let k = 0; k < order.length; k++) {
      const c: GnssConstellation = order[k];
      let used: number = 0;
      let total: number = 0;
      for (let i = 0; i < this.location.satellites.length; i++) {
        if (this.location.satellites[i].constellation === c) {
          total++;
          if (this.location.satellites[i].usedInFix) {
            used++;
          }
        }
      }
      result.push({ constellation: c, used: used, total: total });
    }
    const extraOrder: GnssConstellation[] = [GnssConstellation.SBAS, GnssConstellation.OTHER];
    for (let k = 0; k < extraOrder.length; k++) {
      const c: GnssConstellation = extraOrder[k];
      let used: number = 0;
      let total: number = 0;
      for (let i = 0; i < this.location.satellites.length; i++) {
        if (this.location.satellites[i].constellation === c) {
          total++;
          if (this.location.satellites[i].usedInFix) {
            used++;
          }
        }
      }
      if (total > 0) {
        result.push({ constellation: c, used: used, total: total });
      }
    }
    return result;
  }

  private snrColor(cn0: number): string {
    if (cn0 >= 35) return this.palette().excellent;
    if (cn0 >= 25) return this.palette().good;
    if (cn0 > 0) return this.palette().fair;
    return this.palette().textMuted;
  }

  build() {
    Scroll() {
      Column() {
        Column({ space: 12 }) {
        if (!this.hasLocationPermission) {
          Row({ space: 10 }) {
            Text('授予精确定位权限以接收离线 GNSS 卫星与 NMEA 原始报文')
              .fontSize(12)
              .fontColor(this.palette().primary)
              .layoutWeight(1)
            Row() {
              Text('去授权')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().onPrimary)
                .maxLines(1)
            }
            .constraintSize({ minHeight: 32 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 12, right: 12, top: 4, bottom: 4 })
            .borderRadius(50)
            .backgroundColor(this.palette().primary)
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
              this.onRequestPermission();
            })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .borderRadius(16)
          .backgroundColor(this.palette().primarySoft)
        }

        // Location Data Card
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({
              title: '定位数据',
              subtitle: this.location.fixTimestampMs !== null
                ? `最近更新 ${SignalConverters.formatTimeHms(this.location.fixTimestampMs)} · 离线卫星定位`
                : '离线 GNSS 卫星直连（无需联网）',
              darkMode: this.darkMode
            })
              .layoutWeight(1)
            Row({ space: 6 }) {
              Text(this.location.coordinateType)
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
                .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                .borderRadius(8)
                .backgroundColor(this.palette().primarySoft)
                .maxLines(1)
                .flexShrink(0)

              if (this.location.latitude !== null && this.location.longitude !== null) {
                Row() {
                  Text('复制')
                    .fontSize(11.5)
                    .fontColor(this.palette().textSecondary)
                    .maxLines(1)
                }
                .constraintSize({ minHeight: 32 })
                .justifyContent(FlexAlign.Center)
                .alignItems(VerticalAlign.Center)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                .borderRadius(8)
                .backgroundColor(this.palette().subtleTile)
                .border({ width: 0.8, color: this.palette().border })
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
                  this.onCopyCoordinates();
                })
              }
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (!this.location.locationServiceEnabled) {
            Text('系统定位服务未开启，请在系统设置中打开位置信息开关以接收卫星信号。')
              .fontSize(11.5)
              .fontColor(this.palette().fair)
              .width('100%')
              .padding(10)
              .borderRadius(12)
              .backgroundColor(this.palette().fairBg)
          }

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '经度',
              value: SignalConverters.maskCoordinate(this.location.longitude, this.privacyMask),
              highlight: true,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '纬度',
              value: SignalConverters.maskCoordinate(this.location.latitude, this.privacyMask),
              highlight: true,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '定位方式',
              value: this.location.provider,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '精度',
              value: this.location.accuracyMeters !== null ? `${this.location.accuracyMeters.toFixed(1)} 米` : '-',
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '高度',
              value: this.location.altitudeMeters !== null ? `${this.location.altitudeMeters.toFixed(1)} 米` : '-',
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '方位',
              value: SignalConverters.bearingToCompass(this.location.bearingDeg),
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '速度',
              value: this.location.speedMps !== null ? `${(this.location.speedMps * 3.6).toFixed(1)} km/h` : '-',
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '定位模式',
              value: this.location.fixModeLabel,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '首次定位',
              value: SignalConverters.formatTtff(this.location.ttffMs),
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: 'HDOP / PDOP',
              value: this.location.hdop !== null || this.location.pdop !== null
                ? `${this.location.hdop !== null ? this.location.hdop.toFixed(1) : '-'} / ${this.location.pdop !== null ? this.location.pdop.toFixed(1) : '-'}`
                : '-',
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1.15)
          }
          .width('100%')

          Row() {
            FreshMetricTile({
              label: 'GNSS 硬件',
              value: this.location.gnssHardware,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // NMEA Viewer Button
        Button(`NMEA 原始报文 (${this.location.nmeaLogs.length} 条)`)
          .width('100%')
          .constraintSize({ minHeight: 44 })
          .padding({ top: 10, bottom: 10 })
          .fontSize(13.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().primary)
          .backgroundColor(this.palette().card)
          .border({ width: 1, color: this.palette().primary })
          .borderRadius(16)
          .onClick(() => {
            this.onOpenNmea();
          })

        // Satellite Sky Plot / C/N0 Bar Chart Card
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({
              title: this.chartMode === LocationChartMode.SKYPLOT ? '卫星星空图' : '卫星信噪比',
              subtitle: this.chartMode === LocationChartMode.SKYPLOT
                ? '实心光圈为参与定位，空心为已捕获'
                : '按参与定位与 C/N0 排序，实心为已使用',
              darkMode: this.darkMode
            })
              .layoutWeight(1)
            Text(`${this.usedCount()} / ${this.location.satellites.length} 颗`)
              .fontSize(12)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().primary)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(this.palette().primarySoft)
              .maxLines(1)
              .flexShrink(0)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Row({ space: 6 }) {
            Row() {
              Text('星空图')
                .fontSize(11.5)
                .fontWeight(this.chartMode === LocationChartMode.SKYPLOT ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.chartMode === LocationChartMode.SKYPLOT ? this.palette().onPrimary : this.palette().textSecondary)
                .maxLines(1)
            }
            .layoutWeight(1)
            .constraintSize({ minHeight: 32 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(50)
            .backgroundColor(this.chartMode === LocationChartMode.SKYPLOT ? this.palette().primary : this.palette().subtleTile)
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
              this.onSelectChartMode(LocationChartMode.SKYPLOT);
            })

            Row() {
              Text('柱状图')
                .fontSize(11.5)
                .fontWeight(this.chartMode === LocationChartMode.BAR ? FontWeight.Bold : FontWeight.Medium)
                .fontColor(this.chartMode === LocationChartMode.BAR ? this.palette().onPrimary : this.palette().textSecondary)
                .maxLines(1)
            }
            .layoutWeight(1)
            .constraintSize({ minHeight: 32 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .borderRadius(50)
            .backgroundColor(this.chartMode === LocationChartMode.BAR ? this.palette().primary : this.palette().subtleTile)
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
              this.onSelectChartMode(LocationChartMode.BAR);
            })
          }
          .width('100%')

          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(this.constellationSummaries(), (item: ConstellationSummary) => {
              Row({ space: 5 }) {
                Column()
                  .width(7)
                  .height(7)
                  .borderRadius(3.5)
                  .backgroundColor(FreshTheme.constellationColor(this.palette(), item.constellation))
                Text(`${item.constellation} ${item.used}/${item.total}`)
                  .fontSize(11)
                  .fontColor(this.palette().textPrimary)
                  .maxLines(1)
              }
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .margin({ right: 6, bottom: 6 })
              .borderRadius(50)
              .backgroundColor(this.palette().subtleTile)
              .border({ width: 0.7, color: this.palette().divider })
            }, (item: ConstellationSummary) => `const_${item.constellation}_${item.used}_${item.total}_${this.darkMode}`)
          }
          .width('100%')

          Column() {
            SatelliteSkyPlotCanvas({
              satellites: this.location.satellites,
              darkMode: this.darkMode,
              isVisible: this.isActive && this.chartMode === LocationChartMode.SKYPLOT
            })
              .visibility(this.chartMode === LocationChartMode.SKYPLOT ? Visibility.Visible : Visibility.None)

            SatelliteBarChartCanvas({
              satellites: this.location.satellites,
              darkMode: this.darkMode,
              isVisible: this.isActive && this.chartMode === LocationChartMode.BAR
            })
              .visibility(this.chartMode === LocationChartMode.BAR ? Visibility.Visible : Visibility.None)
          }
          .width('100%')
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Satellite Detail List Card
        Column({ space: 10 }) {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              FreshSectionTitle({ title: '卫星列表', subtitle: '', darkMode: this.darkMode })
                .layoutWeight(1)
            }
            .width('100%')

            Flex({ wrap: FlexWrap.Wrap }) {
              Row() {
                Text('全部')
                  .fontSize(11.5)
                  .fontWeight(!this.usedOnlyFilter ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(!this.usedOnlyFilter ? this.palette().onPrimary : this.palette().textSecondary)
                  .maxLines(1)
              }
              .constraintSize({ minHeight: 32 })
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 12, right: 12, top: 4, bottom: 4 })
              .margin({ right: 6, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(!this.usedOnlyFilter ? this.palette().primary : this.palette().subtleTile)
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
                this.onToggleUsedOnly(false);
              })
              Row() {
                Text('已使用')
                  .fontSize(11.5)
                  .fontWeight(this.usedOnlyFilter ? FontWeight.Bold : FontWeight.Medium)
                  .fontColor(this.usedOnlyFilter ? this.palette().onPrimary : this.palette().textSecondary)
                  .maxLines(1)
              }
              .constraintSize({ minHeight: 32 })
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 12, right: 12, top: 4, bottom: 4 })
              .margin({ right: 6, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(this.usedOnlyFilter ? this.palette().primary : this.palette().subtleTile)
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
                this.onToggleUsedOnly(true);
              })
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          if (this.displayedSatellites().length === 0) {
            Text('室外开阔环境下可更快捕获多星座卫星信号')
              .fontSize(12)
              .fontColor(this.palette().textMuted)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 18, bottom: 18 })
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
          } else {
            Row() {
              Text('类型/ID').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.25).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('方位/高度').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.35).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('频段/MHz').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.15).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('信噪比').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(0.9).textAlign(TextAlign.Center).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('历/星/用').fontSize(this.isCompact ? 10 : 11).fontWeight(FontWeight.Bold).fontColor(this.palette().textMuted).layoutWeight(1.05).textAlign(TextAlign.End).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .padding({ left: this.isCompact ? 4 : 8, right: this.isCompact ? 4 : 8, top: 7, bottom: 7 })
            .borderRadius(10)
            .backgroundColor(this.palette().subtleTile)

            ForEach(this.displayedSatellites(), (sat: SatelliteInfo, idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider().strokeWidth(0.6).color(this.palette().divider)
                }

                Row() {
                  Row({ space: 4 }) {
                    Column()
                      .width(7)
                      .height(7)
                      .borderRadius(3.5)
                      .backgroundColor(FreshTheme.constellationColor(this.palette(), sat.constellation))
                    Text(`${sat.constellation} ${sat.svid}`)
                      .fontSize(this.isCompact ? 11 : 12)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.palette().textPrimary)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1.25)

                  Text(`${sat.azimuthDeg.toFixed(0)}° / ${sat.elevationDeg.toFixed(0)}°`)
                    .fontSize(this.isCompact ? 11 : 12)
                    .fontColor(this.palette().textSecondary)
                    .textAlign(TextAlign.Center)
                    .maxLines(1)
                    .layoutWeight(1.35)

                  Column({ space: 1 }) {
                    Text(sat.carrierFrequencyMhz !== null ? sat.carrierFrequencyMhz.toFixed(1) : '-')
                      .fontSize(this.isCompact ? 10.5 : 11.5)
                      .fontColor(this.palette().textSecondary)
                      .maxLines(1)
                    if (SignalConverters.gnssBandLabel(sat.constellation, sat.carrierFrequencyMhz).length > 0) {
                      Text(SignalConverters.gnssBandLabel(sat.constellation, sat.carrierFrequencyMhz))
                        .fontSize(9.5)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(FreshTheme.constellationColor(this.palette(), sat.constellation))
                        .maxLines(1)
                    }
                  }
                  .alignItems(HorizontalAlign.Center)
                  .layoutWeight(1.15)

                  Text(sat.cn0DbHz.toFixed(1))
                    .fontSize(this.isCompact ? 11 : 12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.snrColor(sat.cn0DbHz))
                    .textAlign(TextAlign.Center)
                    .maxLines(1)
                    .layoutWeight(0.9)

                  Text(`${sat.hasAlmanac ? '✓' : '-'} ${sat.hasEphemeris ? '✓' : '-'} ${sat.usedInFix ? '✓' : '-'}`)
                    .fontSize(this.isCompact ? 11 : 12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(sat.usedInFix ? this.palette().excellent : this.palette().textMuted)
                    .textAlign(TextAlign.End)
                    .maxLines(1)
                    .layoutWeight(1.05)
                }
                .width('100%')
                .padding({ left: this.isCompact ? 4 : 8, right: this.isCompact ? 4 : 8, top: 8, bottom: 8 })
                .alignItems(VerticalAlign.Center)
              }
            }, (sat: SatelliteInfo, idx: number) => `sat_${idx}_${sat.constellation}_${sat.svid}_${sat.cn0DbHz.toFixed(1)}_${sat.usedInFix}_${sat.hasEphemeris}_${sat.hasAlmanac}_${sat.azimuthDeg.toFixed(0)}_${sat.elevationDeg.toFixed(0)}_${sat.carrierFrequencyMhz !== null ? sat.carrierFrequencyMhz.toFixed(1) : '-'}_${this.darkMode}`)
          }
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })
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
