import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { CommonToast } from '@easystart/app-component';
import { DragItem, DragListDataSource } from '../data/DragListDataSource';

/**
 * 手势与拖拽示例（独立页，v3.87）。
 *
 * 补齐缺口 A1：本仓此前 `onDragStart` / `PinchGesture` / `GestureGroup` 三项零命中。
 * 三块各演示一类真实用法，不是"能跑就行"的最小样例：
 *
 * 1. **拖拽排序**（`draggable` + `onDragStart` + `onDrop`）：列表项长按拖起、落到目标项上重排。
 *    排序逻辑在 `DragListDataSource.move()` 里，本页只负责把索引喂进去——
 *    视图不碰数组，避免"UI 改了数据没改"的经典错位。
 * 2. **捏合缩放**（`PinchGesture`）：双指缩放一个方块，松手后回弹到限制范围内；
 *    演示 `onActionStart` 记基准、`onActionUpdate` 累乘、`onActionEnd` 收口的完整闭环。
 * 3. **组合手势**（`GestureGroup`）：双击与长按互斥（`GestureMode.Exclusive`），
 *    先满足谁就响应谁；这是"同一个元素既要双击又要长按"时的标准解法。
 *
 * 为什么拖拽不用 `List` 的 `onItemDragStart`：那个 API 绑定 `List` 容器，
 * 本页要展示的是**通用容器（Column）里的自由排序**，用组件级 `draggable` 更通用。
 */
