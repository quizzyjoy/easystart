import { BreakpointManager, BreakpointType, CapabilityManager, RouterManager, WindowAdapter } from '@quizzyjoy/platform';
import { AppRoute } from '@easystart/app-routes';
import { isSettingsRoute, SettingsDestination, PrivacyGate, PrivacyLedger } from '@easystart/app-settings';
import {
  AccountSampleView,
  CodecToolView,
  HashToolView,
  IconKitView,
  IdToolView,
  JsonToolView,
  RegexToolView,
  SymbolView,
  TransitionDetailView,
  TransitionsView,
  ChartsDashboardView,
  ComponentGroupView,
  PermissionSampleView,
  NetworkSampleView,
  ListPerfSampleView,
  A11ySampleView,
  LayoutWaterFlowView,
  LayoutListView,
  LayoutGridView,
  LayoutAdaptiveView,
  RtlSampleView,
  GestureSampleView,
  RdbSampleView,
  SectionNavView,
  DemoSample,
  DesignTokensView,
  DeviceCapabilityView,
  ExamplesView,
  FeedbackFlowView,
  FormSampleView,
  HoverSplitView,
  LearnChapterView,
  DocImageParam,
  DocPublishState,
  DocPlatformLink,
  LearnView,
  LearnSearchState,
  ListStateView,
  SearchView,
  TemplateAboutView,
  ToolsView,
  galleryGroupTitle,
  sectionNavTitle
} from '@easystart/demo-feature';
import { CommonImagePreview } from '@easystart/app-component';
import {
  HomeDetailView,
  HomeItem,
  HomeTarget
} from '@easystart/home-feature';
import { AppFontSize, AppRadius, AppSize, AppSpacing, Logger } from '@quizzyjoy/foundation';
import { UiThemeManager } from '@quizzyjoy/vitalui';
import { TabsBarModel } from '../model/TabsBarModel';
import { HomeCatalogView } from '../view/HomeCatalogView';
import { CardLaunchTarget } from '../model/CardLaunchTarget';
import { ComponentContent, SymbolGlyphModifier } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';

/**
 * lg+ Split 分栏右栏空态占位（B01-UI-005）。
 * 仅在 Navigation 处于 Split 且路由栈为空时由组件渲染；Stack 模式不参与布局。
 */
@Builder
function splitPlaceholderBuilder() {
  Column({ space: AppSpacing.MD }) {
    Column() {
      SymbolGlyph($r('sys.symbol.square_grid_2x2'))
        .fontSize(AppFontSize.TITLE_LG)
        .fontColor([$r('app.color.qj_brand')])
    }
    .width(AppSize.TOUCH_COMFORT)
    .height(AppSize.TOUCH_COMFORT)
    .justifyContent(FlexAlign.Center)
    .borderRadius(AppRadius.FULL)
    .backgroundColor($r('app.color.qj_brand_light'))

    Text('暂无内容')
      .fontSize(AppFontSize.BODY)
      .fontColor($r('app.color.app_text_secondary'))
    Text('从左侧选择条目，详情将在此处展示')
      .fontSize(AppFontSize.CAPTION)
      .fontColor($r('app.color.app_text_tertiary'))
  }
  .width('100%')
  .height('100%')
  .justifyContent(FlexAlign.Center)
  .backgroundColor($r('app.color.app_bg_page'))
}

/**
 * 手机 / 平板 / 2in1 统一入口首页。
 *
 * 入口只做装配：Tab 一律 Tabs，导航一律 Navigation + NavDestination，
 * 业务视图全部来自 @easystart/home-feature，本页不含业务逻辑。
 * 断点值来自平台（UIContext 断点枚举），页面不硬编码阈值。
 *
 * 【[kh] 开鸿移植改造】原华为独占设计套件（设计 Kit）能力已全部剥离：
 * 1. 导航容器与目的地改用 OpenHarmony 原生 Navigation / NavDestination，
 *    原套件的标题栏配置链（沉浸光感材质、菜单槽、内容避让）整块删除，
 *    标题改由 `.title(...)` 承载（NavDestination 自带返回键），
 *    全局顶栏改为本页自绘 `header()`。
 * 2. 页签容器改用原生 Tabs / TabsController，原套件的悬浮页签样式链
 *    （悬浮态 + 智感握姿 + 沉浸材质，OpenHarmony 无对应接口）整块删除，
 *    底部安全区避让改由根 Column 的 bottomAvoidVp padding 承担。
 * 3. 视觉层级降级：毛玻璃 / 材质丢失，但页面骨架、路由栈、Tab 结构与顶栏语义保持不变。
 * 4. 与主线对齐的新能力（2026-12）：按页签切换的页头标题、学习页搜索放大镜入口、
 *    文章「发布版」面板、图片预览独立目的地。原套件里这些入口都挂在标题栏菜单槽上，
 *    移植后改为「自绘顶栏 + 原生 NavDestination.menus」两处等价入口，语义不变。
 *
 * 注意：
 * 1. @Entry 组件的 build 必须有唯一容器根节点，这里用 Stack 包一层
 *    （Stack 的额外职责：让「发布版」面板盖住顶栏与内容区）。
 * 2. 自定义组件带尾随构建闭包时不能再链式调用属性，需要外层容器承载样式。
 */
/** 图片预览路由名（入口 pageMap 的 docImage destination）。 */
const DOC_IMAGE_ROUTE: string = 'learndoc.image';

