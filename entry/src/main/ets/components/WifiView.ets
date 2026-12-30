import {
  createEmptyWifiState,
  WifiAccessPoint,
  WifiApGroup,
  WifiBandFilter,
  WifiListMode,
  WifiTabState
} from '../model/SignalModels';
import { ChannelRating, SignalConverters } from '../utils/SignalConverters';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';
import { SignalTrendCanvas } from './SignalTrendCanvas';
import { WifiChannelCanvas } from './WifiChannelCanvas';
import { FreshPillChip, FreshSectionTitle } from './FreshComponents';

@Component
struct WifiMiniParamPill {
  @Prop label: string = '';
  @Prop val: string = '-';
  @Prop darkMode: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Column({ space: 2 }) {
      Text(this.label)
        .fontSize(10)
        .fontColor(this.palette().textMuted)
        .maxLines(1)
      Text(this.val)
        .fontSize(11)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.palette().textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: 8, right: 8, top: 6, bottom: 6 })
    .borderRadius(10)
    .backgroundColor(this.palette().subtleTile)
  }
}

@Component
struct WifiStandardBadge {
  @Prop std: number = 0;
  @Prop darkMode: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  private badgeBg(): string {
    if (this.std >= 6) return this.palette().primarySoft;
    if (this.std === 5) return this.palette().secondarySoft;
    return this.palette().fairBg;
  }

  private badgeFg(): string {
    if (this.std >= 6) return this.palette().primary;
    if (this.std === 5) return this.palette().secondary;
    return this.palette().fair;
  }

  build() {
    Column() {
      Text(this.std > 0 ? `${this.std}` : '-')
        .fontSize(10)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.badgeFg())
        .maxLines(1)
    }
    .constraintSize({ minWidth: 22, minHeight: 22 })
    .padding({ left: 4, right: 4, top: 2, bottom: 2 })
    .borderRadius(11)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.badgeBg())
    .border({ width: 0.8, color: this.badgeFg() })
  }
}

@Component
export struct WifiView {
  @Prop wifi: WifiTabState = createEmptyWifiState();
  @Prop bandFilter: WifiBandFilter = WifiBandFilter.ALL;
  @Prop listMode: WifiListMode = WifiListMode.AP;
  @Prop searchQuery: string = '';
  @Prop privacyMask: boolean = false;
  @Prop darkMode: boolean = false;
  @Prop hasLocationPermission: boolean = false;
  @Prop refreshIntervalSec: number = 2;
  @Prop isActive: boolean = true;
  @Prop isCompact: boolean = false;

  onSelectBand: (band: WifiBandFilter) => void = () => {};
  onSelectListMode: (mode: WifiListMode) => void = () => {};
  onSearchQueryChange: (query: string) => void = () => {};
  onRefreshScan: () => void = () => {};
  onRequestPermission: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  private historySeries(): number[] {
    const out: number[] = [];
    for (let i = 0; i < this.wifi.history.length; i++) {
      out.push(this.wifi.history[i].rssi);
    }
    if (out.length > 30) {
      return out.slice(out.length - 30);
    }
    return out;
  }

  private trendSummaryText(): string {
    const stats = SignalConverters.summarizeSeries(this.historySeries());
    if (stats === null) {
      return '';
    }
    return `最低 ${stats.min.toFixed(0)}  ·  平均 ${stats.avg.toFixed(1)}  ·  最高 ${stats.max.toFixed(0)} dBm`;
  }

  private distanceText(rssi: number | null, freqMhz: number | null): string {
    return SignalConverters.formatEstimatedDistance(SignalConverters.estimateWifiDistanceMeters(rssi, freqMhz));
  }

  private bandOptions(): WifiBandFilter[] {
    let has6G: boolean = false;
    for (let i = 0; i < this.wifi.scanResults.length; i++) {
      if (this.wifi.scanResults[i].band === WifiBandFilter.BAND_6G) {
        has6G = true;
        break;
      }
    }
    if (has6G || this.bandFilter === WifiBandFilter.BAND_6G) {
      return [WifiBandFilter.BAND_24G, WifiBandFilter.BAND_5G, WifiBandFilter.BAND_6G, WifiBandFilter.ALL];
    }
    return [WifiBandFilter.BAND_24G, WifiBandFilter.BAND_5G, WifiBandFilter.ALL];
  }

