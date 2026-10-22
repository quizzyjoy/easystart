import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';

/**
 * RTL（从右到左）布局示例（独立页，v3.86）。
 *
 * 补齐缺口 A6：本仓此前 `Direction.Rtl` 零命中。本页把「一个多语言应用必须处理好的四件事」
 * 逐个可看：
 * 1. **方向继承**：`Direction.Rtl` 容器会让子节点的 `Row` 主轴反转、`padding/margin` 的
 *    start/end 语义镜像——不需要为阿拉伯语写第二套布局；
 * 2. **双向文本混排**：同一段里混阿拉伯文与中文时，用 `TextDirection` / Unicode 隔离符
 *    保证标点不跳到错误的一侧；
 * 3. **镜像图标**：方向敏感图标（返回箭头、进度、列表）在 RTL 下要镜像，`Image.mirror(true)`
 *    或 `SymbolGlyph` 的方向敏感符号自行处理；纯图形图标（齿轮）不能镜像；
 * 4. **数字与单位**：阿拉伯语区常用东阿拉伯数字，日期/货币也需要本地化格式。
 *
 * 为什么不做「整个应用切 RTL」：本模板是中文为主的开发者工具，全局 RTL 会让页面大面积重排却
 * 没有真实阿拉伯语内容可读；这里用**局部 RTL 容器**演示正确写法，fork 后接阿拉伯语时把
 * `Direction.Rtl` 提到根容器即可。
 */
