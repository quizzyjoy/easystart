import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { LengthMetrics } from '@kit.ArkUI';

/**
 * RTL 与双向文本示例（v3.90 按官方规格重做）。
 *
 * 依据（已核对官方文档）：
 * - `ts-universal-attributes-location`：`direction` 设置「当前组件绘制区域内**主轴方向**上的布局」，
 *   **在 Column 组件上不生效**；`auto` 按系统语言方向。→ 这解释了 v3.86 首版只改对一半的原因。
 * - `arkts-internationalization`（UI 国际化）：镜像生效条件（direction=Rtl，或 auto + 系统 RTL）、
 *   已默认适配的组件清单、三类需手动换 `Localized*` 入参的属性、Unicode 双向算法三原则。
 *
 * 六块，每块对应文档里一条**最容易写错**的规则：
 * 1. direction 只在有主轴的容器上生效——挂到 Column 上等于没写（正反例并排）；
 * 2. 系统当前方向可读（Environment 的 layoutDirection）；
 * 3. padding/margin 的 left/right **不镜像**，必须 start/end；
 * 4. textAlign(Start) 跟着方向走（LTR 靠左 / RTL 靠右）；
 * 5. Unicode 双向算法的强/弱/中性字符；
 * 6. 哪些组件已默认适配、哪些属性必须手动改、哪些根本不支持。
 */
