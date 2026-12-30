import { createEmptyDeviceState, DeviceTabState } from '../model/SignalModels';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';
import { FreshKvRow, FreshMetricTile, FreshSectionTitle } from './FreshComponents';

@Component
export struct DeviceView {
  @Prop device: DeviceTabState = createEmptyDeviceState();
  @Prop darkMode: boolean = false;
  @Prop isCompact: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  private storageRatio(): number {
    if (this.device.hardware.storageTotalGb <= 0) {
      return 0;
    }
    return Math.max(0, Math.min(1, this.device.hardware.storageUsedGb / this.device.hardware.storageTotalGb));
  }

  private batteryBadgeFg(): string {
    if (this.device.battery.status === '-') return this.palette().textMuted;
    if (this.device.battery.levelPercent <= 20) return this.palette().poor;
    if (this.device.battery.status === '充电禁用') return this.palette().fair;
    if (this.device.battery.status === '充电中' || this.device.battery.status === '已充满') return this.palette().excellent;
    return this.palette().primary;
  }

  private batteryBadgeBg(): string {
    if (this.device.battery.status === '-') return this.palette().subtleTile;
    if (this.device.battery.levelPercent <= 20) return this.palette().poorBg;
    if (this.device.battery.status === '充电禁用') return this.palette().fairBg;
    if (this.device.battery.status === '充电中' || this.device.battery.status === '已充满') return this.palette().excellentBg;
    return this.palette().primarySoft;
  }

  private batteryHealthColor(): string {
    const h: string = this.device.battery.health;
    if (h === '良好') return this.palette().excellent;
    if (h === '-' || h === '未知') return this.palette().textMuted;
    return this.palette().poor;
  }