  private bandLabel(b: WifiBandFilter): string {
    if (b === WifiBandFilter.ALL) return '全部';
    return b.toString();
  }

  private channelRatings(): ChannelRating[] {
    return SignalConverters.rateWifiChannels(this.wifi.scanResults, this.bandFilter);
  }

  private ratingFg(score: number): string {
    if (score >= 75) return this.palette().excellent;
    if (score >= 50) return this.palette().primary;
    if (score >= 30) return this.palette().fair;
    return this.palette().poor;
  }

  private ratingBg(score: number): string {
    if (score >= 75) return this.palette().excellentBg;
    if (score >= 50) return this.palette().primarySoft;
    if (score >= 30) return this.palette().fairBg;
    return this.palette().poorBg;
  }

  private filteredAps(): WifiAccessPoint[] {
    return SignalConverters.filterWifiAccessPoints(this.wifi.scanResults, this.bandFilter, this.searchQuery);
  }

  private groupedAps(): WifiApGroup[] {
    return SignalConverters.groupWifiAccessPoints(this.filteredAps(), this.privacyMask);
  }

  private hotspotSubtitle(): string {
    const total: number = this.wifi.scanResults.length;
    const shown: number = this.filteredAps().length;
    const isFiltered: boolean = this.bandFilter !== WifiBandFilter.ALL || this.searchQuery.trim().length > 0;
    if (isFiltered) {
      const bandPrefix: string = this.bandFilter !== WifiBandFilter.ALL ? `${this.bandFilter.toString()} · ` : '';
      return `${bandPrefix}显示 ${shown} / ${total} 个热点`;
    }
    return `共扫描到 ${total} 个热点`;
  }

