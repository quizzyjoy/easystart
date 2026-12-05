import { WearMetrics } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';

/** 一条触觉语义。 */
class HapticChip {
  semantic: WearHapticSemantic = WearHapticSemantic.BEAT;
  label: string = '';
  detail: string = '';

  constructor(semantic: WearHapticSemantic, label: string, detail: string) {
    this.semantic = semantic;
    this.label = label;
    this.detail = detail;
  }
}

/**
 * 触感测试页（`wear.haptic`）—— **重构版**：一屏一个主操作。
 *
 * 旧版是"5 条语义列表 + 当前选中行"，在圆屏上挤成一列、每条只有 38vp 高，
 * 既不好点、也看不出"这是手表的触觉语言"。重构为三段：
 *
 * ```
 *   当前语义（大字 + 节奏说明）
 *        ⬤  ← 大圆按钮：点一下按当前语义震（按下缩到 0.92 并有回弹）
 *   [结果][达标][完成][警告][轻点]  ← 5 个 chip 横排切换语义
 * ```
 *
 * 语义切换走 chip（不走表冠）：手表上表冠用于滚动，触感页没有滚动内容，
 * 用横排 chip 更直接；点圆按钮只震、不改语义，避免"想试某一档却越点越乱"。
 */
@ComponentV2
export struct WearHapticPage {
  @Local current: HapticChip = new HapticChip(WearHapticSemantic.RESULT, '结果', '25ms ×2');
  @Local chips: HapticChip[] = [];
  /** 按下态（缩放动画用）。 */
  @Local pressing: boolean = false;
  /** 最近一次触发的震动次数（视觉反馈，避免"点了没反应"的错觉）。 */
  @Local firedCount: number = 0;

  aboutToAppear(): void {
    this.chips = [
      new HapticChip(WearHapticSemantic.RESULT, '结果', '25ms ×2 / 间隔 70ms'),
      new HapticChip(WearHapticSemantic.ACHIEVE, '达标', '40ms ×1'),
      new HapticChip(WearHapticSemantic.FINISH, '完成', '30ms ×3 / 间隔 90ms'),
      new HapticChip(WearHapticSemantic.WARN, '警告', '120ms + 80ms'),
      new HapticChip(WearHapticSemantic.BEAT, '轻点', '18ms ×1')
    ];
    this.current = this.chips[0];
  }

  private fireCurrent(): void {
    WearableHaptics.fire(this.current.semantic);
    this.firedCount = this.firedCount + 1;
  }

  /** 语义 chip。 */
  @Builder
  chip(item: HapticChip) {
    Text(item.label)
      .fontSize(WearMetrics.FOOTNOTE_SIZE)
      .fontWeight(this.current.semantic === item.semantic ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(this.current.semantic === item.semantic ? $r('app.color.app_text_on_brand') :
        $r('app.color.app_text_secondary'))
      .backgroundColor(this.current.semantic === item.semantic ? $r('app.color.qj_brand') :
        $r('app.color.app_fill_subtle'))
      .height(28)
      .padding({ left: 10, right: 10 })
      .borderRadius(14)
      .onClick((): void => {
        this.current = item;
      })
  }

  build() {
    Column({ space: 6 }) {
      // 当前语义
      Text(this.current.label)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.app_text_primary'))
      Text(this.current.detail)
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontColor($r('app.color.app_text_tertiary'))

      // 大圆按钮：一屏一个主操作
      Stack() {
        Circle()
          .width(112)
          .height(112)
          .fill($r('app.color.qj_brand'))
        SymbolGlyph($r('sys.symbol.waveform'))
          .fontSize(40)
          .fontColor([$r('app.color.app_text_on_brand')])
      }
      .width(112)
      .height(112)
      .scale({ x: this.pressing ? 0.92 : 1, y: this.pressing ? 0.92 : 1 })
      .animation({ duration: 120, curve: Curve.EaseOut })
      .onTouch((event: TouchEvent): void => {
        if (event.type === TouchType.Down) {
          this.pressing = true;
        } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
          this.pressing = false;
          if (event.type === TouchType.Up) {
            this.fireCurrent();
          }
        }
      })
      .margin({ top: 4, bottom: 2 })

      Text(this.firedCount > 0 ? `已触发 ${this.firedCount} 次` : '点圆钮按当前语义震动')
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontColor($r('app.color.app_text_tertiary'))

      // 语义 chips：横排可滚（5 个在 233vp 内放不下，允许左右滑）
      Scroll() {
        Row({ space: 6 }) {
          ForEach(this.chips, (item: HapticChip) => {
            this.chip(item)
          }, (item: HapticChip): string => 'chip-' + item.semantic)
        }
        .padding({ left: 12, right: 12 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
      .width('100%')
      .height(32)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 18, right: 18, top: 0, bottom: 14 })
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