@Entry
@ComponentV2
struct Index {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  @Local pathStack: NavPathStack = new NavPathStack();
  /** 首启隐私同意门：未同意时压在引导页之上（开鸿审核必查，见 PrivacyGate 注释）。 */
  @Local showPrivacyGate: boolean = false;
  private tabController: TabsController = new TabsController();
  /** 运行时主题：页签选中色跟随换肤（传 hex，见 TabsBarModel 注释）。 */
  @Local theme: UiThemeManager = UiThemeManager.getInstance();
  /** 页签样式（BottomTabBarStyle 不响应状态，主题变化时用新颜色重建）。 */
  @Local tabsBar: BottomTabBarStyle[] = TabsBarModel.getTabBarByPage(UiThemeManager.getInstance().effectiveAccent());
  /**
   * 当前根页签（0 示例 / 1 学习 / 2 开发工具）。
   * 页头标题与副标题按它切换 —— 三个页签内容语义不同，共用一个「趣开发」标题会让
   * 学习页/工具页没有自己的页头（用户 2026-11-27 要求解耦）。
   */
  @Local currentTab: number = 0;
  /** 文章「发布版」信息（入口在 LEARN_CHAPTER 目的地的标题栏右上角）。 */
  @Local publishState: DocPublishState = DocPublishState.get();
  /** 「发布版」面板显隐：入口层自己管（详情页只负责把平台数据写进单例）。 */
  @Local publishPanelOn: boolean = false;
  /** 学习页搜索栏状态：收起时自绘顶栏右侧多一个放大镜（与齿轮并排，同主线/EasyMath 结构）。 */
  @Local learnSearch: LearnSearchState = LearnSearchState.getInstance();
  /** Split 分栏右栏空态占位（aboutToAppear 中构建，getUIContext 就绪后可用） */
  private splitPlaceholder: ComponentContent<Object> | undefined = undefined;

  /** 切主题包 / 改强调色时重建页签样式，让选中态跟上主题色。 */
  @Monitor('theme.presetId', 'theme.accentColor')
  onThemeChanged(): void {
    this.tabsBar = TabsBarModel.getTabBarByPage(this.theme.effectiveAccent());
  }

  aboutToAppear(): void {
    // 首启门判定：本地台账三态里只有「已同意当前版本」才放行（不开 AGC → 本地台账）
    this.showPrivacyGate = !PrivacyLedger.hasAgreed();
    RouterManager.getInstance().attach(this.pathStack);
    this.splitPlaceholder = new ComponentContent<Object>(
      this.getUIContext(), wrapBuilder(splitPlaceholderBuilder));
    // 卡片深链：注册消费者（应用已在前台时 onNewWant 不会重触发 onPageShow）
    CardLaunchTarget.setConsumer((): void => {
      this.handleCardLaunch();
    });
  }

  aboutToDisappear(): void {
    CardLaunchTarget.clearConsumer();
    this.splitPlaceholder?.dispose();
    this.splitPlaceholder = undefined;
    RouterManager.getInstance().detach();
  }

  /**
   * 页面进入可见（首帧 build 之后，NavPathStack 与 Tab 控制器均已就绪）：
   * 消费服务卡片寄存的深链目标（v3.27）。
   * 用 onPageShow 而非 aboutToAppear 的原因：aboutToAppear 早于 build，
   * 此时 changeIndex/push 可能作用于尚未绑定的控制器；且应用已在后台时点卡片
   * 不会重建页面，只有 onPageShow 会再次触发。
   */
  onPageShow(): void {
    this.handleCardLaunch();
  }

  /** 卡片深链分发（目标由 Ability 的 onCreate/onNewWant 寄存，取走即清空；v3.30 起支持设置子页直达）。 */
  private handleCardLaunch(): void {
    const target: string = CardLaunchTarget.take();
    if (isSettingsRoute(target)) {
      // v3.32 双层栈：设置子页深链先寄存到 AppStorage，由 SettingsDestination
      // 进入设置后压入**内层**栈（外层只 push 设置主页这一个目的地）
      AppStorage.setOrCreate('settings_target', target);
      RouterManager.getInstance().push(AppRoute.SETTINGS);
    } else if (target === 'gallery') {
      // 卡片深链「打开组件示例」：v3.38 起画廊收口到示例 Tab（L1 首页），落到 Tab0
      this.tabController.changeIndex(0);
    }
  }

  /**
   * 分栏左栏宽度（v3.46 修：Pura X Max 等阔折叠 bp=lg 时，Navigation 默认左栏仅 ~320vp，
   * L1 大卡标题/描述被挤到 3 行并截断）。策略与 SettingsDestination 一致：
   * lg/xl 取窗口宽 32%（clamp 340–420vp），md 取 44%，sm 不分栏故返回 100%。
   *
   * [kh] 分栏阈值仍沿用 isWide()（md/lg/xl 分栏）；主线 2026-12 改为「仅 xl 分栏」
   * （isSplit），那属于产品决策而非移植剥离口径，本文件不跟改，留给 Lead 裁定。
   */
  /** 分栏左栏的数值宽度（vp），0 = 当前未分栏；供子视图按容器宽算列数。 */
  private navPaneWidthVp(): number {
    if (!this.breakpoint.isWide()) {
      return 0;
    }
    const w: number = this.breakpoint.windowWidthVp;
    if (w <= 0) {
      return 400;
    }
    if (this.breakpoint.breakpoint === BreakpointType.MD) {
      return Math.round(w * 0.44);
    }
    return Math.min(420, Math.max(340, Math.round(w * 0.32)));
  }

