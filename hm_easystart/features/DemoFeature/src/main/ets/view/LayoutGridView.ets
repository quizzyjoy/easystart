import { CommonButton, ButtonVariant } from '@easystart/app-component';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, UiMetrics, WindowAdapter } from '@quizzyjoy/platform';

/** 假数据条数（20~40 之间，4 列时正好 6 行）。 */
const CELL_COUNT: number = 24;
/** 每格固定高度（vp）：给固定值而不是让内容撑，避免不同列高度不一致时抖动。 */
const CELL_HEIGHT: number = 72;

/**
 * 网格布局示例（v3.92 按 WaterFlow 页的模式重做）。
 *
 * 结构对齐瀑布流页：**顶部切列数 → 下方一整片假数据看响应式效果**，不再混入跨格 / 定位等
 * 高级话题（那些归「Grid 的三种形态」的说明文字，不占主视觉）。
 *
 * 关键点（每条都踩过）：
 * 1. `columnsTemplate('1fr '.repeat(n))` 是列数的唯一来源；
 * 2. `Grid` 在 `Scroll` 里**必须给确定高度**，否则塌成 0；
 * 3. 只设 `columnsTemplate` → 可滚；同时设 `rowsTemplate` → 定死不可滚；
 * 4. `GridItem` 自身给 `.width('100%')`，否则内容宽度基准会跑到 Grid 整宽（WaterFlow 的 `FlowItem` 同样坑）；
 * 5. 列数**只有一个决定源**（按钮），不要再用 `onAreaChange` 回填——那会把用户的选择覆盖掉。
 */
@ComponentV2
export struct LayoutGridView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

  /** 当前列数（唯一决定源：按钮 / 初始按断点）。 */
  @Local cols: number = 2;
  /** 不等宽列模式（官方示例：'1fr 2fr 1fr'）。 */
  @Local uneven: boolean = false;
  /** 网格容器实际宽度（vp），onAreaChange 回填（B02-UI-003）。 */
  @Local containerW: number = 0;
  /** 用户手动点过列数按钮后，容器宽变化不再覆盖其选择。 */
  @Local manualCols: boolean = false;

  aboutToAppear(): void {
    this.cols = this.colsForWidth(this.currentWidth());
  }

  /** 当前可用宽度：优先容器宽，未布局时回落窗口宽。 */
  private currentWidth(): number {
    return this.containerW > 0 ? this.containerW : this.breakpoint.windowWidthVp;
  }

  /** 按容器宽算列数：单格至少 120vp，2–4 列（B02-UI-003）。 */
  private colsForWidth(widthVp: number): number {
    if (widthVp <= 0) {
      return 2;
    }
    const count: number = Math.floor((widthVp + AppSpacing.SM) / (120 + AppSpacing.SM));
    return Math.min(4, Math.max(2, count));
  }

  private onContainerResize(width: number): void {
    if (width <= 0 || Math.abs(width - this.containerW) < 0.5) {
      return;
    }
    this.containerW = width;
    if (!this.manualCols) {
      this.cols = this.colsForWidth(width);
    }
  }

  private colTemplate(): string {
    if (this.uneven) {
      // 官方文档：'1fr 2fr 1fr' 是把父宽分 4 份，三列各占 1/2/1 份
      return '1fr 2fr 1fr';
    }
    return '1fr '.repeat(this.cols);
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  /** 假数据：序号 + 语义色（三色轮转，便于看清列的边界）。 */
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

  build() {
    Scroll() {
      Column({ space: AppSpacing.SM }) {
        Text($r('app.string.layout_grid_heading'))
          .fontSize(AppFontSize.TITLE)
          .fontWeight(AppFontWeight.BOLD)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')

        Text($r('app.string.layout_grid_intro'))
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_secondary'))
          .lineHeight(AppFontSize.BODY_SM * 1.6)
          .width('100%')

        // ── 列数切换（唯一的列数决定源）──────────────────
        Text('列数切换')
          .fontSize(AppFontSize.TITLE_SM)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')
          .margin({ top: AppSpacing.MD })

        Flex({ wrap: FlexWrap.Wrap, space: UiMetrics.uniformFlexSpace(AppSpacing.SM) }) {
          ForEach([2, 3, 4, 5], (n: number) => {
            CommonButton({
              text: `${n} 列`,
              variant: !this.uneven && this.cols === n ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
              onAction: (): void => {
                this.uneven = false;
                this.manualCols = true;
                this.cols = n;
              }
            })
          }, (n: number): string => `grid-col-${n}`)

          CommonButton({
            text: '不等宽 1fr 2fr 1fr',
            variant: this.uneven ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
            onAction: (): void => {
              this.uneven = !this.uneven;
            }
          })
        }
        .width('100%')

        Text(this.uneven
          ? `不等宽 3 列（1fr 2fr 1fr）· ${CELL_COUNT} 格 · 中间列占两倍宽`
          : `当前 ${this.cols} 列 · ${CELL_COUNT} 格 · columnsTemplate='${this.colTemplate().trim()}'`)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')

        // ── 网格本体：24 格假数据 ─────────────────────────
        Grid() {
          ForEach(this.cellIndexes(), (index: number) => {
            GridItem() {
              Column({ space: AppSpacing.XXS }) {
                Text(`#${index + 1}`)
                  .fontSize(AppFontSize.BODY_SM)
                  .fontWeight(AppFontWeight.MEDIUM)
                  .fontColor($r('app.color.app_text_primary'))
                Text(`${CELL_HEIGHT}w × 72h`)
                  .fontSize(AppFontSize.CAPTION)
                  .fontColor($r('app.color.app_text_tertiary'))
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .borderRadius(AppRadius.MD)
              .backgroundColor(this.toneFor(index))
            }
            // GridItem 必须给宽度：不给的话内部 width('100%') 会按 Grid 整宽解析
            .width('100%')
            .height(CELL_HEIGHT)
          }, (index: number): string => `grid-cell-${index}`)
        }
        .columnsTemplate(this.colTemplate())
        .columnsGap(AppSpacing.SM)
        .rowsGap(AppSpacing.SM)
        // Grid 在 Scroll 里必须给确定高度，否则塌成 0
        .height(this.gridHeight())
        .width('100%')
        .scrollBar(BarState.Off)

        Text($r('app.string.layout_grid_footer'))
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
      .onAreaChange((_old: Area, area: Area): void => {
        this.onContainerResize(Number(area.width));
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  /** 0..CELL_COUNT-1 的索引数组。 */
  private cellIndexes(): number[] {
    const list: number[] = [];
    for (let i: number = 0; i < CELL_COUNT; i++) {
      list.push(i);
    }
    return list;
  }

  /** Grid 高度 = 行数 × 格高 + 行间距（只设 columnsTemplate 时行数由内容决定，按当前列数算）。 */
  private gridHeight(): number {
    const perRow: number = this.uneven ? 3 : this.cols;
    const rows: number = Math.ceil(CELL_COUNT / perRow);
    return rows * CELL_HEIGHT + (rows - 1) * AppSpacing.SM;
  }
}
