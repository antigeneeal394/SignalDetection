import { FreshPalette, FreshTheme } from '../theme/FreshTheme';

@Component
export struct FreshSectionTitle {
  @Prop title: string = '';
  @Prop subtitle: string = '';
  @Prop darkMode: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Row({ space: 8 }) {
      Column()
        .width(4)
        .height(16)
        .borderRadius(4)
        .backgroundColor(this.palette().primary)

      Column({ space: 2 }) {
        Text(this.title)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.subtitle.length > 0) {
          Text(this.subtitle)
            .fontSize(11)
            .fontColor(this.palette().textMuted)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .flexShrink(1)
    }
    .alignItems(VerticalAlign.Center)
  }
}

@Component
export struct FreshMetricTile {
  @Prop label: string = '';
  @Prop value: string = '-';
  @Prop highlight: boolean = false;
  @Prop warn: boolean = false;
  @Prop boldValue: boolean = false;
  @Prop darkMode: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  private valueColor(): string {
    if (this.warn) {
      return this.palette().poor;
    }
    if (this.highlight) {
      return this.palette().primary;
    }
    return this.palette().textPrimary;
  }

  build() {
    Column({ space: 4 }) {
      Text(this.label)
        .fontSize(11)
        .fontColor(this.palette().textMuted)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
      Text(this.value)
        .fontSize(this.boldValue ? 13.5 : 13)
        .fontWeight(this.boldValue ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.valueColor())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: 10, right: 10, top: 9, bottom: 9 })
    .borderRadius(14)
    .backgroundColor(this.palette().subtleTile)
    .border({ width: 0.8, color: this.palette().divider })
  }
}

@Component
export struct FreshKvRow {
  @Prop label: string = '';
  @Prop val: string = '-';
  @Prop showDivider: boolean = true;
  @Prop highlightColor: string = '';
  @Prop darkMode: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Column() {
      Row() {
        Text(this.label)
          .fontSize(13)
          .fontColor(this.palette().textSecondary)
          .margin({ right: 12 })
          .flexShrink(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Blank()
        Text(this.val)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.highlightColor.length > 0 ? this.highlightColor : this.palette().textPrimary)
          .textAlign(TextAlign.End)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: '64%' })
      }
      .width('100%')
      .padding({ top: 9, bottom: 9 })

      if (this.showDivider) {
        Divider().strokeWidth(0.6).color(this.palette().divider)
      }
    }
    .width('100%')
  }
}

@Component
export struct FreshPillChip {
  @Prop text: string = '';
  @Prop selected: boolean = false;
  @Prop darkMode: boolean = false;
  onTap: () => void = () => {};

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Row() {
      Text(this.text)
        .fontSize(11.5)
        .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Medium)
        .fontColor(this.selected ? this.palette().onPrimary : this.palette().textSecondary)
        .maxLines(1)
    }
    .constraintSize({ minHeight: 32 })
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .padding({ left: 11, right: 11, top: 4, bottom: 4 })
    .borderRadius(50)
    .backgroundColor(this.selected ? this.palette().primary : this.palette().subtleTile)
    .border({ width: 0.8, color: this.selected ? this.palette().primary : this.palette().border })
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
      this.onTap();
    })
  }
}

@Component
export struct FreshSignalBars {
  @Prop bars: number = 0;
  @Prop activeColor: string = '#0B7A70';
  @Prop darkMode: boolean = false;

  private palette(): FreshPalette {
    return FreshTheme.palette(this.darkMode);
  }

  build() {
    Row({ space: 2.5 }) {
      Column().width(4).height(6).borderRadius(2).backgroundColor(this.bars >= 1 ? this.activeColor : this.palette().border)
      Column().width(4).height(10).borderRadius(2).backgroundColor(this.bars >= 2 ? this.activeColor : this.palette().border)
      Column().width(4).height(14).borderRadius(2).backgroundColor(this.bars >= 3 ? this.activeColor : this.palette().border)
      Column().width(4).height(18).borderRadius(2).backgroundColor(this.bars >= 4 ? this.activeColor : this.palette().border)
    }
    .alignItems(VerticalAlign.Bottom)
    .height(18)
  }
}