  private navBarWidthValue(): Length {
    const w: number = this.breakpoint.windowWidthVp;
    if (this.breakpoint.breakpoint === BreakpointType.XL || this.breakpoint.breakpoint === BreakpointType.LG) {
      const pct: number = w > 0 ? Math.round(w * 0.32) : 400;
      return Math.min(420, Math.max(340, pct));
    }
    if (this.breakpoint.breakpoint === BreakpointType.MD) {
      return `44%`;
    }
    return `100%`;
  }

  /**
   * Split 分栏左栏宽度区间（vp）。
   * OpenHarmony SDK 23 的 `navBarWidthRange` 签名是固定长度元组 [min, max]；
   * 原设计套件的 `{ minWidth, maxWidth }` 对象写法在该平台上不存在。
   * 上下限与 navPaneWidthVp 的取值区间保持一致（340~420），避免拖动分隔条后列数错算。
   */
  private navBarWidthRangeValue(): [Dimension, Dimension] {
    const range: [Dimension, Dimension] = [340, 420];
    return range;
  }

  private getSplitPlaceholder(): ComponentContent<Object> {
    if (!this.splitPlaceholder) {
      this.splitPlaceholder = new ComponentContent<Object>(
        this.getUIContext(), wrapBuilder(splitPlaceholderBuilder));
    }
    return this.splitPlaceholder;
  }

  /**
   * 页面级标题（主 + 副）：原设计套件标题栏配置（mainTitle / subTitle）的等价降级——
   * NavDestination 原生 `.title()` 接受 NavDestinationCommonTitle。
   * OH 23 的 `NavDestinationCommonTitle.main/sub` 均为 `string`（不是 ResourceStr），
   * 因此统一经 `toPlain()` 转纯文本后再组装；用具名方法返回保持字面量类型推断明确。
   */
  private toPlain(value: ResourceStr): string {
    if (typeof value === 'string') {
      return value;
    }
    try {
      const host: Context = this.getUIContext().getHostContext() as Context;
      return host.resourceManager.getStringSync((value as Resource).id);
    } catch (err) {
      return '';
    }
  }

  private dstTitle(main: ResourceStr, sub: ResourceStr): NavDestinationCommonTitle {
    const title: NavDestinationCommonTitle = {
      main: this.toPlain(main),
      sub: this.toPlain(sub)
    };
    return title;
  }

  /** 画廊 hub → 样例子页路由映射（DemoSample 枚举 → AppRoute 常量，唯一出处）。 */
  private openDemoPage(sample: DemoSample): void {
    switch (sample) {
      case DemoSample.TOKENS:
        RouterManager.getInstance().push(AppRoute.DEMO_TOKENS);
        break;
      case DemoSample.FEEDBACK:
        RouterManager.getInstance().push(AppRoute.DEMO_FEEDBACK);
        break;
      case DemoSample.CHARTS:
        RouterManager.getInstance().push(AppRoute.DEMO_CHARTS);
        break;
      case DemoSample.FORM:
        RouterManager.getInstance().push(AppRoute.DEMO_FORM);
        break;
      case DemoSample.LIST:
        RouterManager.getInstance().push(AppRoute.DEMO_LIST);
        break;
      case DemoSample.SEARCH:
        RouterManager.getInstance().push(AppRoute.DEMO_SEARCH);
        break;
      case DemoSample.FOLD_HOVER:
        RouterManager.getInstance().push(AppRoute.DEMO_FOLD_HOVER);
        break;
      case DemoSample.PERMISSION:
        RouterManager.getInstance().push(AppRoute.DEMO_PERMISSION);
        break;
      case DemoSample.NETWORK:
        RouterManager.getInstance().push(AppRoute.DEMO_NETWORK);
        break;
      case DemoSample.LIST_PERF:
        RouterManager.getInstance().push(AppRoute.DEMO_LIST_PERF);
        break;
      case DemoSample.A11Y:
        RouterManager.getInstance().push(AppRoute.DEMO_A11Y);
        break;
      case DemoSample.LAYOUT_WATERFLOW:
        RouterManager.getInstance().push(AppRoute.DEMO_LAYOUT_WATERFLOW);
        break;
      case DemoSample.LAYOUT_LIST:
        RouterManager.getInstance().push(AppRoute.DEMO_LAYOUT_LIST);
        break;
      case DemoSample.LAYOUT_GRID:
        RouterManager.getInstance().push(AppRoute.DEMO_LAYOUT_GRID);
        break;
      case DemoSample.LAYOUT_ADAPTIVE:
        RouterManager.getInstance().push(AppRoute.DEMO_LAYOUT_ADAPTIVE);
        break;
      case DemoSample.LAYOUT_RTL:
        RouterManager.getInstance().push(AppRoute.DEMO_LAYOUT_RTL);
        break;
      case DemoSample.GESTURE:
        RouterManager.getInstance().push(AppRoute.DEMO_GESTURE);
        break;
      case DemoSample.RDB:
        RouterManager.getInstance().push(AppRoute.DEMO_RDB);
        break;
      default:
        break;
    }
  }