@ComponentV2
export struct RtlSampleView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 演示块 1：RTL 开关（关掉即回到 LTR，便于对比）。 */
  @Local rtlOn: boolean = true;
  /** 演示块 3：图标是否镜像。 */
  @Local mirrorIcons: boolean = true;

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  @Builder
  sectionTitle(title: string, hint: string) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(AppFontSize.TITLE_SM)
        .fontWeight(AppFontWeight.MEDIUM)
        .fontColor($r('app.color.app_text_primary'))
        .width('100%')
      Text(hint)
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_tertiary'))
        .width('100%')
    }
    .width('100%')
    .margin({ top: AppSpacing.LG, bottom: AppSpacing.SM })
    .alignItems(HorizontalAlign.Start)
  }

  /** 一块带边框的演示画布（内部方向由参数决定）。 */
  @Builder
  demoCard(direction: Direction, label: string) {
    Column({ space: AppSpacing.SM }) {
      Text(label)
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_secondary'))
        .width('100%')
        .textAlign(TextAlign.Start)

      Row({ space: AppSpacing.XS }) {
        // 三个带 start 标记的胶囊：RTL 下顺序会自动反转
        ForEach([1, 2, 3], (n: number) => {
          Text(`${n}`)
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.qj_brand'))
            .backgroundColor($r('app.color.app_bg_card'))
            .borderRadius(AppRadius.FULL)
            .padding({ left: AppSpacing.MD, right: AppSpacing.MD, top: AppSpacing.XS, bottom: AppSpacing.XS })
        }, (n: number): string => `rtl-chip-${n}`)
      }
      .width('100%')
      // start/end 语义：LTR 下 left/right，RTL 下自动镜像
      .justifyContent(FlexAlign.Start)
      // v3.89 修正：direction 挂在父 Column 上**不会**传给子 Row（Pura X Max 实测胶囊仍从左排），
      // 必须直接加在需要镜像的 Row 上。
      .direction(direction)
    }
    .width('100%')
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.LG)
    .backgroundColor($r('app.color.app_bg_page_deep'))
  }

  build() {
    Scroll() {
      Column({ space: AppSpacing.SM }) {
        // ── 页头 ─────────────────────────────────────────────
        Text($r('app.string.layout_rtl_heading'))
          .fontSize(AppFontSize.TITLE)
          .fontWeight(AppFontWeight.BOLD)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')

        Text($r('app.string.layout_rtl_intro'))
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_secondary'))
          .lineHeight(AppFontSize.BODY_SM * 1.6)
          .width('100%')

        // ── 块 1：方向继承 ───────────────────────────────────
        this.sectionTitle('1 · 方向继承 Direction',
          '同一个 Row，容器 direction 一变，主轴顺序与 start/end 内边距就自动镜像——不用写第二套布局。')

        Row({ space: AppSpacing.SM }) {
          Text('Direction.Ltr')
            .fontSize(AppFontSize.CAPTION)
            .fontColor(this.rtlOn ? $r('app.color.app_text_tertiary') : $r('app.color.qj_brand'))
          Toggle({ type: ToggleType.Switch, isOn: this.rtlOn })
            .onChange((on: boolean): void => {
              this.rtlOn = on;
            })
          Text('Direction.Rtl')
            .fontSize(AppFontSize.CAPTION)
            .fontColor(this.rtlOn ? $r('app.color.qj_brand') : $r('app.color.app_text_tertiary'))
        }
        .width('100%')

        this.demoCard(this.rtlOn ? Direction.Rtl : Direction.Ltr,
          this.rtlOn ? '当前 RTL：胶囊从右往左排，内边距在右侧先给' : '当前 LTR：胶囊从左往右排，内边距在左侧先给')

        // ── 块 2：双向文本混排 ───────────────────────────────
        this.sectionTitle('2 · 双向文本混排 bidi',
          '阿拉伯文与中文同段时，用 U+2067/U+2069（RLI/PDI）隔离，标点不会跳到错误的一侧。')

        Column({ space: AppSpacing.XS }) {
          Text($r('app.string.layout_rtl_bidi_sample'))
            .fontSize(AppFontSize.BODY)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
            .direction(Direction.Rtl)
            .textAlign(TextAlign.Start)

          Text($r('app.string.layout_rtl_bidi_hint'))
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .alignItems(HorizontalAlign.Start)

        // ── 块 3：镜像图标 ───────────────────────────────────
        this.sectionTitle('3 · 方向敏感图标 mirror',
          '方向敏感图标（返回箭头 / 进度 / 列表）在 RTL 下要翻转；SymbolGlyph 换用反向符号，Image 用 .mirror(true)。齿轮这类无方向图标不要翻转。')

        Row({ space: AppSpacing.SM }) {
          Text('镜像开')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
          Toggle({ type: ToggleType.Switch, isOn: this.mirrorIcons })
            .onChange((on: boolean): void => {
              this.mirrorIcons = on;
            })
        }
        .width('100%')

        Row({ space: AppSpacing.LG }) {
          Column({ space: AppSpacing.XS }) {
            // SymbolGlyph 没有 .mirror()：RTL 下按「换用反向符号」处理，
            // 只有 Image 资源才有 Image.mirror(true)。
            SymbolGlyph(this.mirrorIcons ? $r('sys.symbol.chevron_right') : $r('sys.symbol.chevron_left'))
              .fontSize(28)
              .fontColor([$r('app.color.qj_brand')])
            Text(this.mirrorIcons ? 'chevron_right' : 'chevron_left（RTL 方向）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .textAlign(TextAlign.Center)
              .width('100%')
          }
          .layoutWeight(1)

          Column({ space: AppSpacing.XS }) {
            SymbolGlyph($r('sys.symbol.gearshape'))
              .fontSize(28)
              .fontColor([$r('app.color.app_text_secondary')])
            Text('gearshape（镜像无意义）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .textAlign(TextAlign.Center)
              .width('100%')
          }
          .layoutWeight(1)
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .direction(Direction.Rtl)

        // ── 块 4：数字与格式 ─────────────────────────────────
        this.sectionTitle('4 · 数字与本地化格式',
          '阿拉伯语区常用东阿拉伯数字；日期/货币要走 Intl 而不是手拼字符串。')

        Column({ space: AppSpacing.XS }) {
          ForEach([
            '西阿拉伯数字 1234567890（多数场景）',
            '东阿拉伯数字 ١٢٣٤٥٦٧٨٩٠（ar-EG / ar-SA 常见）',
            '日期：2026年10月23日 / ٢٠٢٦年١٠月٢٣日',
            '金额：¥128.00 / ١٢٨٫٠٠ ر.س'
          ], (line: string) => {
            Text(line)
              .fontSize(AppFontSize.BODY_SM)
              .fontColor($r('app.color.app_text_secondary'))
              .width('100%')
          }, (line: string): string => `rtl-num-${line}`)
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .alignItems(HorizontalAlign.Start)

        // ── 小结 ─────────────────────────────────────────────
        Text($r('app.string.layout_rtl_footer'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .lineHeight(AppFontSize.CAPTION * 1.6)
          .width('100%')
          .margin({ top: AppSpacing.LG })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.MD,
        bottom: DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp)
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
