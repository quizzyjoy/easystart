import { componentUtils } from '@kit.ArkUI';
import { AppFoldStatus, HoverStore } from '@quizzyjoy/platform';

/**
 * AppHoverSplit —— 折叠屏悬停态分屏容器（v3.31，对标 `hmos-multidevice-fold-state`
 * 的 SCENE-02 / FOLD-01「悬停态分屏」）。
 *
 * 【为什么在 AppComponent】上/下分区的对齐律与折痕留白属应用规范 → 应用级
 * （AppSection / AppCard 同档）。
 *
 * 【实现路线：自定义分屏（官方方案三），而非 FolderStack】
 * 官方首选是系统 `FolderStack`（`hmos-multidevice-fold-state/references/hover_state_interaction.md` 方案一），
 * 但它有两条硬约束：①父节点不能是 if/else 条件渲染节点；②**必须撑满页面全屏**。
 * 本工程实测（bp_fold 模拟器，2026-10-18）：
 * - 把演示页放进独立 Ability、页面根直接渲染 FolderStack，`onHoverStatusChange` 仍**从未触发**；
 * - `ui layout --mode full` 显示 `Folder` bounds = `[0,122,2224,2409]`——顶部被状态栏占 122px、
 *   底部被导航条占 87px，**不满足「撑满全屏」**；`setWindowLayoutFullScreen(true)` 只补了底部。
 * 因此改用方案三：读取 HoverStore 已实采的 `foldStatus` 与折痕几何，按折痕边界自行分区。
 * 好处是行为可预测、可自动化验证，且不依赖窗口能否被占满。
 *
 * 【分屏规则（悬停态 / HALF_FOLDED）】
 * - 上区高度 = 折痕上沿 `creaseTopVp`（实测 340vp）；
 * - 折痕留白 = `creaseHeightVp`（实测 55vp），保证内容不跨折痕（FOLD-02 联动）；
 * - 下区 = 剩余高度（`layoutWeight(1)`）。
 * 折痕数据缺失（非折叠设备 / 读取失败）时回退 50% + 24vp 留白，仍保持上下分区。
 *
 * 【非悬停态】退化为 Stack：上区铺满、下区贴底（等价常规单页 + 底部操作条）。
 *
 * 【方向】本组件不改方向策略；悬停态旋转由系统（`autoHalfFold` 场景）或调用方
 * `setPreferredOrientation` 决定，组件只按当前折痕方向做上下分区。
 *
 * 【用法】两个插槽均具名传参（ArkTS：多个 @BuilderParam 不能用尾随闭包）：
 * ```
 * AppHoverSplit({
 *   upperContent: (): void => { this.playerArea() },
 *   lowerContent: (): void => { this.controlBar() }
 * })
 * ```
 */
@ComponentV2
export struct AppHoverSplit {
  /** 上半屏（非悬停态 = 铺满整页）。 */
  @BuilderParam upperContent: () => void = this.emptyContent;
  /** 下半屏（非悬停态 = 贴底叠加于页面上）。 */
  @BuilderParam lowerContent: () => void = this.emptyContent;
  /** 悬停态几何：兜底单区高度/宽度（vp，折痕不可读时使用）。 */
  @Param fallbackUpperVp: number = 300;
  /** 悬停态几何：兜底折痕留白（vp）。 */
  @Param fallbackCreaseVp: number = 24;
  /** 根节点 id：读取自身在窗口内的偏移，把屏幕坐标折痕换算到容器内（B01-UI-002）。 */
  @Param rootId: string = 'appHoverSplitRoot';

  /** 折痕 / 折叠态数据源（Platform 已 attach，display 级事件）。 */
  @Local fold: HoverStore = HoverStore.getInstance();
  /** 容器实际尺寸（vp），onAreaChange 回填。 */
  @Local containerWidthVp: number = 0;
  @Local containerHeightVp: number = 0;
  /** 容器在窗口内的偏移（vp）；悬停态通常全屏，窗口原点与屏幕原点一致。 */
  @Local offsetXVp: number = 0;
  @Local offsetYVp: number = 0;

  aboutToAppear(): void {
    this.syncWindowOffset();
  }

  @Builder
  emptyContent() {
  }