  /** 场景卡 id -> DemoSample -> openDemoPage（v3.37 示例 Tab 用）。 */
  private openSceneById(sceneId: string): void {
    let sample: DemoSample = DemoSample.TOKENS;
    if (sceneId === 'feedback') {
      sample = DemoSample.FEEDBACK;
    } else if (sceneId === 'charts') {
      sample = DemoSample.CHARTS;
    } else if (sceneId === 'form') {
      sample = DemoSample.FORM;
    } else if (sceneId === 'list') {
      sample = DemoSample.LIST;
    } else if (sceneId === 'search') {
      sample = DemoSample.SEARCH;
    } else if (sceneId === 'hover') {
      sample = DemoSample.FOLD_HOVER;
    } else if (sceneId === 'permission') {
      sample = DemoSample.PERMISSION;
    } else if (sceneId === 'network') {
      sample = DemoSample.NETWORK;
    } else if (sceneId === 'listperf') {
      sample = DemoSample.LIST_PERF;
    } else if (sceneId === 'a11y') {
      sample = DemoSample.A11Y;
    } else if (sceneId === 'waterflow') {
      sample = DemoSample.LAYOUT_WATERFLOW;
    } else if (sceneId === 'grid') {
      sample = DemoSample.LAYOUT_GRID;
    } else if (sceneId === 'rdb') {
      sample = DemoSample.RDB;
    } else if (sceneId === 'gesture') {
      sample = DemoSample.GESTURE;
    } else if (sceneId === 'rtl') {
      sample = DemoSample.LAYOUT_RTL;
    } else if (sceneId === 'adaptive') {
      sample = DemoSample.LAYOUT_ADAPTIVE;
    }
    this.openDemoPage(sample);
  }

  /** 打开设置独立子页（顶栏齿轮回调）。 */
  private openSettings(): void {
    RouterManager.getInstance().push(AppRoute.SETTINGS);
  }

  /**
   * 模板能力目录分发（v3.26；v3.40 收口为四项）：feature 只上抛 HomeTarget 语义，
   * 路由名映射唯一出处在入口。设置 / 详情 / 账号范式走 push（详情传 HomeItem **对象**，
   * pageMap 侧 instanceof 收窄）；设备能力切换到底部「开发工具」Tab（不 push 子页）。
   */
  /**
   * 开发工具分发（v3.46）：ToolsView 只上抛 DevToolItem.id，路由名映射唯一在本层。
   * 新增工具时在这里加一行 switch 分支即可，feature 侧不用改。
   */
  private openDevTool(id: string): void {
    switch (id) {
      case 'iconkit':
        RouterManager.getInstance().push(AppRoute.ICON_KIT);
        break;
      case 'transitions':
        RouterManager.getInstance().push(AppRoute.TRANSITIONS);
        break;
      case 'hash':
        RouterManager.getInstance().push(AppRoute.HASH_TOOL);
        break;
      case 'codec':
        RouterManager.getInstance().push(AppRoute.CODEC_TOOL);
        break;
      case 'idtool':
        RouterManager.getInstance().push(AppRoute.ID_TOOL);
        break;
      case 'regex':
        RouterManager.getInstance().push(AppRoute.REGEX_TOOL);
        break;
      case 'jsontool':
        RouterManager.getInstance().push(AppRoute.JSON_TOOL);
        break;
      case 'symbol':
        RouterManager.getInstance().push(AppRoute.SYMBOL_TOOL);
        break;
      default:
        RouterManager.getInstance().push(AppRoute.DEVICE_CAPABILITY);
        break;
    }
  }
  private openHomeTarget(item: HomeItem): void {
    switch (item.target) {
      case HomeTarget.SETTINGS:
        RouterManager.getInstance().push(AppRoute.SETTINGS);
        break;
      case HomeTarget.ACCOUNT_SAMPLE:
        RouterManager.getInstance().push(AppRoute.ACCOUNT_SAMPLE);
        break;
      case HomeTarget.DETAIL:
        RouterManager.getInstance().push(AppRoute.HOME_DETAIL, item);
        break;
      default:
        RouterManager.getInstance().push(AppRoute.HOME_DETAIL, item);
        break;
    }
  }

