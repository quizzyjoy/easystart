import { CommonButton, ButtonVariant } from '@easystart/app-component';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, UiMetrics, WindowAdapter } from '@quizzyjoy/platform';
import { SimpleDataSource } from '../data/ListDataSource';

/** 瀑布流卡片：高度按 index 造出「错落」效果（真数据里通常是图片原始比例）。 */
class FlowCard {
  readonly title: string;
  /**
   * FlowItem 的主轴尺寸（纵向即高度，vp）。
   *
   * 用**固定高度**而不是 aspectRatio：官方文档明确「FlowItem 主轴大小在显示后发生变化时，
   * WaterFlow 会清理受影响的布局信息并重算，表现为位置跳动」，并建议「保持 FlowItem 主轴大小稳定」。
   * aspectRatio 会让高度随列宽变化，切列时必然跳。官方示例 1 就是 `.height(固定值)`。
   */
  readonly height: number;

  constructor(title: string, height: number) {
    this.title = title;
    this.height = height;
  }
}

/**
 * 瀑布流布局示例（独立页，v3.80）。
 *
 * 【为什么单独成页】WaterFlow 有三个必须同时满足的前提，任何一个漏了都表现为"看不出效果"或"不滚动"：
 * 1. 自身要有**确定高度**（`height` 或 `layoutWeight`），否则和 Grid 一样塌成 0；
 * 2. `FlowItem` 的高度必须由 `aspectRatio` / `itemConstraintSize` 给定，交给内容撑会把相邻列拉垮；
 * 3. 列数用 `columnsTemplate('repeat(N, 1fr)')` 随宽度切换，切列时数据源不要重建。
 *
 * 全仓此前 `WaterFlow` 零覆盖，本页是唯一可照抄的实现。
 */