@ComponentV2
export struct GestureSampleView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

  /**
   * 拖拽排序的当前顺序。
   *
   * 必须是 `@Local` 的**数组本身**，不能是 `@Observed` 类的字段——
   * V2 里 `@Observed` 只对 `@ObjectLink` 子组件生效，持有它的 `@Local` 感知不到内部字段变更，
   * 这正是「重置按钮点了没反应」的根因（v3.91 修正）。
   */
  @Local items: DragItem[] = DragListDataSource.reset();

  /** 捏合缩放：当前系数与手势开始时的基准。 */
  @Local pinchedScale: number = 1;
  private pinchBase: number = 1;

  /** 组合手势结果展示。 */
  @Local gestureLog: string = '还没有手势触发';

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

  /** 拖拽条目行。 */
  @Builder
  dragRow(item: DragItem, index: number) {
    Row({ space: AppSpacing.SM }) {
      Text(`${index + 1}`)
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_tertiary'))
        .width(20)
        .textAlign(TextAlign.Center)
      Text(item.label)
        .fontSize(AppFontSize.BODY_SM)
        .fontColor($r('app.color.app_text_primary'))
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.line_3_horizontal'))
        .fontSize(16)
        .fontColor([$r('app.color.app_text_tertiary')])
    }
    .width('100%')
    .height(48)
    .padding({ left: AppSpacing.MD, right: AppSpacing.MD })
    .borderRadius(AppRadius.MD)
    .backgroundColor($r('app.color.app_bg_card'))
  }

  build() {
    Scroll() {
      Column({ space: AppSpacing.SM }) {
        Text($r('app.string.gesture_heading'))
          .fontSize(AppFontSize.TITLE)
          .fontWeight(AppFontWeight.BOLD)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')

        Text($r('app.string.gesture_intro'))
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_secondary'))
          .lineHeight(AppFontSize.BODY_SM * 1.6)
          .width('100%')

        // ── 块 1：拖拽排序 ───────────────────────────────
        this.sectionTitle('1 · 拖拽排序 List + ListItem + ForEach.onMove',
          '长按任意行拖起、拖到目标行松手即换位。实现走官方拖拽排序三要素：List 容器 + ListItem + ForEach.onMove，回调里只改数据源顺序。')

        // 官方拖拽排序三要素（缺一不可）：
        // 1. 父容器必须是 List 或 Grid；
        // 2. ForEach 每次迭代必须生成一个 ListItem；
        // 3. 调 ForEach.onMove 上报「起始索引 → 目标索引」，回调里改数据源顺序。
        //    键值必须保持稳定（只用 item.id，不能拼索引），否则落位动画会错乱。
        List({ space: AppSpacing.XS }) {
          ForEach(this.items, (item: DragItem, index: number) => {
            ListItem() {
              this.dragRow(item, index)
            }
          }, (item: DragItem): string => item.id)
            .onMove((from: number, to: number): void => {
              const next: DragItem[] = DragListDataSource.move(this.items, from, to);
              if (next !== this.items) {
                this.items = next;
                CommonToast.info(`已移到第 ${to + 1} 位`);
              }
            })
        }
        .width('100%')
        .height(this.items.length * 56)

        Row({ space: AppSpacing.SM }) {
          Text(`当前顺序：${DragListDataSource.orderText(this.items)}`)
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .layoutWeight(1)
          Button('重置顺序')
            .fontSize(AppFontSize.CAPTION)
            .height(32)
            .backgroundColor($r('app.color.app_bg_card'))
            .fontColor($r('app.color.qj_brand'))
            .borderRadius(AppRadius.FULL)
            // 已是默认顺序时禁用，避免"点了没反应"被误认为按钮坏了
            .enabled(!DragListDataSource.isDefaultOrder(this.items))
            .opacity(DragListDataSource.isDefaultOrder(this.items) ? 0.4 : 1)
            .onClick((): void => {
              this.items = DragListDataSource.reset();
              CommonToast.info('已恢复默认顺序');
            })
        }
        .width('100%')
        .margin({ top: AppSpacing.XS })

        // ── 块 2：捏合缩放 ───────────────────────────────
        this.sectionTitle('2 · 捏合缩放 PinchGesture',
          '双指在方块上捏合；onActionStart 记基准、onActionUpdate 累乘、松手夹到 0.6~2.2 之间。')

        Column() {
          Text(`${this.pinchedScale.toFixed(2)}×`)
            .fontSize(20 * this.pinchedScale)
            .fontWeight(AppFontWeight.BOLD)
            .fontColor($r('app.color.qj_brand'))
        }
        .width('100%')
        .height(140)
        .justifyContent(FlexAlign.Center)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .gesture(
          PinchGesture({ fingers: 2 })
            .onActionStart((): void => {
              this.pinchBase = this.pinchedScale;
            })
            .onActionUpdate((event: GestureEvent): void => {
              // event.scale 是相对手势起点的比例，必须乘基准而不是累乘上一次
              const next: number = this.pinchBase * event.scale;
              this.pinchedScale = Math.min(2.2, Math.max(0.6, next));
            })
            .onActionEnd((): void => {
              this.pinchBase = this.pinchedScale;
            })
        )

        // ── 块 3：组合手势 ───────────────────────────────
        this.sectionTitle('3 · 组合手势 GestureGroup（Exclusive）',
          '同一元素既要双击又要长按：GestureMode.Exclusive 下先满足谁就响应谁，不会互相抢。')

        Column({ space: AppSpacing.XS }) {
          Text('双击我 / 长按我')
            .fontSize(AppFontSize.BODY)
            .fontColor($r('app.color.app_text_primary'))
          Text(this.gestureLog)
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_secondary'))
        }
        .width('100%')
        .height(110)
        .justifyContent(FlexAlign.Center)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_card'))
        .gesture(
          GestureGroup(GestureMode.Exclusive,
            TapGesture({ count: 2 })
              .onAction((): void => {
                this.gestureLog = '双击 → 已响应（Exclusive 下长按被让出）';
              }),
            LongPressGesture({ repeat: false })
              .onAction((): void => {
                this.gestureLog = '长按 → 已响应（Exclusive 下双击被让出）';
              })
          )
        )

        // ── 小结 ─────────────────────────────────────────
        Text($r('app.string.gesture_footer'))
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