  /**
   * 自绘顶栏（替代原设计套件标题栏，[kh] 开鸿移植）。
   * 语义与原标题栏一致：页头标题（主 + 副，按当前页签切换）+ 右侧动作区。
   * 动作区从左到右 = 学习页搜索放大镜（仅「搜索条收起」时出现，与齿轮并排）、
   * 设置齿轮（所有 tab 常显，v3.12.1 用户裁定，点击进 SETTINGS 独立子页）。
   * 材质 / 滚动渐变模糊 / 菜单槽等原套件专有能力按移植规则放弃（视觉降级，结构不变）。
   */
  @Builder
  header() {
    Row({ space: AppSpacing.MD }) {
      Column({ space: AppSpacing.XS }) {
        Text(this.titleMain())
          .fontSize(AppFontSize.TITLE_LG)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.app_text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(this.titleSub())
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // [kh] 原为 titleBar 菜单，改自绘入口：学习页搜索条收起时，顶栏补一个放大镜
      // （与齿轮并排）——点它展开页面内搜索条（LearnView 订阅同一单例）。
      if (this.currentTab === 1 && this.learnSearch.collapsed) {
        Button({ type: ButtonType.Circle }) {
          SymbolGlyph($r('sys.symbol.magnifyingglass'))
            .fontSize(AppFontSize.TITLE_SM)
            .fontColor([$r('app.color.app_text_primary')])
        }
        .width(AppSize.TOUCH_COMFORT)
        .height(AppSize.TOUCH_COMFORT)
        .backgroundColor(Color.Transparent)
        .onClick((): void => {
          this.learnSearch.requestExpand();
        })
        .accessibilityText('搜索')
      }

      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.gearshape_fill'))
          .fontSize(AppFontSize.TITLE_SM)
          .fontColor([$r('app.color.app_text_primary')])
      }
      .width(AppSize.TOUCH_COMFORT)
      .height(AppSize.TOUCH_COMFORT)
      .backgroundColor(Color.Transparent)
      .onClick((): void => {
        this.openSettings();
      })
      .accessibilityText('设置')
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({
      left: AppSpacing.LG,
      right: AppSpacing.SM,
      top: AppSpacing.SM,
      bottom: AppSpacing.SM
    })
  }

  /**
   * 文档详情页标题栏菜单：「发布版」入口（[kh] 原为 titleBar 菜单，改自绘入口）。
   *
   * 主线里这个入口挂在目的地的标题栏菜单槽；开鸿线上没有该菜单槽类型，
   * 改用 OpenHarmony 原生 `NavDestination.menus(NavigationMenuItem[])` 承载 ——
   * 位置（页头右上角）、语义（点开「发布版」面板）与原实现一一对应，仍是原生标题栏按钮，
   * 没有引入任何独占 kit 类型。
   *
   * 说明：主线（及本版）不按 hasItems() 动态隐藏，入口常显；文章没有外部平台链接时，
   * 面板内展示「只在站内发布」的空态文案（比按钮时隐时现更可预期）。
   */
  private learnChapterMenus(): NavigationMenuItem[] {
    // [kh] 图标必须走 `symbolIcon`（SymbolGlyphModifier）：`NavigationMenuItem.icon` 只接受
    // 图片资源，传 `sys.symbol.*` 会渲染成空白（OH 23 的 navigation.d.ts: icon?: string|Resource
    // 与 symbolIcon?: SymbolGlyphModifier since 12）。value 给空串保持「纯图标」观感。
    const item: NavigationMenuItem = {
      value: '',
      symbolIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_up_right')),
      action: (): void => {
        this.publishPanelOn = true;
      }
    };
    return [item];
  }

  /**
   * 「发布版」面板：列出当前文章发布过的平台与原文链接。
   *
   * 由入口层直接渲染（`if (this.publishPanelOn)`），不经过详情页的 bindSheet：
   * 页头入口和详情页是两个组件，弹层状态只能由页头这一侧可靠驱动。
   */
  @Builder
  publishPanel() {
    Column() {
      Blank()
        .layoutWeight(1)
        .width('100%')
        .onClick((): void => {
          this.publishPanelOn = false;
        })

      Scroll() {
        Column({ space: AppSpacing.MD }) {
          Row({ space: AppSpacing.XS }) {
            SymbolGlyph($r('sys.symbol.info_circle'))
              .fontSize(AppFontSize.BODY)
              .fontColor([this.theme.brandColor()])
            Text('发布版')
              .fontSize(AppFontSize.TITLE_SM)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.app_text_primary'))
            Blank()
            SymbolGlyph($r('sys.symbol.xmark'))
              .fontSize(AppFontSize.BODY_SM)
              .fontColor([$r('app.color.app_text_secondary')])
              .width(AppSize.ICON_SM)
              .height(AppSize.ICON_SM)
              .onClick((): void => {
                this.publishPanelOn = false;
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          Text(this.publishState.platforms.length > 0
            ? '这篇文章同时发布在以下平台，点击可直接打开原文。'
            : '这篇文章只在站内发布，暂无外部平台链接。')
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')

          ForEach(this.publishState.platforms, (p: DocPlatformLink) => {
            Row({ space: AppSpacing.SM }) {
              Column({ space: AppSpacing.XXS }) {
                Text(p.name)
                  .fontSize(AppFontSize.BODY)
                  .fontColor($r('app.color.app_text_primary'))
                Text(p.url)
                  .fontSize(AppFontSize.CAPTION)
                  .fontColor($r('app.color.app_text_secondary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              SymbolGlyph($r('sys.symbol.arrow_up_right'))
                .fontSize(AppFontSize.BODY_SM)
                .fontColor([this.theme.brandColor()])
            }
            .width('100%')
            .padding(AppSpacing.MD)
            .borderRadius(AppRadius.MD)
            .backgroundColor($r('app.color.app_fill_subtle'))
            .onClick((): void => {
              this.openPublishLink(p.url);
            })
          }, (p: DocPlatformLink): string => p.url)
        }
        .width('100%')
        .padding(AppSpacing.LG)
        .alignItems(HorizontalAlign.Start)
      }
      .width(Math.min(480, this.breakpoint.windowWidthVp))
      .constraintSize({ maxHeight: '70%' })
      .padding({ bottom: Math.max(this.windowAdapter.bottomAvoidVp, 0) })
      .borderRadius({ topLeft: AppRadius.XL, topRight: AppRadius.XL })
      .backgroundColor($r('app.color.app_bg_page'))
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0, 0, 0, 0.35)')
  }

  /** 用系统浏览器打开发布版链接（与详情页 openExternally 同款行为）。 */
  private openPublishLink(url: string): void {
    if (url.length === 0) {
      return;
    }
    this.publishPanelOn = false;
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    ctx.openLink(url, { appLinkingOnly: false }).catch((): void => {
      Logger.error('0x1001', 'Index', 'open publish link failed: ' + url);
    });
  }

  @Builder
  pageMap(name: string, param: Object) {
    if (name === AppRoute.HOME_DETAIL) {
      NavDestination() {
        if (param instanceof HomeItem) {
          // 详情页范式（v3.26）：HomeFeature 的 HomeDetailView，数据为 HomeItem 实例
          HomeDetailView({ item: param })
        } else {
          // 兜底：旧调用（传标题字符串）或异常参数——保证不白屏
          Column({ space: AppSpacing.MD }) {
            Text(`详情 · ${param}`)
              .fontSize(AppFontSize.TITLE_SM)
              .fontWeight(FontWeight.Medium)
              .fontColor($r('app.color.app_text_primary'))
            Text('参数不是 HomeItem（兼容旧调用）；「详情页范式」见首页目录第 8 项。')
              .fontSize(AppFontSize.BODY_SM)
              .fontColor($r('app.color.app_text_secondary'))
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .height('100%')
          .padding(AppSpacing.LG)
        }
      }
      .title(this.dstTitle(
        param instanceof HomeItem ? param.title : '详情',
        param instanceof HomeItem ? param.description : `${param}`))
    } else if (name === AppRoute.DEMO_TOKENS) {
      // 样例子页标题样板（×N 有意重复：入口装配层样板，勿抽共享 helper 进 feature）
      NavDestination() {
        DesignTokensView()
      }
      .title('令牌总览')
    } else if (name === AppRoute.DEMO_FEEDBACK) {
      NavDestination() {
        FeedbackFlowView()
      }
      .title('反馈流')
    } else if (name === AppRoute.DEMO_CHARTS) {
      NavDestination() {
        ChartsDashboardView()
      }
      .title('数据看板')
    } else if (name === AppRoute.DEMO_FORM) {
      NavDestination() {
        FormSampleView()
      }
      .title('表单范式')
    } else if (name === AppRoute.DEMO_LIST) {
      NavDestination() {
        ListStateView()
      }
      .title('列表四态')
    } else if (name === AppRoute.DEMO_SEARCH) {
      NavDestination() {
        SearchView()
      }
      .title('搜索场景')
    } else if (name === AppRoute.DEMO_FOLD_HOVER) {
      NavDestination() {
        HoverSplitView()
      }
      .title('悬停态分屏')
    } else if (name === AppRoute.SECTION_NAV) {
      // 示例 Tab 二级导航页（v3.66）：param = gallery / vitalui / scene
      NavDestination() {
        SectionNavView({
          sectionId: `${param}`,
          onOpenGroup: (groupId: string): void => {
            RouterManager.getInstance().push(AppRoute.GALLERY_GROUP, groupId);
          },
          onOpenScene: (sceneId: string): void => {
            this.openSceneById(sceneId);
          }
        })
      }
      .title(sectionNavTitle(`${param}`))
    } else if (name === AppRoute.DEMO_PERMISSION) {
      NavDestination() {
        PermissionSampleView()
      }
      .title('运行时权限')
    } else if (name === AppRoute.DEMO_NETWORK) {
      // v3.95 上架前准备：网络请求页暂不暴露（单机应用形态提交）。
      // 恢复时把下面的 NavDestination 块取消注释、并还原 SectionNav 里的 network 行。
      NavDestination() {
        Text('网络请求示例在本版本暂未开放')
          .fontSize(14)
          .fontColor($r('app.color.app_text_tertiary'))
      }
      .title('网络请求')
    } else if (name === AppRoute.DEMO_LIST_PERF) {
      NavDestination() {
        ListPerfSampleView()
      }
      .title('长列表性能')
    } else if (name === AppRoute.DEMO_A11Y) {
      NavDestination() {
        A11ySampleView()
      }
      .title('无障碍')
    } else if (name === AppRoute.DEMO_LAYOUT_WATERFLOW) {
      NavDestination() {
        LayoutWaterFlowView()
      }
      .title('瀑布流')
    } else if (name === AppRoute.DEMO_LAYOUT_LIST) {
      NavDestination() {
        LayoutListView()
      }
      .title('列表布局')
    } else if (name === AppRoute.DEMO_LAYOUT_GRID) {
      NavDestination() {
        LayoutGridView()
      }
      .title('网格布局')
    } else if (name === AppRoute.DEMO_RDB) {
      NavDestination() {
        RdbSampleView()
      }
      .title('关系型数据库 RDB')
    } else if (name === AppRoute.DEMO_GESTURE) {
      NavDestination() {
        GestureSampleView()
      }
      .title('手势与拖拽')
    } else if (name === AppRoute.DEMO_LAYOUT_RTL) {
      NavDestination() {
        RtlSampleView()
      }
      .title('RTL 与双向文本')
    } else if (name === AppRoute.DEMO_LAYOUT_ADAPTIVE) {
      NavDestination() {
        LayoutAdaptiveView()
      }
      .title('自适应七能力')
    } else if (name === AppRoute.GALLERY_GROUP) {
      // L2 组件分组页（v3.38）：param = basic/visual/platform/app，标题由分组元数据决定
      NavDestination() {
        ComponentGroupView({ groupId: `${param}` })
      }
      .title(galleryGroupTitle(`${param}`))
    } else if (name === AppRoute.LEARN_CHAPTER) {
      // 学习 Tab 章节详情（v3.38）：param = 章节 id，标题取章节标题
      // 图片预览（v1.0.3）：正文内点图时上抛 uri + 图注，压独立预览页（不再走 bindSheet）。
      NavDestination() {
        LearnChapterView({
          chapterId: `${param}`,
          onOpenImage: (uri: string, caption: string): void => {
            this.pathStack.pushPath({ name: DOC_IMAGE_ROUTE, param: new DocImageParam(uri, caption) });
          }
        })
      }
      .title(this.dstTitle('学习', '学习文档'))
      // [kh] 原为 titleBar 菜单，改自绘入口：原生目的地标题栏菜单承载「发布版」按钮
      .menus(this.learnChapterMenus())
    } else if (name === DOC_IMAGE_ROUTE) {
      // 图片预览：独立目的地页（自带返回箭头与转场），不再走 bindSheet。
      // 参数 DocImageParam{ uri, caption } 由 LearnChapterView 的 onOpenImage 传入。
      // [kh] 用原生标题栏（.title + 返回键）而非隐藏标题栏：全屏预览也需要明确退出口。
      NavDestination() {
        CommonImagePreview({
          uri: param instanceof DocImageParam ? param.uri : '',
          caption: param instanceof DocImageParam ? param.caption : '',
          onClose: (): void => {
            this.pathStack.pop();
          }
        })
      }
      .title('图片预览')
      .hideBackButton(false)
    } else if (name === AppRoute.ACCOUNT_SAMPLE) {
      // 账号登录页范式（v3.40 从设置域迁出）：作为模板页面范式展示，不再属于设置
      NavDestination() {
        AccountSampleView()
      }
      .title('账号登录页范式')
    } else if (name === AppRoute.ICON_KIT) {
      // 图标处理（v3.42；[kh] 开鸿移植：分层图标合成能力本平台不可用，视图内部已降级）
      NavDestination() {
        IconKitView()
      }
      .title('图标处理 Kit')
    } else if (name === AppRoute.TRANSITIONS) {
      // 转场动效合集（v3.42）
      NavDestination() {
        TransitionsView({
          onOpenTransitionDetail: (id: string): void => {
            RouterManager.getInstance().push(AppRoute.TRANSITION_DETAIL, id);
          }
        })
      }
      .title('转场动效合集')
    } else if (name === AppRoute.TRANSITION_DETAIL) {
      // 共享元素转场详情（v3.42）：param = 卡片 id
      NavDestination() {
        TransitionDetailView({ cardId: `${param}` })
      }
      .title(this.dstTitle('共享元素转场', '列表卡与详情主体共用 sharedTransition key'))
    } else if (name === AppRoute.SYMBOL_TOOL) {
      NavDestination() {
        SymbolView()
      }
      .title(this.dstTitle('Symbol 能力', '渲染策略 / 多色 / 动效 / 阴影'))
    } else if (name === AppRoute.HASH_TOOL) {
      NavDestination() {
        HashToolView()
      }
      .title(this.dstTitle('哈希校验', 'cryptoFramework 本地摘要'))
    } else if (name === AppRoute.CODEC_TOOL) {
      NavDestination() {
        CodecToolView()
      }
      .title(this.dstTitle('编码工作台', 'Base64 / URL / HTML 实体 / JSON 转义'))
    } else if (name === AppRoute.ID_TOOL) {
      NavDestination() {
        IdToolView()
      }
      .title(this.dstTitle('ID 生成', 'UUID v4 / ULID'))
    } else if (name === AppRoute.REGEX_TOOL) {
      NavDestination() {
        RegexToolView()
      }
      .title(this.dstTitle('正则测试器', '命中 / 捕获组 / 替换预览'))
    } else if (name === AppRoute.JSON_TOOL) {
      NavDestination() {
        JsonToolView()
      }
      .title(this.dstTitle('JSON 工具台', '格式化 / 压缩 / 排序 / 路径'))
    } else if (name === AppRoute.TEMPLATE_ABOUT) {
      // L3 关于模板（v3.38）：这是什么 / 怎么用 / 如何 fork
      NavDestination() {
        TemplateAboutView()
      }
      .title('关于模板')
    } else if (name === AppRoute.HOME_CATALOG) {
      NavDestination() {
        HomeCatalogView({
          onOpenItem: (item: HomeItem): void => {
            this.openHomeTarget(item);
          }
        })
      }
      .title('模板能力')
    } else if (name === AppRoute.DEVICE_CAPABILITY) {
      // 开发工具·设备能力检测（v3.37）：从工具 Tab 卡片进入
      NavDestination() {
        DeviceCapabilityView()
      }
      .title('设备能力检测')
    } else if (isSettingsRoute(name)) {
      // 设置域目的地统一装配（v3.28 收口，TODO-019）：视图 + 标题栏 + 沉浸避让
      // 全部域内自理（SettingsDestination），入口只做一次收口判断
      SettingsDestination({ routeName: name, routeParam: `${param}` })
    } else {
      // 兜底（v3.48）：push 到本入口未注册的目的地时，旧行为是渲染一整页空白
      // （AGC 审核曾因「转场动效合集」空白页驳回）。改为给出可读提示 + 路由名，便于定位。
      NavDestination() {
        Column({ space: AppSpacing.SM }) {
          Text('页面未注册')
            .fontSize(AppFontSize.TITLE_SM)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.app_text_primary'))
          Text(`路由：${name}（该入口 pageMap 缺对应分支）`)
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_secondary'))
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .padding(AppSpacing.LG)
      }
      .title('页面未注册')
    }
  }

  /**
   * 页签级页头主标题：三个页签各有自己的标题，不再共用「趣开发」。
   * 示例页保留应用名（那是它的卖点）；学习页与开发工具页换成内容语义标题。
   */
  private titleMain(): ResourceStr {
    if (this.currentTab === 1) {
      return '跟着模板学鸿蒙';
    }
    if (this.currentTab === 2) {
      return '开发工具';
    }
    return $r('app.string.app_name');
  }

  /** 与 titleMain 配套的副标题（学习/工具页给一句话说明，示例页仍展示运行形态）。 */
  private titleSub(): string {
    if (this.currentTab === 1) {
      return '从安装配置查到多端适配，每篇都能照做';
    }
    if (this.currentTab === 2) {
      return '设备检测 / 图标处理 / 转场动效 / Symbol / 数据处理，共 9 项';
    }
    return `device=${CapabilityManager.getDeviceType()} · bp=${this.breakpoint.breakpoint} · grid=${this.breakpoint.gridColumns()}`;
  }

  build() {
    // 唯一根节点用 Stack：让「发布版」面板盖住顶栏与内容区（原套件靠标题栏同层渲染，
    // 移植后标题栏是本页自绘的 header()，弹层只能在它之上另起一层）。
    Stack() {
      Column() {
        // 顶栏自绘（原套件的导航标题栏已剥离，见 header() 注释）
        this.header()
        Navigation(this.pathStack) {
          this.tabArea()
        }
        .navDestination(this.pageMap)
        // 标题由本页自绘，导航容器隐藏原生标题栏（保留路由栈与转场）
        .hideTitleBar(true)
        .mode(this.breakpoint.isWide() ? NavigationMode.Split : NavigationMode.Stack)
        // Split 分栏右栏空态占位（lg+ 平板/阔折叠；Stack 模式不生效，B01-UI-005）
        .splitPlaceholder(this.getSplitPlaceholder())
        .navBarWidth(this.navBarWidthValue())
        .navBarWidthRange(this.navBarWidthRangeValue())
        // 右栏最小内容宽：防止系统按比例把内容区压到逐字竖排（原套件无此项，主线新增）
        .minContentWidth(360)
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.app_bg_page'))
      // 沉浸式窗口下由页面自行避让系统栏（原套件标题栏的内容避让职责）
      .padding({
        top: this.windowAdapter.topAvoidVp,
        bottom: this.windowAdapter.bottomAvoidVp
      })

      // 「发布版」面板：入口层自己渲染（详情页只把平台数据写进单例）。
      // 放在导航之上，覆盖顶栏与内容区，点击遮罩或叉号关闭。
      if (this.publishPanelOn) {
        this.publishPanel()
      }

      // 首启隐私同意门（开鸿必做）：压在整页最上层，含顶栏与页签 —— 未同意不可用
      // 判定在 aboutToAppear（PrivacyLedger.hasAgreed()），同意后置 false 收起
      if (this.showPrivacyGate) {
        PrivacyGate({
          onAgreed: (): void => {
            this.showPrivacyGate = false;
          },
          onOpenPolicy: (): void => {
            // 打开内置隐私正文（PolicyView，kind='privacy'）——开鸿端该页已改为离线正文
            RouterManager.getInstance().push(AppRoute.POLICY, 'privacy');
          }
        })
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  tabArea() {
    Tabs({ controller: this.tabController }) {
      TabContent() {
        ExamplesView({
          onOpenSectionNav: (sectionId: string): void => {
            RouterManager.getInstance().push(AppRoute.SECTION_NAV, sectionId);
          },
          onOpenGalleryGroup: (groupId: string): void => {
            RouterManager.getInstance().push(AppRoute.GALLERY_GROUP, groupId);
          },
          onOpenScene: (sceneId: string): void => {
            this.openSceneById(sceneId);
          },
          onOpenCatalog: (): void => {
            RouterManager.getInstance().push(AppRoute.HOME_CATALOG);
          },
          onOpenTokens: (): void => {
            RouterManager.getInstance().push(AppRoute.DEMO_TOKENS);
          },
          onOpenTemplate: (): void => {
            RouterManager.getInstance().push(AppRoute.TEMPLATE_ABOUT);
          }
        })
      }
      .tabBar(this.tabsBar[0])
      // 页头标题按页签切换（原套件由 titleBar 自己读 currentTab，移植后由本页维护）
      .onWillShow((): void => {
        this.currentTab = 0;
      })

      TabContent() {
        LearnView({
          onOpenChapter: (chapterId: string): void => {
            RouterManager.getInstance().push(AppRoute.LEARN_CHAPTER, chapterId);
          }
        })
      }
      .tabBar(this.tabsBar[1])
      .onWillShow((): void => {
        this.currentTab = 1;
      })

      TabContent() {
        ToolsView({
          paneWidthVp: this.navPaneWidthVp(),
          onOpenTool: (id: string): void => {
            this.openDevTool(id);
          }
        })
      }
      .tabBar(this.tabsBar[2])
      .onWillShow((): void => {
        this.currentTab = 2;
      })
    }
    .layoutWeight(1)
    // 页签恒在底部：宽屏走 Split 时页签落在左栏底部即可；
    // 若按宽屏切 BarPosition.Start，页签会飞到左栏顶部夹在标题与列表之间（Pura X Max 实测），与 2in1 不一致
    .barPosition(BarPosition.End)
    // [kh] 不开 barOverlap：内容无需延伸到页签之下（HDS 的悬浮页签与材质已剥离），
    // 且开它会让页签栏在 PC 全屏下被压成 2px 高（KaihongOS 实测，页签不可见只剩可点区域）。
    .barHeight(56)
    // [kh] 开鸿移植：原设计套件的悬浮页签样式（adaptToHandedness / barBottomMargin /
    // IMMERSIVE 材质）在 OpenHarmony SDK 23 无对应接口，整块删除；
    // 页签栏贴近底部时的系统栏避让由根 Column 的 bottomAvoidVp padding 承担。
  }
}