@ComponentV2
export struct LayoutWaterFlowView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 列数（2 / 3 / 4，按容器宽度切换） */
  @Local columns: number = 2;
  /** 列表容器实际宽度（vp），onAreaChange 回填（B02-UI-001）。 */
  @Local containerW: number = 0;
  /** 用户手动点过列数按钮后，容器宽变化不再覆盖其选择。 */
  @Local manualColumns: boolean = false;
  /** 数据条数 */
  @Local count: number = 40;
  /** 是否开启 SLIDING_WINDOW（切列不重建，滚动更顺） */
  @Local sliding: boolean = true;

  private source: SimpleDataSource = new SimpleDataSource();
  /** 卡片元数据（与数据源同步维护） */
  private cards: FlowCard[] = [];

  aboutToAppear(): void {
    // 初始列数按**容器可用宽**定（列表尚未布局时回落窗口宽）；
    // 之后容器宽变化且用户未手动选择时自动跟随，手动选择则保留（B02-UI-001）。
    this.columns = this.columnsForWidth(this.currentWidth());
    this.refill(this.count);
  }

  /** 当前可用宽度：优先用 onAreaChange 回填的容器宽，未布局时回落窗口宽。 */
  private currentWidth(): number {
    return this.containerW > 0 ? this.containerW : this.breakpoint.windowWidthVp;
  }

  /** 容器宽变化：回填宽度，未手动选择时重算列数（旋转 / 折叠 / 分屏都会走到）。 */
  private onContainerResize(width: number): void {
    if (width <= 0 || Math.abs(width - this.containerW) < 0.5) {
      return;
    }
    this.containerW = width;
    if (!this.manualColumns) {
      this.columns = this.columnsForWidth(width);
    }
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  /** 列数按**容器宽度**分档：瀑布流卡片最窄 ~140vp 才不至于标题挤成两行。 */
  private columnsForWidth(widthVp: number): number {
    if (widthVp < 480) {
      return 2;
    }
    if (widthVp < 760) {
      return 3;
    }
    return 4;
  }

  private refill(count: number): void {
    this.count = count;
    const next: FlowCard[] = [];
    // 用 3 档比例造错落：1:0.75 / 1:1 / 1:1.4
    const heights: number[] = [150, 110, 200];
    for (let i = 0; i < count; i++) {
      next.push(new FlowCard(`卡片 ${i + 1}`, heights[i % 3]));
    }
    this.cards = next;
    this.source.reset(count, '卡片');
  }

  /** 切换列数（同时演示"切列不重建数据源"）。 */
  private setColumns(n: number): void {
    this.manualColumns = true;
    this.columns = n;
  }

  @Builder
  sectionTitle(text: string) {
    Text(text)
      .fontSize(AppFontSize.TITLE_SM)
      .fontWeight(AppFontWeight.MEDIUM)
      .fontColor($r('app.color.app_text_primary'))
      .width('100%')
      .margin({ top: AppSpacing.SM, bottom: AppSpacing.XS })
  }

  @Builder
  tip(text: string) {
    Text(text)
      .fontSize(AppFontSize.CAPTION)
      .fontColor($r('app.color.app_text_tertiary'))
      .width('100%')
  }

  @Builder
  flowItem(index: number) {
    Column({ space: AppSpacing.XXS }) {
      // 文字先渲染（固定高度），占位块用 layoutWeight 吃掉剩余——反过来写会把文字压成 0 行
      Text(this.cardTitle(index))
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_secondary'))
        .maxLines(1)
        .height(16)
        .width('100%')
      // 占位块不再是一片灰：按 index 轮转 3 种强调色 + 居中显示比例，
      // 这样「三档不等高」在视觉上能立刻看出来（v3.89）。
      Stack() {
        Text(`${this.cards.length > index ? this.cards[index].height : 150}h`)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_on_brand'))
      }
      .width('100%')
      .layoutWeight(1)
      .borderRadius(AppRadius.SM)
      .backgroundColor(this.toneFor(index))
    }
    .width('100%')
    .height('100%')
    .padding(AppSpacing.SM)
    .borderRadius(AppRadius.MD)
    .backgroundColor($r('app.color.app_bg_card'))
  }

  /** 标题取值（越界兜底，避免 LazyForEach 预取到未填充索引时出现空串）。 */
  /**
   * 三档强调色轮转（只用于视觉区隔三档高度，不参与布局）。
   *
   * 注意：`Resource` **不能放进数组**再取——会解析成默认蓝（同 `introImage` 的老坑）。
   * 必须 inline 三元，让每个 `$r()` 在编译期独立确定。
   */
  private toneFor(index: number): Resource {
    const m: number = index % 3;
    if (m === 0) {
      return $r('app.color.qj_brand');
    }
    if (m === 1) {
      return $r('app.color.app_bg_page_deep');
    }
    return $r('app.color.app_text_tertiary');
  }

  private cardTitle(index: number): string {
    if (index < this.cards.length) {
      return this.cards[index].title;
    }
    return `卡片 ${index + 1}`;
  }

  build() {
    Scroll() {
      Column({ space: AppSpacing.MD }) {
        Text('WaterFlow + LazyForEach：等高用 Grid、不等高才用瀑布流。本页用三档比例造错落，列数按容器宽度 2/3/4 切换。')
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_secondary'))
          .width('100%')

        this.sectionTitle('列数切换')

        Flex({ wrap: FlexWrap.Wrap, space: UiMetrics.uniformFlexSpace(AppSpacing.SM) }) {
          CommonButton({
            text: '2 列',
            variant: this.columns === 2 ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
            onAction: (): void => {
              this.setColumns(2);
            }
          })
          CommonButton({
            text: '3 列',
            variant: this.columns === 3 ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
            onAction: (): void => {
              this.setColumns(3);
            }
          })
          CommonButton({
            text: '4 列',
            variant: this.columns === 4 ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
            onAction: (): void => {
              this.setColumns(4);
            }
          })
          CommonButton({
            text: this.sliding ? 'SLIDING_WINDOW：开' : 'SLIDING_WINDOW：关',
            variant: this.sliding ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
            onAction: (): void => {
              this.sliding = !this.sliding;
            }
          })
        }
        .width('100%')

        this.tip(`当前 ${this.columns} 列 · ${this.count} 条 · layoutMode=${this.sliding ? 'SLIDING_WINDOW' : 'ALWAYS_TOP_DOWN'}（切列不重建数据源）`)

        this.sectionTitle('瀑布流')

        // 关键：WaterFlow 自身必须有确定高度
        // layoutMode 是**构造参数**（WaterFlowOptions 字段），不是链式修饰器
        WaterFlow({
          layoutMode: this.sliding ? WaterFlowLayoutMode.SLIDING_WINDOW : WaterFlowLayoutMode.ALWAYS_TOP_DOWN
        }) {
          LazyForEach(this.source, (item: string, index: number) => {
            FlowItem() {
              this.flowItem(index)
            }
            // 关键 1（官方示例 1 第一行）：FlowItem 必须 .width('100%')。
            // 少了它，FlowItem 宽度由内容撑开，内部 width('100%') 会按 WaterFlow 整宽解析，
            // 结果每个卡片都撑成整宽、互相遮挡并向右溢出。
            .width('100%')
            // 关键 2：主轴尺寸用**固定 height**，不用 aspectRatio（后者随列宽变化会跳位）。
            .height(this.cards.length > index ? this.cards[index].height : 150)
          }, (item: string, index: number): string => `wf-${index}`)
        }
        .columnsTemplate(this.columnsTemplate())
        .columnsGap(AppSpacing.SM)
        .rowsGap(AppSpacing.SM)
        .cachedCount(4)
        .width('100%')
        .height(520)
        .borderRadius(AppRadius.MD)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        // 列数由容器宽驱动（B02-UI-001）：用户手动点过列数按钮后置 manualColumns，
        // 容器宽变化不再覆盖其选择，避免“点了 4 列没反应”。

        this.sectionTitle('照抄要点')

        Text('1. WaterFlow 必须给确定高度（height 或 layoutWeight），否则塌成 0；\n2. FlowItem 主轴尺寸用**固定 height**，不要用 aspectRatio——它随列宽变化会让切列时跳位（官方「保持主轴大小稳定」）；\n3. 列数用 columnsTemplate(\'1fr \'.repeat(N))，一个决定源；\n4. 切列时不要重建数据源，配 layoutMode(SLIDING_WINDOW) 更顺；\n5. 数据源必须是 IDataSource（LazyForEach 契约），别传数组；\n6. WaterFlow 不支持编辑模式与子元素拖动。')
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')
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
      .onAreaChange((_old: Area, area: Area): void => {
        this.onContainerResize(Number(area.width));
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  /** 官方写法：`'1fr '.repeat(n)`（每份 1fr 后带空格，n 份等宽）。 */
  private columnsTemplate(): string {
    return '1fr '.repeat(this.columns);
  }
}
