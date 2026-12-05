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

        // 并排两栏**同时渲染**：左边用 start/end、右边用 left/right，同样的 24/8 数值。
        // RTL 下 left 栏的 24 仍在左侧、start 栏的 24 跑到右侧——差异一眼可见。
        // 原来用 toggle 只显示其中一个，切换前后看到的是同一个位置，所以「看不出区别」。
        Row({ space: AppSpacing.SM }) {
          Column({ space: AppSpacing.XS }) {
            Text('padding start: 24 / end: 8')
              .fontSize(AppFontSize.CAPTION)
              .fontWeight(AppFontWeight.MEDIUM)
              .fontColor($r('app.color.qj_brand'))
              .width('100%')
            // 关键：LocalizedPadding 的 start/end 跟随**该组件自身**的 direction；
            // 不设 direction 就跟随系统方向（本机是 LTR），start 会被当 left。
            // 所以 padding 与 direction 必须挂在同一个 Row 上。
            Row() {
              Row()
                .width('100%')
                .height(20)
                .borderRadius(AppRadius.SM)
                .backgroundColor($r('app.color.qj_brand'))
            }
            .width('100%')
            .padding({
              start: LengthMetrics.vp(24),
              end: LengthMetrics.vp(8),
              top: LengthMetrics.vp(10),
              bottom: LengthMetrics.vp(10)
            } as LocalizedPadding)
            .backgroundColor($r('app.color.app_bg_card'))
            .borderRadius(AppRadius.MD)
            .direction(this.dir())
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: AppSpacing.XS }) {
            Text('padding left: 24 / right: 8')
              .fontSize(AppFontSize.CAPTION)
              .fontWeight(AppFontWeight.MEDIUM)
              .fontColor($r('app.color.app_text_secondary'))
              .width('100%')
            Row() {
              Row()
                .width('100%')
                .height(20)
                .borderRadius(AppRadius.SM)
                .backgroundColor($r('app.color.app_text_tertiary'))
            }
            .width('100%')
            // left/right 是绝对方向：同样设了 direction(this.dir()) 也纹丝不动
            .padding({ left: 24, right: 8, top: 10, bottom: 10 })
            .backgroundColor($r('app.color.app_bg_card'))
            .borderRadius(AppRadius.MD)
            .direction(this.dir())
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(AppSpacing.SM)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        // 整个对比区跟随方向：RTL 下 start/end 那栏会跑到左边、left/right 那栏跑到右边，
        // 而内部 padding 的落点差异保持不变 —— 这正是要让人看到的对比（B02-UI-005）。
        .direction(this.dir())
        .alignItems(VerticalAlign.Top)

        // margin 同样的对比（margin 也属于「必须用 start/end」的清单）
        Row({ space: AppSpacing.SM }) {
          Column({ space: 2 }) {
            Text('margin start: 24')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.qj_brand'))
              .width('100%')
            Row()
              .width('100%')
              .height(24)
              .backgroundColor($r('app.color.qj_brand'))
              .margin({ start: LengthMetrics.vp(24), end: LengthMetrics.vp(0) } as LocalizedMargin)
              .direction(this.dir())
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)

          Column({ space: 2 }) {
            Text('margin left: 24')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_secondary'))
              .width('100%')
            Row()
              .width('100%')
              .height(24)
              .backgroundColor($r('app.color.app_text_tertiary'))
              .margin({ left: 24, right: 0 })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding(AppSpacing.SM)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .alignItems(VerticalAlign.Top)

        // ── 块 3：textAlign(Start) 跟着方向走 ─────────────────
        this.sectionTitle('3 · textAlign(Start) 的方向依赖',
          'Direction 决定字符顺序，TextAlign 决定整块文本在容器里的落位；textAlign=Start 时 LTR 靠左、RTL 靠右。')

        Column({ space: AppSpacing.XS }) {
          // 关键：textAlign 的落位按**文本组件自身**的 direction 解析。
          // 原来把 direction 挂在外层 Column 上（官方明确 Column 不生效），
          // 所以两种模式下 Start 都按系统 LTR 靠左，切换看不出区别。
          Text(`textAlign(Start) · 当前 ${this.dirLabel()}`)
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
            .textAlign(TextAlign.Start)
            .direction(this.dir())
          Text('textAlign(End)')
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
            .textAlign(TextAlign.End)
            .direction(this.dir())
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .alignItems(HorizontalAlign.Start)

        // ── 块 4：Unicode 双向算法 ────────────────────────────
        this.sectionTitle('4 · 双向算法 Unicode Bidi',
          '强字符（中文 LTR / 阿拉伯 RTL）决定方向；弱字符（数字）不影响邻居；中性字符（标点空格）继承最近的强字符，附近没有才用全局方向。')

        Column({ space: AppSpacing.XS }) {
          // 原来硬编码 Direction.Rtl，切换开关不会变；改成跟随 this.dir()
          Text($r('app.string.layout_rtl_bidi_sample'))
            .fontSize(AppFontSize.BODY)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
            .direction(this.dir())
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
