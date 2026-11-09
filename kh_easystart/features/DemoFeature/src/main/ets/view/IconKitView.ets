import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';

/**
 * 图标处理（v0.1 kh 分支：分层图标合成能力降级）。
 *
 * 【降级原因】原实现依赖华为 UI Design Kit 的分层图标合成接口
 * （`SystemCapability.UIDesign.Core`）把 `layered_image.json` 的 foreground + background
 * 合成为一张圆角位图。OpenHarmony SDK 23 的 `ets/kits/` 下**没有对应 kit 的 d.ts**，
 * 该能力整块不可用，因此本页改为**普通图标渲染**：
 * - 渲染 `$r('app.media.foreground')`，按 48 / 72 / 96vp 三档尺寸各一张；
 * - 圆角底 + 描边用 ArkUI 通用属性自绘（与原实现的等效画法一致）；
 * - 页面顶部明确写出「当前平台不支持分层图标合成」，不让用户对着一张白图猜原因。
 *
 * 【不崩保证】原实现的三条调用路径（同步单张 / 异步单张 / 批量）已整体移除，
 * 页面不再持有任何 `PixelMap` 状态，因此不存在「返回 null 后 Image 空指针」的路径；
 * 素材说明区保留，fork 后换图仍然只改资源、不改代码。
 */

/** 降级说明文案（页面主文案，也是用户可见的唯一"错误"提示）。 */
const UNSUPPORTED_HINT: string = '当前平台不支持分层图标合成';

@ComponentV2
export struct IconKitView {
  @Local theme: UiThemeManager = UiThemeManager.getInstance();
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  build() {
    Scroll() {
      Column({ space: DesignToken.sectionSpacing() }) {
        // —— 能力说明（含降级原因）——
        Column({ space: AppSpacing.XS }) {
          Text('图标处理')
            .fontSize(AppFontSize.BODY)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
          Text(UNSUPPORTED_HINT)
            .fontSize(AppFontSize.BODY_SM)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
          Text('原来由系统把前景图与背景图合成为一张圆角图标位图（size 控尺寸、hasBorder 加外描边）；' +
            '本平台没有该合成能力，改为下面的普通图标渲染，尺寸与外观层级保持不变。')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.XL)
        .backgroundColor($r('app.color.app_bg_card'))

        // —— 普通图标渲染：三档尺寸（对应原 48 / 72 / 96vp）——
        Column({ space: AppSpacing.MD }) {
          Text('普通图标渲染（48 / 72 / 96vp）')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')

          Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
            this.plainIcon(48)
            this.plainIcon(72)
            this.plainIcon(96)
          }
          .width('100%')

          Text('取图方式：$r(\'app.media.foreground\')；圆角 22%、品牌色底、1vp 描边由通用属性自绘。' +
            '若需要更小体积，可只保留一张源图，尺寸由 Image 的 width/height 缩放。')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(AppSpacing.LG)
        .borderRadius(AppRadius.XL)
        .backgroundColor($r('app.color.app_bg_card'))

        // —— 分层素材说明（素材仍随包，换图只需替换资源）——
        Column({ space: AppSpacing.XS }) {
          Text('分层素材来源')
            .fontSize(AppFontSize.BODY_SM)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
          Text('AppScope/resources/base/media/layered_image.json（background.png + foreground.png）。' +
            '本平台只渲染 foreground；fork 时替换这几份素材即可，渲染代码不用改。')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.XL)
        .backgroundColor($r('app.color.app_bg_card'))
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.LG,
        bottom: DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp)
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  /** 普通图标渲染：前景图叠圆角底 + 描边，尺寸沿用原实现的三档值。 */
  @Builder
  plainIcon(size: number) {
    Column({ space: AppSpacing.XS }) {
      Stack() {
        Image($r('app.media.foreground'))
          .width(size * 0.62)
          .height(size * 0.62)
          .objectFit(ImageFit.Contain)
      }
      .width(size)
      .height(size)
      .borderRadius(size * 0.22)
      .border({ width: 1, color: $r('app.color.app_divider') })
      .backgroundColor(this.theme.brandColor())

      Text(`${size}`)
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_tertiary'))
    }
    .margin({ right: AppSpacing.LG, bottom: AppSpacing.SM })
  }
}
