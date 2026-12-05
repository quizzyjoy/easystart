import { CommonButton, ButtonVariant } from '@easystart/app-component';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, UiMetrics, WindowAdapter } from '@quizzyjoy/platform';

/** 假数据条数（20~40 之间，3 列时正好 8 行）。 */
const ROW_COUNT: number = 24;
/** 每行固定高度（vp）。 */
const ROW_HEIGHT: number = 64;

/**
 * 列表布局示例（v3.92 按 WaterFlow 页的模式重做）。
 *
 * 本页只讲**多设备布局**：顶部切列数 → 下方一整片假数据看 `lanes(n)` 的响应式效果。
 * 列表「四态」（Loading / Empty / Error / Success）在 `ListStateView` 那页已完整演示，
 * 分组吸顶、侧滑删除也有各自的页面，这里不再重复——一页只讲一件事。
 *
 * 关键点：
 * 1. `List.lanes(n)` 是 List 出多列的**唯一方式**（不是 Grid）——等宽等高条目流优先用它，
 *    因为它自带懒加载与滚动，比 Grid 更省内存；
 * 2. `ListItem` 自身给 `.width('100%')`，否则内部百分比宽度会按 List 整宽解析；
 * 3. 列数只有一个决定源（按钮），不要再用 `onAreaChange` 回填。
 */
@ComponentV2
export struct LayoutListView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

  /** 当前列数（唯一决定源）。 */
  @Local lanes: number = 1;
  /** 列表容器实际宽度（vp），onAreaChange 回填（B02-UI-002）。 */
  @Local containerW: number = 0;
  /** 用户手动点过列数按钮后，容器宽变化不再覆盖其选择。 */
  @Local manualLanes: boolean = false;

  aboutToAppear(): void {
    this.lanes = this.lanesForWidth(this.currentWidth());
  }

  /** 当前可用宽度：优先容器宽，未布局时回落窗口宽。 */
  private currentWidth(): number {
    return this.containerW > 0 ? this.containerW : this.breakpoint.windowWidthVp;
  }

  /** 按容器宽算列数：单列至少 180vp 才可读，最多 3 列（B02-UI-002）。 */
  private lanesForWidth(widthVp: number): number {
    if (widthVp <= 0) {
      return 1;
    }
    const count: number = Math.floor((widthVp + AppSpacing.SM) / (180 + AppSpacing.SM));
    return Math.min(3, Math.max(1, count));
  }

  private onContainerResize(width: number): void {
    if (width <= 0 || Math.abs(width - this.containerW) < 0.5) {
      return;
    }
    this.containerW = width;
    if (!this.manualLanes) {
      this.lanes = this.lanesForWidth(width);
    }
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  /** 假数据：序号 + 语义色（三色轮转，便于看清列边界）。 */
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

  private rowIndexes(): number[] {
    const list: number[] = [];
    for (let i: number = 0; i < ROW_COUNT; i++) {
      list.push(i);
    }
    return list;
  }

  build() {
    Scroll() {
      Column({ space: AppSpacing.SM }) {
        Text($r('app.string.layout_list_heading'))
          .fontSize(AppFontSize.TITLE)
          .fontWeight(AppFontWeight.BOLD)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')

        Text($r('app.string.layout_list_intro'))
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
          ForEach([1, 2, 3], (n: number) => {
            CommonButton({
              text: `${n} 列`,
              variant: this.lanes === n ? ButtonVariant.PRIMARY : ButtonVariant.SECONDARY,
              onAction: (): void => {
                this.manualLanes = true;
                this.lanes = n;
              }
            })
          }, (n: number): string => `list-lane-${n}`)
        }
        .width('100%')

        Text(`当前 ${this.lanes} 列 · ${ROW_COUNT} 条 · List.lanes(${this.lanes})`)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')

        // ── 列表本体：24 条假数据 ─────────────────────────
        List({ space: AppSpacing.SM }) {
          ForEach(this.rowIndexes(), (index: number) => {
            ListItem() {
              Row({ space: AppSpacing.SM }) {
                // 左侧色块（用 index 轮转，便于看出每列各占多宽）
                Row()
                  .width(6)
                  .height('70%')
                  .borderRadius(AppRadius.SM)
                  .backgroundColor(this.toneFor(index))
                Column({ space: AppSpacing.XXS }) {
                  Text(`条目 ${index + 1}`)
                    .fontSize(AppFontSize.BODY_SM)
                    .fontWeight(AppFontWeight.MEDIUM)
                    .fontColor($r('app.color.app_text_primary'))
                    .width('100%')
                  Text(`第 ${index + 1} 条假数据 · lanes=${this.lanes}`)
                    .fontSize(AppFontSize.CAPTION)
                    .fontColor($r('app.color.app_text_tertiary'))
                    .width('100%')
                }
                .layoutWeight(1)
                .alignItems(HorizontalAlign.Start)
              }
              .width('100%')
              .height('100%')
              .padding({ left: AppSpacing.MD, right: AppSpacing.MD })
              .borderRadius(AppRadius.MD)
              .backgroundColor($r('app.color.app_bg_card'))
              .alignItems(VerticalAlign.Center)
            }
            // ListItem 必须给宽度：不给的话内部 width('100%') 会按 List 整宽解析（WaterFlow 同样坑）
            .width('100%')
            .height(ROW_HEIGHT)
          }, (index: number): string => `list-row-${index}`)
        }
        .lanes(this.lanes)
        .alignListItem(ListItemAlign.Start)
        // List 在 Scroll 里必须给确定高度，否则塌成 0
        .height(this.listHeight())
        .width('100%')
        .scrollBar(BarState.Off)

        Text($r('app.string.layout_list_footer'))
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

  /** List 高度 = 行数 × 行高 + 行间距。 */
  private listHeight(): number {
    const rows: number = Math.ceil(ROW_COUNT / this.lanes);
    return rows * ROW_HEIGHT + (rows - 1) * AppSpacing.SM;
  }
}
