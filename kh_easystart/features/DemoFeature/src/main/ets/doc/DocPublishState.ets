import { DocMeta, DocPlatformLink } from './DocTypes';

/**
 * 文章「发布版」信息的跨组件状态（v1.0.3）。
 *
 * ### 为什么需要它
 * 发布版面板的**入口按钮要放进 `HdsNavDestination` 的 titleBar 右上角**（`menu`），
 * 而 titleBar 是在**入口 pageMap** 里配置的（`Index.ets` / `PcIndex.ets`），
 * 拿不到 `LearnChapterView` 内部加载出来的 `doc.platforms`。
 *
 * 所以用这个 `@ObservedV2` 单例做桥：
 * 1. `LearnChapterView` 加载完 doc 后 `update(doc)` 写入；
 * 2. pageMap 的 titleBar `menu.value` 读 `hasItems()` 决定要不要显示按钮；
 * 3. 点按钮把 `show` 置 true，`LearnChapterView` 里的 `bindSheet` 订阅它弹出面板。
 *
 * ### 为什么用单例而不是 @Param 透传
 * 详情页与包裹它的 NavDestination 是两层不同组件（后者在入口层），
 * 中途还要经过 `pathStack.pushPath(param)` 的路由参数，撑不开一个对象引用；
 * 单例是这两层唯一的公共上下文。
 */
@ObservedV2
export class DocPublishState {
  private static instance: DocPublishState = new DocPublishState();

  /** 当前文章发布过的平台（空数组 = 不显示入口按钮）。 */
  @Trace platforms: DocPlatformLink[] = [];

  /** 当前文章标题（面板标题用）。 */
  @Trace title: string = '';

  /** 面板是否展开。 */
  @Trace show: boolean = false;

  static get(): DocPublishState {
    return DocPublishState.instance;
  }

  /** 详情页加载完文档后写入。 */
  update(doc: DocMeta): void {
    this.platforms = doc.platforms;
    this.title = doc.title;
    this.show = false;
  }

  /** 有发布记录才显示右上角入口。 */
  hasItems(): boolean {
    return this.platforms.length > 0;
  }

  /** 离开详情页时清空，避免下一篇误用上一篇的平台列表。 */
  clear(): void {
    this.platforms = [];
    this.title = '';
    this.show = false;
  }
}
