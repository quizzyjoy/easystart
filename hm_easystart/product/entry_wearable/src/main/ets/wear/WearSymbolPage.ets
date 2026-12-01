import { WearMetrics } from './WearConstants';

/** 一个 Symbol 展示项（按用户要求只放 5~6 个）。 */
class SymbolItem {
  symbol: Resource = $r('sys.symbol.star');
  name: string = '';

  constructor(symbol: Resource, name: string) {
    this.symbol = symbol;
    this.name = name;
  }
}

/**
 * Symbol 图标页（`wear.symbol`）—— 给开发者看系统 Symbol 的形态与名字。
 *
 * 只放 **6 个**（用户 2026-11-30 裁定）：手表屏一屏 4 格最舒服，6 个刚好两行不挤。
 * 每个格子点一下切到"大图预览 + 名字"，方便对照设计稿。
 * 说明：SDK 没有公开的 symbol 枚举 API，清单只能手写。
 */
@ComponentV2
export struct WearSymbolPage {
  @Local selected: number = 0;
  @Local items: SymbolItem[] = [];

  aboutToAppear(): void {
    this.items = [
      new SymbolItem($r('sys.symbol.house'), 'house'),
      new SymbolItem($r('sys.symbol.gearshape'), 'gearshape'),
      new SymbolItem($r('sys.symbol.magnifyingglass'), 'magnifyingglass'),
      new SymbolItem($r('sys.symbol.heart'), 'heart'),
      new SymbolItem($r('sys.symbol.clock'), 'clock'),
      new SymbolItem($r('sys.symbol.checkmark_circle'), 'checkmark_circle')
    ];
  }

  @Builder
  cell(item: SymbolItem, index: number) {
    Column({ space: 4 }) {
      SymbolGlyph(item.symbol)
        .fontSize(24)
        .fontColor([this.selected === index ? $r('app.color.qj_brand') : $r('app.color.app_text_secondary')])
      Text(item.name)
        .fontSize(9)
        .fontColor($r('app.color.app_text_tertiary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
    }
    .layoutWeight(1)
    .aspectRatio(1)
    .justifyContent(FlexAlign.Center)
    .borderRadius(12)
    .backgroundColor(this.selected === index ? $r('app.color.qj_brand_light') : $r('app.color.app_bg_card'))
    .onClick((): void => {
      this.selected = index;
    })
  }

  build() {
    Column({ space: 8 }) {
      // 大图预览
      Column({ space: 4 }) {
        SymbolGlyph(this.items.length > this.selected ? this.items[this.selected].symbol : $r('sys.symbol.star'))
          .fontSize(72)
          .fontColor([$r('app.color.qj_brand')])
        Text(this.items.length > this.selected ? this.items[this.selected].name : '')
          .fontSize(WearMetrics.LABEL_SIZE)
          .fontColor($r('app.color.app_text_primary'))
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      // 两行 × 三列
      Row({ space: 8 }) {
        ForEach([0, 1, 2], (index: number) => {
          if (index < this.items.length) {
            this.cell(this.items[index], index)
          }
        }, (index: number): string => 'sym-a-' + index.toString())
      }
      .width('100%')

      Row({ space: 8 }) {
        ForEach([3, 4, 5], (index: number) => {
          if (index < this.items.length) {
            this.cell(this.items[index], index)
          }
        }, (index: number): string => 'sym-b-' + index.toString())
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding({ left: WearMetrics.PAGE_PAD_H, right: WearMetrics.PAGE_PAD_H, top: 4, bottom: 10 })
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