  build() {
    Scroll() {
      Column() {
        Column({ space: 12 }) {
        // Hardware Card
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({ title: '硬件', subtitle: '', darkMode: this.darkMode })
              .layoutWeight(1)
            Text(this.device.hardware.maxRefreshRateHz)
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().primary)
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(8)
              .backgroundColor(this.palette().primarySoft)
              .maxLines(1)
              .flexShrink(0)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          // Identity Banner
          Row({ space: 12 }) {
            Column() {
              Text('SoC')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
                .maxLines(1)
            }
            .constraintSize({ minWidth: 42, minHeight: 42 })
            .padding({ left: 6, right: 6, top: 4, bottom: 4 })
            .borderRadius(13)
            .justifyContent(FlexAlign.Center)
            .backgroundColor(this.palette().primarySoft)

            Column({ space: 2 }) {
              Text(`${this.device.hardware.brand} ${this.device.hardware.marketName}`)
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(`${this.device.hardware.hardwareModel} · ${this.device.hardware.screenSizeInches} · ${this.device.hardware.screenResolution}`)
                .fontSize(11.5)
                .fontColor(this.palette().textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .width('100%')
          .padding(12)
          .borderRadius(14)
          .backgroundColor(this.palette().subtleTile)

          // Storage progress bar
          Column({ space: 6 }) {
            Row({ space: 8 }) {
              Text('机身存储（已用 / 全部）')
                .fontSize(12)
                .fontColor(this.palette().textSecondary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Text(
                this.device.hardware.storageTotalGb > 0
                  ? `${this.device.hardware.storageUsedGb.toFixed(2)} / ${this.device.hardware.storageTotalGb.toFixed(2)} GB ` +
                    `(${Math.round(this.storageRatio() * 100)}%)`
                  : '-'
              )
                .fontSize(11.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().textPrimary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .flexShrink(0)
            }
            .width('100%')

            Progress({ value: Math.round(this.storageRatio() * 100), total: 100, type: ProgressType.Linear })
              .width('100%')
              .color(this.palette().primary)
              .backgroundColor(this.palette().divider)
              .style({ strokeWidth: 8, enableSmoothEffect: true })
          }
          .width('100%')
          .padding({ top: 2, bottom: 4 })

          Column() {
            FreshKvRow({ label: '品牌', val: this.device.hardware.brand, darkMode: this.darkMode })
            FreshKvRow({ label: '制造商', val: this.device.hardware.manufacture, darkMode: this.darkMode })
            FreshKvRow({ label: '型号', val: this.device.hardware.model, darkMode: this.darkMode })
            FreshKvRow({ label: '产品系列', val: this.device.hardware.productSeries, darkMode: this.darkMode })
            FreshKvRow({ label: '硬件型号', val: this.device.hardware.hardwareModel, darkMode: this.darkMode })
            FreshKvRow({ label: '支持的 ABI', val: this.device.hardware.abiList, darkMode: this.darkMode })
            FreshKvRow({ label: '显示版本', val: this.device.hardware.displayVersion, darkMode: this.darkMode })
            FreshKvRow({ label: '软件型号', val: this.device.hardware.softwareModel, darkMode: this.darkMode })
            FreshKvRow({ label: '设备形态', val: this.device.hardware.deviceType, darkMode: this.darkMode })
            FreshKvRow({ label: '屏幕尺寸', val: this.device.hardware.screenSizeInches, darkMode: this.darkMode })
            FreshKvRow({ label: '屏幕分辨率', val: this.device.hardware.screenResolution, darkMode: this.darkMode })
            FreshKvRow({ label: '屏幕像素密度', val: this.device.hardware.screenDensityDpi, darkMode: this.darkMode })
            FreshKvRow({ label: '屏幕刷新率', val: this.device.hardware.maxRefreshRateHz, showDivider: false, darkMode: this.darkMode })
          }
          .width('100%')
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Battery Card
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({ title: '电池', subtitle: '', darkMode: this.darkMode })
              .layoutWeight(1)
            Text(this.device.battery.status === '-' ? '待采集' : `${this.device.battery.levelPercent.toFixed(0)}% · ${this.device.battery.status}`)
              .fontSize(11.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.batteryBadgeFg())
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(this.batteryBadgeBg())
              .maxLines(1)
              .flexShrink(0)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Row({ space: 8 }) {
            FreshMetricTile({
              label: '电压',
              value: this.device.battery.status !== '-' && this.device.battery.voltageVolts > 0
                ? `${this.device.battery.voltageVolts.toFixed(2)} V`
                : '-',
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '温度',
              value: this.device.battery.status !== '-'
                ? `${this.device.battery.temperatureCelsius.toFixed(1)} °C`
                : '-',
              warn: this.device.battery.status !== '-' && this.device.battery.temperatureCelsius >= 42,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
            FreshMetricTile({
              label: '实时电流',
              value: this.device.battery.nowCurrentMa,
              boldValue: true,
              darkMode: this.darkMode
            }).layoutWeight(1)
          }
          .width('100%')

          Column() {
            FreshKvRow({ label: '状态', val: this.device.battery.status, darkMode: this.darkMode })
            FreshKvRow({ label: '类型', val: this.device.battery.technology, darkMode: this.darkMode })
            FreshKvRow({
              label: '健康',
              val: this.device.battery.health,
              showDivider: true,
              highlightColor: this.batteryHealthColor(),
              darkMode: this.darkMode
            })
            FreshKvRow({ label: '电源', val: this.device.battery.powerSource, darkMode: this.darkMode })
            FreshKvRow({
              label: '电量百分比',
              val: this.device.battery.status !== '-' ? `${this.device.battery.levelPercent.toFixed(1)} %` : '-',
              showDivider: false,
              darkMode: this.darkMode
            })
          }
          .width('100%')
        }
        .width('100%')
        .padding(this.isCompact ? 12 : 16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // System Card
        Column({ space: 8 }) {
          Row({ space: 8 }) {
            FreshSectionTitle({ title: '系统', subtitle: '', darkMode: this.darkMode })
              .layoutWeight(1)
            Text(
              this.device.system.distributionOSVersion !== '-'
                ? `${this.device.system.distributionOSName} ${this.device.system.distributionOSVersion}`
                : this.device.system.distributionOSName
            )
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().secondary)
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(8)
              .backgroundColor(this.palette().secondarySoft)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .constraintSize({ maxWidth: '64%' })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Column() {
            FreshKvRow({ label: '发行系统', val: this.device.system.distributionOSName, darkMode: this.darkMode })
            FreshKvRow({ label: '发行版本', val: this.device.system.distributionOSVersion, darkMode: this.darkMode })
            FreshKvRow({ label: 'SDK API 版本', val: this.device.system.sdkApiVersion > 0 ? `${this.device.system.sdkApiVersion}` : '-', darkMode: this.darkMode })
            FreshKvRow({ label: '首个 API 版本', val: this.device.system.firstApiVersion > 0 ? `${this.device.system.firstApiVersion}` : '-', darkMode: this.darkMode })
            FreshKvRow({ label: '完整系统名', val: this.device.system.osFullName, darkMode: this.darkMode })
            FreshKvRow({ label: '发布类型', val: this.device.system.osReleaseType, darkMode: this.darkMode })
            FreshKvRow({ label: '安全补丁', val: this.device.system.securityPatchTag, darkMode: this.darkMode })
            FreshKvRow({ label: 'Bootloader', val: this.device.system.bootloaderVersion, darkMode: this.darkMode })
            FreshKvRow({ label: '构建类型', val: this.device.system.buildType, showDivider: false, darkMode: this.darkMode })
          }
          .width('100%')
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