  build() {
    Scroll() {
      Column() {
        Column({ space: 12 }) {
        if (!this.hasLocationPermission) {
          Row({ space: 10 }) {
            Text('授予位置权限后可读取周边 WiFi 信道与热点列表（纯离线）')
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

        // Connected WiFi Topology + 60s Trend Card
        Column({ space: 12 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({
              title: '已连接',
              subtitle: this.wifi.connected.isConnected ? this.wifi.connected.wifiStandardName : '当前无活跃 WiFi 链路',
              darkMode: this.darkMode
            })
              .layoutWeight(1)
            if (this.wifi.connected.isConnected) {
              Text(
                `${this.wifi.connected.rssi !== null ? `${this.wifi.connected.rssi} dBm` : '-'} · ` +
                `${SignalConverters.qualityLabel(SignalConverters.gradeWifiRssi(this.wifi.connected.rssi))}`
              )
                .fontSize(11)
                .fontWeight(FontWeight.Bold)
                .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeWifiRssi(this.wifi.connected.rssi)))
                .padding({ left: 9, right: 9, top: 4, bottom: 4 })
                .borderRadius(50)
                .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeWifiRssi(this.wifi.connected.rssi)))
                .maxLines(1)
                .flexShrink(0)
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (!this.wifi.connected.isConnected) {
            Text(this.wifi.wifiEnabled
              ? 'WiFi 已开启，当前未连接到无线热点，下方仍可分析周边信道。'
              : '当前手机 WiFi 未开启，请开启 WiFi 以检测无线信号。')
              .fontSize(12)
              .fontColor(this.palette().primary)
              .width('100%')
              .padding(12)
              .borderRadius(12)
              .backgroundColor(this.palette().primarySoft)
          } else {
            // 3-column topology panel (Phone <-> Link <-> Router)
            Row({ space: 6 }) {
              // Phone
              Column({ space: 3 }) {
                Column() {
                  Text('本机').fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.palette().primary).maxLines(1)
                }
                .constraintSize({ minWidth: 36, minHeight: 36 })
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .borderRadius(18)
                .justifyContent(FlexAlign.Center)
                .backgroundColor(this.palette().primarySoft)

                Text(this.wifi.connected.deviceName)
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(SignalConverters.maskIfPrivate(this.wifi.connected.ipv4Address, this.privacyMask))
                  .fontSize(11)
                  .fontColor(this.palette().textSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                if (this.wifi.connected.ipv6Address !== '-') {
                  Text(SignalConverters.maskIfPrivate(this.wifi.connected.ipv6Address, this.privacyMask))
                    .fontSize(9.5)
                    .fontColor(this.palette().textMuted)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)

              // Center link telemetry
              Column({ space: 3 }) {
                Text(SignalConverters.maskIfPrivate(this.wifi.connected.ssid, this.privacyMask, 3))
                  .fontSize(13)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().primary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.wifi.connected.linkSpeedMbps !== null ? `${this.wifi.connected.linkSpeedMbps} Mbps` : '-')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(
                  `${this.wifi.connected.frequencyMhz !== null ? `${this.wifi.connected.frequencyMhz} MHz` : '-'} · ` +
                  `信道 ${this.wifi.connected.channel !== null ? `${this.wifi.connected.channel}` : '-'}`
                )
                  .fontSize(10.5)
                  .fontColor(this.palette().textSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(`估算 ${this.distanceText(this.wifi.connected.rssi, this.wifi.connected.frequencyMhz)}`)
                  .fontSize(10)
                  .fontColor(this.palette().textMuted)
                  .maxLines(1)
                Text('◄━━━━►')
                  .fontSize(10)
                  .fontColor(this.palette().primary)
                  .opacity(0.75)
                  .maxLines(1)
              }
              .layoutWeight(1.18)
              .alignItems(HorizontalAlign.Center)

              // Router
              Column({ space: 3 }) {
                Column() {
                  Text(this.wifi.connected.wifiStandard > 0 ? `W${this.wifi.connected.wifiStandard}` : 'AP')
                    .fontSize(11)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.palette().secondary)
                    .maxLines(1)
                }
                .constraintSize({ minWidth: 36, minHeight: 36 })
                .padding({ left: 6, right: 6, top: 4, bottom: 4 })
                .borderRadius(18)
                .justifyContent(FlexAlign.Center)
                .backgroundColor(this.palette().secondarySoft)

                Text(SignalConverters.maskIfPrivate(this.wifi.connected.gatewayIp, this.privacyMask))
                  .fontSize(11)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().textPrimary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(SignalConverters.maskIfPrivate(this.wifi.connected.bssid, this.privacyMask))
                  .fontSize(9.5)
                  .fontColor(this.palette().textSecondary)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(this.wifi.connected.securityType)
                  .fontSize(9.5)
                  .fontColor(this.palette().textMuted)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Center)
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 12, bottom: 12 })
            .borderRadius(16)
            .backgroundColor(this.palette().subtleTile)
            .border({ width: 0.8, color: this.palette().divider })

            // Local DHCP info pills
            Row({ space: 6 }) {
              WifiMiniParamPill({
                label: 'DNS',
                val: SignalConverters.maskIfPrivate(this.wifi.connected.dnsServers, this.privacyMask),
                darkMode: this.darkMode
              }).layoutWeight(1)
              WifiMiniParamPill({
                label: '掩码',
                val: this.wifi.connected.subnetMask,
                darkMode: this.darkMode
              }).layoutWeight(1)
              WifiMiniParamPill({
                label: '频宽',
                val: this.wifi.connected.bandwidthMhz !== null ? `${this.wifi.connected.bandwidthMhz}M` : '-',
                darkMode: this.darkMode
              }).layoutWeight(0.68)
            }
            .width('100%')

            Divider().strokeWidth(0.7).color(this.palette().divider)

            SignalTrendCanvas({
              values: this.historySeries(),
              minValue: -95,
              maxValue: -30,
              gridLevels: [-40, -65, -90],
              unit: 'dBm',
              accentColor: this.palette().secondary,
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
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Channel Spectrum Card
        Column({ space: 10 }) {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              FreshSectionTitle({ title: '信道分析', subtitle: '', darkMode: this.darkMode })
                .layoutWeight(1)
            }
            .width('100%')

            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(this.bandOptions(), (b: WifiBandFilter) => {
                Row() {
                  FreshPillChip({
                    text: this.bandLabel(b),
                    selected: this.bandFilter === b,
                    darkMode: this.darkMode,
                    onTap: () => {
                      this.onSelectBand(b);
                    }
                  })
                }
                .margin({ right: 6, bottom: 4 })
              }, (b: WifiBandFilter) => `band_${b}_${this.bandFilter === b}_${this.darkMode}`)
            }
            .width('100%')
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          WifiChannelCanvas({
            accessPoints: this.wifi.scanResults,
            bandFilter: this.bandFilter,
            privacyMask: this.privacyMask,
            darkMode: this.darkMode,
            isVisible: this.isActive
          })

          if (this.wifi.scanResults.length > 0) {
            Column({ space: 6 }) {
              Text(`信道拥挤度评分（${this.bandFilter === WifiBandFilter.ALL ? '2.4G' : this.bandFilter.toString()} · 100 分最优）`)
                .fontSize(11)
                .fontColor(this.palette().textMuted)
              Row({ space: 6 }) {
                ForEach(this.channelRatings(), (item: ChannelRating) => {
                  Column({ space: 4 }) {
                    Text(`CH${item.channel}`)
                      .fontSize(10.5)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.ratingFg(item.score))
                      .maxLines(1)
                    Text(`${item.score}分`)
                      .fontSize(11)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette().textPrimary)
                      .maxLines(1)
                    Progress({ value: item.score, total: 100, type: ProgressType.Linear })
                      .width('100%')
                      .color(this.ratingFg(item.score))
                      .backgroundColor(this.palette().divider)
                      .style({ strokeWidth: 4, enableSmoothEffect: true })
                    Text('优')
                      .fontSize(9)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette().onPrimary)
                      .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                      .borderRadius(4)
                      .backgroundColor(this.ratingFg(item.score))
                      .maxLines(1)
                      .visibility(item.recommended ? Visibility.Visible : Visibility.Hidden)
                  }
                  .alignItems(HorizontalAlign.Center)
                  .layoutWeight(1)
                  .padding({ left: 4, right: 4, top: 7, bottom: 7 })
                  .borderRadius(12)
                  .backgroundColor(this.ratingBg(item.score))
                  .border({ width: item.recommended ? 1 : 0.6, color: item.recommended ? this.ratingFg(item.score) : this.palette().divider })
                  .animation({ duration: 180, curve: Curve.EaseOut })
                }, (item: ChannelRating) => `cr_${item.band}_${item.channel}_${item.score}_${item.recommended}_${item.apCount}_${this.darkMode}`)
              }
              .width('100%')
              .alignItems(VerticalAlign.Top)
            }
            .alignItems(HorizontalAlign.Start)
            .width('100%')
          }
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Hotspot List Card (band-synced + keyword search + MAC/AP mode toggle)
        Column({ space: 10 }) {
          Column({ space: 8 }) {
            Row({ space: 8 }) {
              FreshSectionTitle({
                title: '热点列表',
                subtitle: this.hotspotSubtitle(),
                darkMode: this.darkMode
              })
                .layoutWeight(1)
            }
            .width('100%')

            Flex({ wrap: FlexWrap.Wrap }) {
              Row() {
                Text('刷新')
                  .fontSize(11.5)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.palette().primary)
                  .maxLines(1)
              }
              .constraintSize({ minHeight: 32 })
              .justifyContent(FlexAlign.Center)
              .alignItems(VerticalAlign.Center)
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .margin({ right: 6, bottom: 4 })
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
                this.onRefreshScan();
              })

              Row() {
                FreshPillChip({
                  text: 'MAC',
                  selected: this.listMode === WifiListMode.MAC,
                  darkMode: this.darkMode,
                  onTap: () => {
                    this.onSelectListMode(WifiListMode.MAC);
                  }
                })
              }
              .margin({ right: 6, bottom: 4 })

              Row() {
                FreshPillChip({
                  text: 'AP',
                  selected: this.listMode === WifiListMode.AP,
                  darkMode: this.darkMode,
                  onTap: () => {
                    this.onSelectListMode(WifiListMode.AP);
                  }
                })
              }
              .margin({ right: 6, bottom: 4 })
            }
            .width('100%')

            if (this.wifi.scanResults.length > 0 || this.searchQuery.length > 0) {
              Row({ space: 6 }) {
                TextInput({ text: this.searchQuery, placeholder: '搜索 SSID / MAC / 信道（如 ch36）' })
                  .layoutWeight(1)
                  .constraintSize({ minHeight: 36 })
                  .fontSize(12.5)
                  .fontColor(this.palette().textPrimary)
                  .placeholderColor(this.palette().textMuted)
                  .backgroundColor(Color.Transparent)
                  .enterKeyType(EnterKeyType.Search)
                  .maxLength(64)
                  .padding({ left: 8, right: 4, top: 4, bottom: 4 })
                  .onChange((val: string) => {
                    this.onSearchQueryChange(val);
                  })
                if (this.searchQuery.length > 0) {
                  Row() {
                    Text('×')
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.palette().textSecondary)
                  }
                  .constraintSize({ minWidth: 32, minHeight: 32 })
                  .justifyContent(FlexAlign.Center)
                  .alignItems(VerticalAlign.Center)
                  .borderRadius(16)
                  .accessibilityText('清空搜索关键词')
                  .scale({ x: 1, y: 1 })
                  .opacity(1)
                  .stateStyles({
                    normal: {
                      .scale({ x: 1, y: 1 })
                      .opacity(1)
                    },
                    pressed: {
                      .scale({ x: 0.9, y: 0.9 })
                      .opacity(0.75)
                    }
                  })
                  .animation({ duration: 120, curve: Curve.EaseOut })
                  .onClick(() => {
                    this.onSearchQueryChange('');
                  })
                }
              }
              .width('100%')
              .padding({ left: 4, right: 4, top: 1, bottom: 1 })
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
              .border({ width: 0.8, color: this.palette().border })
            }
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')

          if (this.wifi.scanResults.length === 0) {
            Text('暂未发现周边 WiFi 热点，请检查 WiFi 与位置权限后点击「刷新」')
              .fontSize(12)
              .fontColor(this.palette().textMuted)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 18, bottom: 18 })
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
          } else if (this.filteredAps().length === 0) {
            Text('当前频段或搜索条件下无匹配热点')
              .fontSize(12)
              .fontColor(this.palette().textMuted)
              .textAlign(TextAlign.Center)
              .width('100%')
              .padding({ top: 18, bottom: 18 })
              .borderRadius(12)
              .backgroundColor(this.palette().subtleTile)
          } else if (this.listMode === WifiListMode.MAC) {
            ForEach(this.filteredAps(), (ap: WifiAccessPoint, idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider().strokeWidth(0.6).color(this.palette().divider)
                }

                Row({ space: 10 }) {
                  WifiStandardBadge({ std: ap.wifiStandard, darkMode: this.darkMode })
                  Column({ space: 2 }) {
                    Row({ space: 6 }) {
                      Text(ap.ssid.trim().length > 0 ? SignalConverters.maskIfPrivate(ap.ssid, this.privacyMask, 3) : '<隐藏网络>')
                        .fontSize(13)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.palette().textPrimary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)
                      Text(ap.band.toString())
                        .fontSize(10)
                        .fontColor(this.palette().textSecondary)
                        .padding({ left: 5, right: 5, top: 1, bottom: 1 })
                        .borderRadius(5)
                        .backgroundColor(this.palette().subtleTile)
                        .maxLines(1)
                        .flexShrink(0)
                    }
                    .width('100%')
                    Text(
                      `${SignalConverters.maskIfPrivate(ap.bssid, this.privacyMask)} · ` +
                      `${ap.frequencyMhz} MHz · 信道 ${ap.channel} · ${ap.bandwidthMhz}M · ${this.distanceText(ap.rssi, ap.frequencyMhz)}`
                    )
                      .fontSize(11)
                      .fontColor(this.palette().textMuted)
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(`${ap.rssi} dBm`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeWifiRssi(ap.rssi)))
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .borderRadius(8)
                    .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeWifiRssi(ap.rssi)))
                    .maxLines(1)
                    .flexShrink(0)
                }
                .width('100%')
                .padding({ top: 9, bottom: 9 })
                .alignItems(VerticalAlign.Center)
              }
            }, (ap: WifiAccessPoint, idx: number) => `mac_${idx}_${ap.bssid}_${ap.ssid}_${ap.band}_${ap.wifiStandard}_${ap.frequencyMhz}_${ap.channel}_${ap.bandwidthMhz}_${ap.rssi}_${this.privacyMask}_${this.darkMode}`)
          } else {
            ForEach(this.groupedAps(), (grp: WifiApGroup, gIdx: number) => {
              Column({ space: 6 }) {
                if (gIdx > 0) {
                  Divider().strokeWidth(0.6).color(this.palette().divider)
                }

                Row({ space: 10 }) {
                  WifiStandardBadge({ std: grp.primaryAp.wifiStandard, darkMode: this.darkMode })
                  Column({ space: 2 }) {
                    Row({ space: 6 }) {
                      Text(grp.displayName)
                        .fontSize(13)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(this.palette().textPrimary)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .flexShrink(1)
                      if (grp.nodes.length > 1) {
                        Text(`${grp.nodes.length} 节点`)
                          .fontSize(10)
                          .fontColor(this.palette().primary)
                          .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                          .borderRadius(6)
                          .backgroundColor(this.palette().primarySoft)
                          .maxLines(1)
                          .flexShrink(0)
                      }
                    }
                    .width('100%')
                    if (grp.nodes.length === 1) {
                      Text(
                        `${SignalConverters.maskIfPrivate(grp.primaryAp.bssid, this.privacyMask)} · ` +
                        `${grp.primaryAp.frequencyMhz}MHz · CH ${grp.primaryAp.channel} · ${grp.primaryAp.bandwidthMhz}M · ${this.distanceText(grp.primaryAp.rssi, grp.primaryAp.frequencyMhz)}`
                      )
                        .fontSize(11)
                        .fontColor(this.palette().textMuted)
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  Text(`${grp.primaryAp.rssi} dBm`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeWifiRssi(grp.primaryAp.rssi)))
                    .padding({ left: 8, right: 8, top: 4, bottom: 4 })
                    .borderRadius(8)
                    .backgroundColor(FreshTheme.qualityBg(this.palette(), SignalConverters.gradeWifiRssi(grp.primaryAp.rssi)))
                    .maxLines(1)
                }
                .width('100%')
                .alignItems(VerticalAlign.Center)

                if (grp.nodes.length > 1) {
                  Column({ space: 5 }) {
                    ForEach(grp.nodes, (node: WifiAccessPoint, nIdx: number) => {
                      Row({ space: 6 }) {
                        Text(SignalConverters.maskIfPrivate(node.bssid, this.privacyMask))
                          .fontSize(10.5)
                          .fontColor(this.palette().textSecondary)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .layoutWeight(1.1)
                        Text(`${node.frequencyMhz}M · CH ${node.channel} · ${this.distanceText(node.rssi, node.frequencyMhz)}`)
                          .fontSize(10.5)
                          .fontColor(this.palette().textMuted)
                          .maxLines(1)
                          .textOverflow({ overflow: TextOverflow.Ellipsis })
                          .textAlign(TextAlign.Center)
                          .layoutWeight(1.2)
                        Text(`${node.rssi} dBm`)
                          .fontSize(10.5)
                          .fontWeight(FontWeight.Bold)
                          .fontColor(FreshTheme.qualityFg(this.palette(), SignalConverters.gradeWifiRssi(node.rssi)))
                          .maxLines(1)
                      }
                      .width('100%')
                    }, (node: WifiAccessPoint, nIdx: number) => `node_${nIdx}_${node.bssid}_${node.wifiStandard}_${node.frequencyMhz}_${node.channel}_${node.bandwidthMhz}_${node.rssi}_${this.privacyMask}_${this.darkMode}`)
                  }
                  .width('100%')
                  .padding({ left: 10, right: 10, top: 7, bottom: 7 })
                  .borderRadius(10)
                  .backgroundColor(this.palette().subtleTile)
                }
              }
              .width('100%')
              .padding({ top: 8, bottom: 4 })
            }, (grp: WifiApGroup, gIdx: number) => `grp_${gIdx}_${grp.ssidKey}_${grp.displayName}_${grp.primaryAp.bssid}_${grp.primaryAp.wifiStandard}_${grp.primaryAp.rssi}_${grp.nodes.map((n: WifiAccessPoint) => `${n.bssid}:${n.rssi}:${n.channel}:${n.wifiStandard}:${n.frequencyMhz}`).join('|')}_${this.privacyMask}_${this.darkMode}`)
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
