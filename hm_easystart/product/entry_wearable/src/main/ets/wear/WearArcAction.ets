import { LengthMetrics, LengthUnit, ColorMetrics, ArcButton, ArcButtonOptions, ArcButtonPosition, ArcButtonStyleMode } from '@kit.ArkUI';
import { WearMetrics } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';

/**
 * 圆屏边缘按钮封装（抄 EasyTools `WearArcAction`）。
 *
 * 为什么用弧钮而不是矩形按钮：弧钮顺着圆的边缘弯曲，比在圆里塞一个矩形更贴合表盘形态，
 * 点击区落在弧上、拇指更容易落到。EasyRandom 的隐私页就是「顶部拒绝 / 底部同意」两个弧钮。
 *
 * 参数：
 * - `edge`：0 = 顶部边缘，1 = 底部边缘（用数字避免在 @Param 里传枚举）；
 * - `emphasized`：true = 主操作（实心品牌色），false = 次操作（浅色底）。
 */
@ComponentV2
export struct WearArcAction {
  @Param label: ResourceStr = '';
  /** 0 = 顶部边缘，1 = 底部边缘。 */
  @Param edge: number = 0;
  /** true = 主操作（EMPHASIZED_LIGHT 实心），false = 次操作（CUSTOM 半透明）。 */
  @Param emphasized: boolean = false;
  @Param onTap: () => void = (): void => {
  };

  private arcPosition(): ArcButtonPosition {
    return this.edge === 1 ? ArcButtonPosition.BOTTOM_EDGE : ArcButtonPosition.TOP_EDGE;
  }

  build() {
    ArcButton({
      options: new ArcButtonOptions({
        label: this.label,
        position: this.arcPosition(),
        styleMode: this.emphasized ? ArcButtonStyleMode.EMPHASIZED_LIGHT : ArcButtonStyleMode.CUSTOM,
        backgroundColor: this.emphasized ? ColorMetrics.resourceColor($r('app.color.qj_brand'))
          : ColorMetrics.resourceColor($r('app.color.app_fill_subtle')),
        fontColor: this.emphasized ? ColorMetrics.resourceColor($r('app.color.app_text_on_brand'))
          : ColorMetrics.resourceColor($r('app.color.app_text_primary')),
        fontSize: new LengthMetrics(WearMetrics.ARC_LABEL_SIZE, LengthUnit.FP),
        onClick: (): void => {
          WearableHaptics.fire(WearHapticSemantic.BEAT);
          this.onTap();
        }
      })
    })
  }
}
