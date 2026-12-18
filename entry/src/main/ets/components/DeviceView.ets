import { DeviceTabState } from '../model/SignalModels';
import { FreshPalette, FreshTheme } from '../theme/FreshTheme';

@Component
export struct DeviceView {
  @Prop device: DeviceTabState = {
    hardware: {
      brand: '-',
      manufacture: '-',
      marketName: '-',
      model: '-',
      hardwareModel: '-',
      abiList: '-',
      displayVersion: '-',
      productSeries: '-',
      softwareModel: '-',
      deviceType: '-',
      screenSizeInches: '-',
      screenResolution: '-',
      screenDensityDpi: '-',
      maxRefreshRateHz: '-',
      storageUsedGb: 0,
      storageTotalGb: 0
    },
    battery: {
      status: '-',
      technology: '-',
      health: '-',
      powerSource: '-',
      levelPercent: 0,
      voltageVolts: 0,
      temperatureCelsius: 0,
      nowCurrentMa: '-'
    },
    system: {
      distributionOSName: 'HarmonyOS',
      distributionOSVersion: '-',
      osFullName: '-',
      sdkApiVersion: 0,
      firstApiVersion: 0,
      osReleaseType: '-',
      securityPatchTag: '-',
      bootloaderVersion: '-',
      versionId: '-',
      buildType: '-'
    }
  };
  @Prop darkMode: boolean = false;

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
    if (this.device.battery.levelPercent <= 20) return this.palette().poor;
    if (this.device.battery.status === '充电中' || this.device.battery.status === '已充满') return this.palette().excellent;
    return this.palette().primary;
  }

  private batteryBadgeBg(): string {
    if (this.device.battery.levelPercent <= 20) return this.palette().poorBg;
    return this.palette().excellentBg;
  }

  @Builder
  private SectionTitle(title: string) {
    Row({ space: 8 }) {
      Column()
        .width(4)
        .height(16)
        .borderRadius(4)
        .backgroundColor(this.palette().primary)

      Text(title)
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.palette().textPrimary)
    }
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  private KvRow(label: string, val: string, showDivider: boolean = true, highlightColor: string = '') {
    Column() {
      Row() {
        Text(label)
          .fontSize(13)
          .fontColor(this.palette().textSecondary)
          .margin({ right: 12 })
        Blank()
        Text(val)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(highlightColor.length > 0 ? highlightColor : this.palette().textPrimary)
          .textAlign(TextAlign.End)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '64%' })
      }
      .width('100%')
      .padding({ top: 9, bottom: 9 })

      if (showDivider) {
        Divider().strokeWidth(0.6).color(this.palette().divider)
      }
    }
    .width('100%')
  }

  @Builder
  private BatteryTile(label: string, val: string, warn: boolean = false) {
    Column({ space: 4 }) {
      Text(label).fontSize(11).fontColor(this.palette().textMuted)
      Text(val)
        .fontSize(13.5)
        .fontWeight(FontWeight.Bold)
        .fontColor(warn ? this.palette().poor : this.palette().textPrimary)
        .maxLines(1)
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .borderRadius(14)
    .backgroundColor(this.palette().subtleTile)
    .border({ width: 0.8, color: this.palette().divider })
  }

  build() {
    Scroll() {
      Column({ space: 12 }) {
        // Hardware Card
        Column({ space: 10 }) {
          Row() {
            this.SectionTitle('硬件')
            Blank()
            Text(this.device.hardware.maxRefreshRateHz)
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().primary)
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(8)
              .backgroundColor(this.palette().primarySoft)
          }
          .width('100%')

          // Identity Banner
          Row({ space: 12 }) {
            Column() {
              Text('SoC')
                .fontSize(12)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().primary)
            }
            .width(42)
            .height(42)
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
            Row() {
              Text('机身存储（已用 / 全部）')
                .fontSize(12)
                .fontColor(this.palette().textSecondary)
              Blank()
              Text(
                `${this.device.hardware.storageUsedGb.toFixed(2)} / ${this.device.hardware.storageTotalGb.toFixed(2)} GB ` +
                `(${Math.round(this.storageRatio() * 100)}%)`
              )
                .fontSize(11.5)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.palette().textPrimary)
            }
            .width('100%')

            Stack({ alignContent: Alignment.Start }) {
              Column()
                .width('100%')
                .height(8)
                .borderRadius(4)
                .backgroundColor(this.palette().divider)
              Column()
                .width(`${Math.round(this.storageRatio() * 100)}%`)
                .height(8)
                .borderRadius(4)
                .backgroundColor(this.palette().primary)
            }
            .width('100%')
          }
          .width('100%')
          .padding({ top: 2, bottom: 4 })

          Column() {
            this.KvRow('品牌', this.device.hardware.brand)
            this.KvRow('制造商', this.device.hardware.manufacture)
            this.KvRow('型号', this.device.hardware.model)
            this.KvRow('产品系列', this.device.hardware.productSeries)
            this.KvRow('硬件型号', this.device.hardware.hardwareModel)
            this.KvRow('支持的 ABI', this.device.hardware.abiList)
            this.KvRow('显示版本', this.device.hardware.displayVersion)
            this.KvRow('软件型号', this.device.hardware.softwareModel)
            this.KvRow('设备形态', this.device.hardware.deviceType)
            this.KvRow('屏幕尺寸', this.device.hardware.screenSizeInches)
            this.KvRow('屏幕分辨率', this.device.hardware.screenResolution)
            this.KvRow('屏幕像素密度', this.device.hardware.screenDensityDpi)
            this.KvRow('屏幕刷新率', this.device.hardware.maxRefreshRateHz, false)
          }
          .width('100%')
        }
        .width('100%')
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // Battery Card
        Column({ space: 10 }) {
          Row() {
            this.SectionTitle('电池')
            Blank()
            Text(`${this.device.battery.levelPercent.toFixed(0)}% · ${this.device.battery.status}`)
              .fontSize(11.5)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.batteryBadgeFg())
              .padding({ left: 10, right: 10, top: 4, bottom: 4 })
              .borderRadius(50)
              .backgroundColor(this.batteryBadgeBg())
          }
          .width('100%')

          Row({ space: 8 }) {
            this.BatteryTile('电压', `${this.device.battery.voltageVolts.toFixed(2)} V`)
            this.BatteryTile('温度', `${this.device.battery.temperatureCelsius.toFixed(1)} °C`, this.device.battery.temperatureCelsius >= 42)
            this.BatteryTile('实时电流', this.device.battery.nowCurrentMa)
          }
          .width('100%')

          Column() {
            this.KvRow('状态', this.device.battery.status)
            this.KvRow('类型', this.device.battery.technology)
            this.KvRow('健康', this.device.battery.health, true, this.device.battery.health === '良好' ? this.palette().excellent : this.palette().fair)
            this.KvRow('电源', this.device.battery.powerSource)
            this.KvRow('电量百分比', `${this.device.battery.levelPercent.toFixed(1)} %`, false)
          }
          .width('100%')
        }
        .width('100%')
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })

        // System Card
        Column({ space: 8 }) {
          Row() {
            this.SectionTitle('系统')
            Blank()
            Text(`${this.device.system.distributionOSName} ${this.device.system.distributionOSVersion}`)
              .fontSize(11)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.palette().secondary)
              .padding({ left: 9, right: 9, top: 4, bottom: 4 })
              .borderRadius(8)
              .backgroundColor(this.palette().secondarySoft)
          }
          .width('100%')

          Column() {
            this.KvRow('发行系统', this.device.system.distributionOSName)
            this.KvRow('发行版本', this.device.system.distributionOSVersion)
            this.KvRow('SDK API 版本', `${this.device.system.sdkApiVersion}`)
            this.KvRow('首个 API 版本', `${this.device.system.firstApiVersion}`)
            this.KvRow('完整系统名', this.device.system.osFullName)
            this.KvRow('发布类型', this.device.system.osReleaseType)
            this.KvRow('安全补丁', this.device.system.securityPatchTag)
            this.KvRow('Bootloader', this.device.system.bootloaderVersion)
            this.KvRow('构建类型', this.device.system.buildType, false)
          }
          .width('100%')
        }
        .width('100%')
        .padding(16)
        .borderRadius(20)
        .backgroundColor(this.palette().card)
        .border({ width: 1, color: this.palette().border })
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
