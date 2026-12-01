import { WearMetrics } from './WearConstants';
import { WearArcAction } from './WearArcAction';

/**
 * 手表工具页骨架（抄 EasyTools `WearPageScaffold`）。
 *
 * **只有一个 content 槽**：ArkUI V2 实测多个 `@BuilderParam` 走命名传参时只有标题会被渲染
 * （10905102 规则还要求尾随场景恰好一个 @BuilderParam），所以底部主操作（弧钮/说明）
 * 必须放进 content 内部，不能做成独立槽位。
 *
 * 骨架**不整体加 padding**：弧钮用 `ArcButtonPosition.TOP_EDGE/BOTTOM_EDGE` 必须贴真实屏幕边缘，
 * 容器被收窄后弧线会浮在内部。内容安全边距由各页按 `PAGE_PAD_H` / `PAGE_PAD_V` 自理。
 */
@ComponentV2
export struct WearPageScaffold {
  /** 是否显示返回弧钮（默认显示）。 */
  @Param hasBack: boolean = true;
  /** 标题（传 `''` 视为不显示标题行）。 */
  @Param pageTitle: ResourceStr = '';
  /** 是否显示标题行右侧小字。 */
  @Param showTrailing: boolean = false;
  /** 标题行右侧小字（`showTrailing` 为 true 时才渲染）。 */
  @Param titleTrailing: ResourceStr = '';
  /** 返回回调（触觉 BEAT 由骨架统一发）。 */
  @Param onClose: () => void = (): void => {
  };
  /** 内容槽位。 */
  @BuilderParam content: () => void = this.emptySlot;

  @Builder
  emptySlot() {
  }

  build() {
    Column() {
      if (this.hasBack) {
        WearArcAction({
          label: '返回',
          edge: 0,
          emphasized: false,
          onTap: (): void => {
            this.onClose();
          }
        })
      }

      if (this.pageTitle !== '') {
        Row({ space: 8 }) {
          Text(this.pageTitle)
            .fontSize(WearMetrics.TITLE_SIZE)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.app_text_primary'))
            // 显式左对齐：layoutWeight 下标题会视觉居中，与右侧小字错位
            .textAlign(TextAlign.Start)
            .layoutWeight(1)
          if (this.showTrailing) {
            Text(this.titleTrailing)
              .fontSize(WearMetrics.FOOTNOTE_SIZE)
              .fontColor($r('app.color.app_text_tertiary'))
          }
        }
        .width('100%')
        .padding({ left: WearMetrics.PAGE_PAD_H, right: WearMetrics.PAGE_PAD_H, top: 4 })
      }

      Column() {
        this.content()
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .padding(0)
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