@ComponentV2
export struct RtlSampleView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 演示块 1：RTL 开关。 */
  @Local rtlOn: boolean = true;
  /** 演示块 3：Start/End 与 Left/Right 对照。 */
  @Local useLogical: boolean = true;

  /** 系统当前布局方向（@ComponentV2 不支持 @StorageProp，改从 AppStorage 读）。 */
  @Local systemDir: LayoutDirection = LayoutDirection.LTR;

  aboutToAppear(): void {
    const d: LayoutDirection | undefined = AppStorage.get<LayoutDirection>('layoutDirection');
    this.systemDir = d === undefined ? LayoutDirection.LTR : d;
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  private dir(): Direction {
    return this.rtlOn ? Direction.Rtl : Direction.Ltr;
  }

  private dirLabel(): string {
    return this.rtlOn ? 'Direction.Rtl' : 'Direction.Ltr';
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

  build() {
    Scroll() {
      Column({ space: AppSpacing.SM }) {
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

        // 顶部：当前系统方向 + 手动方向开关
        Row({ space: AppSpacing.SM }) {
          Text(`系统方向：${this.systemDir === LayoutDirection.RTL ? 'RTL' : 'LTR'}`)
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .layoutWeight(1)
          Toggle({ type: ToggleType.Switch, isOn: this.rtlOn })
            .onChange((on: boolean): void => {
              this.rtlOn = on;
            })
          Text(this.dirLabel())
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.qj_brand'))
        }
        .width('100%')
        .padding(AppSpacing.SM)
        .borderRadius(AppRadius.MD)
        .backgroundColor($r('app.color.app_bg_card'))

        // ── 块 1：direction 生效范围（关键）─────────────────
        this.sectionTitle('1 · direction 生效范围（关键）',
          '官方原文：direction 设置「组件绘制区域内主轴方向上的布局」，且**在 Column 组件上不生效**。所以同一份 direction 加在 Row 上会反转、加在 Column 上等于没写。')

        Column({ space: AppSpacing.XS }) {
          Text(`Row + .direction()  → 生效：胶囊顺序会反转`)
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
          Row({ space: AppSpacing.XS }) {
            ForEach([1, 2, 3], (n: number) => {
              Text(`${n}`)
                .fontSize(AppFontSize.BODY_SM)
                .fontColor($r('app.color.app_text_on_brand'))
                .backgroundColor($r('app.color.qj_brand'))
                .borderRadius(AppRadius.FULL)
                .padding({
                  left: AppSpacing.MD,
                  right: AppSpacing.MD,
                  top: AppSpacing.XS,
                  bottom: AppSpacing.XS
                })
            }, (n: number): string => `row-chip-${n}`)
          }
          .width('100%')
          .justifyContent(FlexAlign.Start)
          .direction(this.dir())
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .alignItems(HorizontalAlign.Start)

        Column({ space: AppSpacing.XS }) {
          Text(`Column + .direction()  → 不生效（官方明确，保留作反例）`)
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
          // 里面这个 Row 才是真正决定顺序的层；外层 Column 的 direction 被官方文档判定无效
          Row({ space: AppSpacing.XS }) {
            ForEach([1, 2, 3], (n: number) => {
              Text(`${n}`)
                .fontSize(AppFontSize.BODY_SM)
                .fontColor($r('app.color.app_text_secondary'))
                .backgroundColor($r('app.color.app_bg_card'))
                .borderRadius(AppRadius.FULL)
                .padding({
                  left: AppSpacing.MD,
                  right: AppSpacing.MD,
                  top: AppSpacing.XS,
                  bottom: AppSpacing.XS
                })
            }, (n: number): string => `col-chip-${n}`)
          }
          .width('100%')
          .justifyContent(FlexAlign.Start)
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .alignItems(HorizontalAlign.Start)

        // ── 块 2：start/end 才是镜像正确的入参 ─────────────────
        this.sectionTitle('2 · start/end vs left/right',
          'padding / margin / borderWidth / position / offset 的 left/right 是绝对方向、**不镜像**；要镜像必须换 start/end（Localized* 入参类型）。切换开关看内边距落点。')

        Row({ space: AppSpacing.SM }) {
          Text('用 start/end')
            .fontSize(AppFontSize.CAPTION)
            .fontColor(this.useLogical ? $r('app.color.qj_brand') : $r('app.color.app_text_tertiary'))
          Toggle({ type: ToggleType.Switch, isOn: this.useLogical })
            .onChange((on: boolean): void => {
              this.useLogical = on;
            })
          Text('用 left/right')
            .fontSize(AppFontSize.CAPTION)
            .fontColor(this.useLogical ? $r('app.color.app_text_tertiary') : $r('app.color.qj_brand'))
        }
        .width('100%')

        Column() {
          if (this.useLogical) {
            Text('start 内边距 24 · end 内边距 8（RTL 下 start 落在右侧）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_primary'))
              .width('100%')
              .padding({
                start: LengthMetrics.vp(24),
                end: LengthMetrics.vp(8),
                top: LengthMetrics.vp(10),
                bottom: LengthMetrics.vp(10)
              } as LocalizedPadding)
              .backgroundColor($r('app.color.app_bg_card'))
              .borderRadius(AppRadius.MD)
          } else {
            Text('left 内边距 24 · right 内边距 8（RTL 下纹丝不动）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_primary'))
              .width('100%')
              .padding({ left: 24, right: 8, top: 10, bottom: 10 })
              .backgroundColor($r('app.color.app_bg_card'))
              .borderRadius(AppRadius.MD)
          }
        }
        .width('100%')
        .padding(AppSpacing.SM)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .alignItems(HorizontalAlign.Start)

        // ── 块 3：textAlign(Start) 跟着方向走 ─────────────────
        this.sectionTitle('3 · textAlign(Start) 的方向依赖',
          'Direction 决定字符顺序，TextAlign 决定整块文本在容器里的落位；textAlign=Start 时 LTR 靠左、RTL 靠右。')

        Column({ space: AppSpacing.XS }) {
          Text(`textAlign(Start) · 当前 ${this.dirLabel()}`)
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
            .textAlign(TextAlign.Start)
          Text('textAlign(End)')
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
            .textAlign(TextAlign.End)
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .direction(this.dir())
        .alignItems(HorizontalAlign.Start)

        // ── 块 4：Unicode 双向算法 ────────────────────────────
        this.sectionTitle('4 · 双向算法 Unicode Bidi',
          '强字符（中文 LTR / 阿拉伯 RTL）决定方向；弱字符（数字）不影响邻居；中性字符（标点空格）继承最近的强字符，附近没有才用全局方向。')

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

        // ── 块 5：哪些要自己适配 ──────────────────────────────
        this.sectionTitle('5 · 哪些要自己适配',
          '下面这些组件与属性官方已默认适配镜像（direction=Rtl 或 auto + 系统 RTL 即生效）；其余必须按 start/end 改写。')

        Column({ space: AppSpacing.XS }) {
          Text('已默认适配（可直接用）')
            .fontSize(AppFontSize.CAPTION)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.qj_brand'))
            .width('100%')
          Text('Row / Column / Flex / Stack / Text / List / Grid / WaterFlow / Swiper / Tabs / Navigation / NavDestination / Slider / Toggle / TextInput / Search / Select / Progress / Rating')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')

          Divider().margin({ top: AppSpacing.XS, bottom: AppSpacing.XS })

          Text('必须手动改成 start/end')
            .fontSize(AppFontSize.CAPTION)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
          Text('padding / margin / borderWidth / borderColor / borderRadius / position / markAnchor / offset / alignRules —— 用 LocalizedPadding / LocalizedMargin / LocalizedEdges / LocalizedPosition 等入参类型')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')

          Divider().margin({ top: AppSpacing.XS, bottom: AppSpacing.XS })

          Text('不支持镜像')
            .fontSize(AppFontSize.CAPTION)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
          Text('XComponent 完全不支持；Canvas 只有文本绘制支持，且要监听 usual.event.LOCALE_CHANGED 自行重绘、把 context.direction 设为 inherit')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .alignItems(HorizontalAlign.Start)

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
