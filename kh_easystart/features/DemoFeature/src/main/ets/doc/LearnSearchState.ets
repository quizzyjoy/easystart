/**
 * 学习页搜索栏的跨组件状态（V2 单例）。
 *
 * 为什么需要它：搜索图标要放进 `HdsNavigation.titleBar` 的菜单槽（与齿轮并排），
 * 而滚动状态在 `LearnView` 里 —— 两者是不同组件。EasyMath 的学习空间页也是这个结构
 * （顶栏 `AppHeader` 画图标、页面内画搜索条），这里用 `@ObservedV2` + `@Trace` 单例做等价通信。
 *
 * 约定：
 * - `collapsed = true`：顶栏显示搜索图标，页面内的搜索条整体隐藏（不占高度）；
 * - `requestExpand()`：点顶栏图标 → `collapsed = false` + `expandTick++`，页面内搜索条重新出现。
 */
@ObservedV2
export class LearnSearchState {
  /** 搜索条是否收起（由 LearnView 的滚动驱动）。 */
  @Trace collapsed: boolean = false;
  /** 展开请求序号：每次点顶栏搜索图标自增，LearnView 用它触发一次"展开"。 */
  @Trace expandTick: number = 0;

  private static instance: LearnSearchState | undefined = undefined;

  static getInstance(): LearnSearchState {
    if (LearnSearchState.instance === undefined) {
      LearnSearchState.instance = new LearnSearchState();
    }
    return LearnSearchState.instance;
  }

  /** 滚动驱动：只在值真的变化时写入，避免每帧触发重绘。 */
  setCollapsed(value: boolean): void {
    if (this.collapsed !== value) {
      this.collapsed = value;
    }
  }

  /** 顶栏搜索图标点击：展开页面内搜索条。 */
  requestExpand(): void {
    this.collapsed = false;
    this.expandTick = this.expandTick + 1;
  }
}
