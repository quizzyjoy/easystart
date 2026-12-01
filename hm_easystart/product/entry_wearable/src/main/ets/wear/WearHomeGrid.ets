import { WearMetrics, WearToolDef } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';

/**
 * 手表端 2×2 工具宫格（对齐 EasyTools `WearHomeGrid`）。
 *
 * 布局要点：每格 `layoutWeight(1) + aspectRatio(1)` 均分；整页 `justifyContent(Center)` 居中，
 * 天然落在圆屏安全区内 —— 圆屏指示器由 ArcDotIndicator 画在屏幕边缘弧上，不占内容区。
 *
 * 圆屏时用 `roundInset = 屏宽 × 0.17` 向内收：0.17 是 EasyTools 用调试框实拍得出的值
 * （0.155 时格角距圆心仅剩 ~5px，真机有圆角/黑边就会切到格角）。
 */
@ComponentV2
export struct WearHomeGrid {
  /** 本页四个工具（顺序：左上、右上、左下、右下）。 */
  @Param items: WearToolDef[] = [];
  /** 打开工具。 */
  @Param onOpenTool: (route: string) => void = (_route: string): void => {
  };
  /** 屏宽（vp），用于算圆屏内边距。 */
  @Param screenWidthVp: number = 466;

  private inset(): number {
    return Math.round(this.screenWidthVp * WearMetrics.ROUND_INSET_RATIO);
  }

  @Builder
  tile(tool: WearToolDef) {
    Column({ space: 6 }) {
      SymbolGlyph(tool.icon)
        .fontSize(WearMetrics.ICON_SIZE)
        .fontColor([$r('app.color.qj_brand')])
      Text(tool.gridLabel !== undefined ? tool.gridLabel : tool.label)
        .fontSize(WearMetrics.LABEL_SIZE)
        .fontColor($r('app.color.app_text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .textAlign(TextAlign.Center)
    }
    .layoutWeight(1)
    .aspectRatio(1)
    .justifyContent(FlexAlign.Center)
    .borderRadius(WearMetrics.TILE_RADIUS)
    .backgroundColor($r('app.color.app_bg_card'))
    .onClick((): void => {
      WearableHaptics.fire(WearHapticSemantic.BEAT);
      this.onOpenTool(tool.route);
    })
  }

  @Builder
  tileRow(left: WearToolDef, right: WearToolDef) {
    Row({ space: WearMetrics.TILE_GAP }) {
      this.tile(left)
      this.tile(right)
    }
    .width('100%')
  }

  build() {
    Column({ space: WearMetrics.TILE_GAP }) {
      if (this.items.length >= 4) {
        this.tileRow(this.items[0], this.items[1])
        this.tileRow(this.items[2], this.items[3])
      }
    }
    .width('100%')
    .height('100%')
    .padding({
      left: this.inset(),
      right: this.inset(),
      top: this.inset(),
      bottom: this.inset()
    })
    .justifyContent(FlexAlign.Center)
  }
}