  /** 折痕几何是屏幕坐标，需减去容器在窗口内的偏移（B01-UI-002 / fold-05）。 */
  private syncWindowOffset(): void {
    try {
      const ui: UIContext = this.getUIContext();
      const info: componentUtils.ComponentInfo = ui.getComponentUtils().getRectangleById(this.rootId);
      this.offsetXVp = ui.px2vp(info.windowOffset.x);
      this.offsetYVp = ui.px2vp(info.windowOffset.y);
    } catch (err) {
      // 首帧布局未完成时读取失败：保持原值，onAreaChange 会再次同步
    }
  }

  /** 当前是否悬停态（半折叠）。 */
  private isHoverMode(): boolean {
    return this.fold.foldStatus === AppFoldStatus.HALF_FOLDED;
  }

  private clampZone(value: number, minValue: number, maxValue: number): number {
    const max: number = Math.max(minValue, maxValue);
    return Math.min(max, Math.max(minValue, value));
  }

  /** 真实折痕厚度：竖向取宽度、水平取高度，缺失时回退。 */
  private creaseSizeVp(): number {
    const size: number = this.fold.creaseVertical ? this.fold.creaseWidthVp : this.fold.creaseHeightVp;
    return size > 0 ? size : this.fallbackCreaseVp;
  }

  /** 水平折痕上区高度：折痕上沿 - 容器偏移，并按可用高度 clamp（fold-05 / fold-11）。 */
  private upperHeightVp(): number {
    const h: number = this.containerHeightVp;
    const crease: number = this.creaseSizeVp();
    if (h <= 0) {
      return this.fold.creaseTopVp > 0 ? this.fold.creaseTopVp : this.fallbackUpperVp;
    }
    const minZone: number = 80;
    const maxUpper: number = h - crease - minZone;
    let value: number = Math.round(h * 0.5);
    if (this.fold.creaseTopVp > 0 && !this.fold.creaseVertical) {
      value = this.fold.creaseTopVp - this.offsetYVp;
    }
    return this.clampZone(value, minZone, maxUpper);
  }

  /** 竖向折痕左区宽度：折痕左沿 - 容器偏移，并按可用宽度 clamp（fold-04 / fold-11）。 */
  private leftWidthVp(): number {
    const w: number = this.containerWidthVp;
    const crease: number = this.creaseSizeVp();
    if (w <= 0) {
      return this.fold.creaseLeftVp > 0 ? this.fold.creaseLeftVp : this.fallbackUpperVp;
    }
    const minZone: number = 80;
    const maxLeft: number = w - crease - minZone;
    let value: number = Math.round(w * 0.5);
    if (this.fold.creaseLeftVp > 0 && this.fold.creaseVertical) {
      value = this.fold.creaseLeftVp - this.offsetXVp;
    }
    return this.clampZone(value, minZone, maxLeft);
  }

  build() {
    Column() {
      if (this.isHoverMode()) {
        if (this.fold.creaseVertical) {
          // 竖向折痕：左区 → 折痕留白 → 右区（左右分区，B01-UI-002）
          Row() {
            Column() {
              this.upperContent()
            }
            .width(`${this.leftWidthVp()}vp`)
            .height('100%')

            Blank()
              .height('100%')
              .width(`${this.creaseSizeVp()}vp`)

            Column() {
              this.lowerContent()
            }
            .height('100%')
            .layoutWeight(1)
          }
          .width('100%')
          .height('100%')
        } else {
          // 水平折痕：上区 → 折痕留白 → 下区（内容不跨折痕）
          Column() {
            this.upperContent()
          }
          .width('100%')
          .height(`${this.upperHeightVp()}vp`)

          Blank()
            .width('100%')
            .height(`${this.creaseSizeVp()}vp`)

          Column() {
            this.lowerContent()
          }
          .width('100%')
          .layoutWeight(1)
        }
      } else {
        // 非悬停态：Stack 语义——上区铺满，下区贴底
        Stack({ alignContent: Alignment.Bottom }) {
          Column() {
            this.upperContent()
          }
          .width('100%')
          .height('100%')

          Column() {
            this.lowerContent()
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.End)
        }
        .width('100%')
        .height('100%')
      }
    }
    .id(this.rootId)
    .width('100%')
    .height('100%')
    .onAreaChange((_old: Area, area: Area): void => {
      this.containerWidthVp = Number(area.width);
      this.containerHeightVp = Number(area.height);
      this.syncWindowOffset();
    })
  }
}
