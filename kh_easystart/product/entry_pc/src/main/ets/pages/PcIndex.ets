import {
  BreakpointManager,
  BreakpointType,
  CapabilityManager,
  HoverStore,
  RouterManager,
  WindowAdapter
} from '@quizzyjoy/platform';
import { AppRoute } from '@easystart/app-routes';
import { isSettingsRoute, SettingsDestination } from '@easystart/app-settings';
import {
  AccountSampleView,
  ChartsDashboardView,
  CodecToolView,
  HashToolView,
  IconKitView,
  IdToolView,
  JsonToolView,
  RegexToolView,
  SymbolView,
  TransitionDetailView,
  TransitionsView,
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
  sectionNavTitle,
} from '@easystart/demo-feature';
import { CommonImagePreview } from '@easystart/app-component';
import {
  HomeDetailView,
  HomeItem,
  HomeListView,
  HomeTarget
} from '@easystart/home-feature';
import { AppFontSize, AppRadius, AppSize, AppSpacing, Logger } from '@quizzyjoy/foundation';
import { UiThemeManager } from '@quizzyjoy/vitalui';
import { TabsBarModel } from '../model/TabsBarModel';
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
 * 2in1（PC）专用入口首页（v2.3.2）。
 *
 * 结构与 pages/Index 同源（Tab 一律 Tabs、导航一律 Navigation；开鸿移植线已剥离华为独占设计能力），
 * 差异定位：PC 自由窗口可任意调整大小，断点逻辑必须保留（窗口拉窄即回 sm/md 布局）；
 * PC 专属交互（键鼠 hover、右键菜单、快捷键）在业务视图内按 CapabilityManager 分支扩展。
 */
/** 图片预览路由名（入口 pageMap 的 docImage destination）。 */
const DOC_IMAGE_ROUTE: string = 'learndoc.image';

@Entry
@ComponentV2
struct PcIndex {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  /** 底部安全区数值（「发布版」面板贴底时避让手势条）。 */
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 悬停态全局信号（鼠标是否在页面内）；元素级高亮走 hoverEffect，见 HomeListView。 */
  @Local hoverStore: HoverStore = HoverStore.getInstance();
  @Local pathStack: NavPathStack = new NavPathStack();
  private tabController: TabsController = new TabsController();
  /** 当前根页签（0 示例 / 1 学习 / 2 开发工具）：顶层标题按它切换（与 pages/Index 同源策略）。 */
  @Local currentTab: number = 0;
  /** 文章「发布版」信息（按钮在 LEARN_CHAPTER 的 menus 右上角）。 */
  @Local publishState: DocPublishState = DocPublishState.get();
  /** 「发布版」面板显隐：入口层自己管（详情页只负责把平台数据写进单例）。 */
  @Local publishPanelOn: boolean = false;
  /** 学习页搜索栏状态：收起时顶层 menus 多一个放大镜（与齿轮并排，与 pages/Index 同源）。 */
  @Local learnSearch: LearnSearchState = LearnSearchState.getInstance();
  /** 运行时主题：页签选中色跟随换肤（传 hex，见 TabsBarModel 注释）。 */
  @Local theme: UiThemeManager = UiThemeManager.getInstance();
  /** 页签样式（BottomTabBarStyle 不响应状态，主题变化时用新颜色重建）。 */
  @Local tabsBar: BottomTabBarStyle[] = TabsBarModel.getTabBarByPage(UiThemeManager.getInstance().effectiveAccent());
  /** Split 分栏右栏空态占位（aboutToAppear 中构建，getUIContext 就绪后可用） */
  private splitPlaceholder: ComponentContent<Object> | undefined = undefined;
  /**
   * 分栏宽度约束（xl 分栏生效）：左栏 600~720vp。
   *
   * hm 2026-12-01 实测裁定：左栏不能太窄（早先 320~440 时学习页只能单列、右侧大片空态），
   * 加宽后学习页能在左栏排三列、右栏仍留 300vp 以上给详情。
   * [kh] 原生 Navigation 的 `navBarWidthRange` 只接受 `[Dimension, Dimension]` 元组，
   * 故仍用元组并显式标类型，避免字面量被推断成 number[]。
   */
  private navBarRange: [Dimension, Dimension] = [600, 720];

  /**
   * PC 分栏阈值（v3.31 实测裁定）：**仅 xl（≥1440vp）分栏**。
   *
   * bp_2in1 实证：lg（840~1440vp，实测窗口 868vp）下 Split 后左栏仅 320~440vp，
   * Tabs 页签被压到内容区上方并与 Swiper 重叠——`uiInput click` 落在内容层，
   * 页签实际不可点（点「首页」反而触发画廊内部视图切换）。同窗口改用 Stack 后
   * 页签落到底部、与手机/平板同构，交互正常。故 PC 只在 xl 具备双栏空间时拆分。
   */
  private isPcSplit(): boolean {
    return this.breakpoint.breakpoint === BreakpointType.XL;
  }

  /**
   * 分栏左栏的数值宽度（vp），0 = 当前未分栏；供子视图按容器宽算列数。
   *
   * **PC 全屏（bp=xl）必须传这个**：`isPcSplit()` 在 xl 下会分栏，左栏只有 340~420vp；
   * 若子视图（如 `ToolsView`）拿不到这个宽度、退回按整窗宽算列数，
   * 就会算出 4 列塞进 340~420 的窄栏里 —— 表现为「Tab2 开发工具页布局塌陷、卡片标题被截成两个字」。
   */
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

  /** 切主题包 / 改强调色时重建页签样式，让选中态跟上主题色。 */
  @Monitor('theme.presetId', 'theme.accentColor')
  onThemeChanged(): void {
    this.tabsBar = TabsBarModel.getTabBarByPage(this.theme.effectiveAccent());
  }

  aboutToAppear(): void {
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
      // v3.38：示例首页即画廊入口（L1），深链落到 Tab0
      this.tabController.changeIndex(0);
    }
  }

  /** build 期取占位节点（aboutToAppear 必先于 build，兜底懒建消除非空断言）。 */
  private getSplitPlaceholder(): ComponentContent<Object> {
    if (!this.splitPlaceholder) {
      this.splitPlaceholder = new ComponentContent<Object>(
        this.getUIContext(), wrapBuilder(splitPlaceholderBuilder));
    }
    return this.splitPlaceholder;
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

  /** 打开设置独立子页（首页标题栏齿轮回调）。 */
  private openSettings(): void {
    RouterManager.getInstance().push(AppRoute.SETTINGS);
  }

  /** 场景卡 id -> DemoSample -> openDemoPage（v3.38 示例首页场景行用）。 */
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

  /**
   * 模板能力目录分发（v3.26；v3.38 收口为三项）：feature 只上抛 HomeTarget 语义，
   * 路由名映射唯一出处在入口。设置 / 详情走 push；设备能力切换到底部「开发工具」Tab。
   */
  /** 开发工具分发（v3.46）：与手机端同一套 id → 路由映射。 */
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
      case 'symbol':
        RouterManager.getInstance().push(AppRoute.SYMBOL_TOOL);
        break;
      case 'jsontool':
        RouterManager.getInstance().push(AppRoute.JSON_TOOL);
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
   * 标题栏菜单槽：设置齿轮，所有 tab 常显（v3.12.1 用户裁定）。
   * 开鸿线改用 Navigation 原生 menus（NavigationMenuItem）：图标必须走 `symbolIcon`
   * （`icon` 只接受图片资源，传 sys.symbol 会空白），value 给空串保持纯图标观感。
   *
   * [kh] 原为 HDS titleBar 菜单，改原生 menus：hm 新版在学习页搜索条收起时，
   * 菜单槽里多一个放大镜（点它展开页面内搜索条）。这里同样用原生菜单项追加，
   * 排在齿轮之前，位置语义与 hm 的 titleBar 菜单槽一致。
   */
  private navMenus(): Array<NavigationMenuItem> {
    if (this.currentTab === 1 && this.learnSearch.collapsed) {
      return [
        {
          value: '',
          symbolIcon: new SymbolGlyphModifier($r('sys.symbol.magnifyingglass')),
          action: (): void => {
            this.learnSearch.requestExpand();
          }
        },
        {
          value: '',
          symbolIcon: new SymbolGlyphModifier($r('sys.symbol.gearshape_fill')),
          action: (): void => {
            this.openSettings();
          }
        }
      ];
    }
    return [
      {
        value: '',
        symbolIcon: new SymbolGlyphModifier($r('sys.symbol.gearshape_fill')),
        action: (): void => {
          this.openSettings();
        }
      }
    ];
  }

  /**
   * 文档详情页菜单：「发布版」入口。
   *
   * 点击只置 `publishPanelOn = true`，面板内容由入口层 `publishPanel()` 渲染
   * （详情页只负责把 platforms 写进 DocPublishState 单例）。
   *
   * [kh] 原为 HDS titleBar 菜单，改原生 menus（NavigationMenuItem）：
   * 图标走 `symbolIcon`（SymbolGlyphModifier），value 空串 = 纯图标。
   */
  private learnChapterMenus(): Array<NavigationMenuItem> {
    return [
      {
        value: '',
        symbolIcon: new SymbolGlyphModifier($r('sys.symbol.arrow_up_right')),
        action: (): void => {
          this.publishPanelOn = true;
        }
      }
    ];
  }

  /**
   * 「发布版」面板：列出当前文章发布过的平台与原文链接。
   *
   * 由入口层直接渲染（`if (this.publishPanelOn)`），不经过详情页的 bindSheet：
   * 顶栏菜单与详情页是两个组件，弹层状态只能由菜单这一侧可靠驱动。
   */
  @Builder
  publishPanel() {
    Column() {
      // 遮罩区（点空白关闭）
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
      Logger.error('0x1001', 'PcIndex', 'open publish link failed: ' + url);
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
      // 开鸿线：华为独占标题栏配置整块删除，改用 NavDestination 原生标题栏（标题 + 系统返回键）
      .title({
        main: param instanceof HomeItem ? param.title : '详情',
        sub: param instanceof HomeItem ? param.description : `${param}`
      })
    } else if (name === AppRoute.DEMO_TOKENS) {
      // 样例子页标题栏样板（×6 有意重复：入口装配层样板，勿抽共享 helper 进 feature）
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
      NavDestination() {
        ComponentGroupView({ groupId: `${param}` })
      }
      .title(galleryGroupTitle(`${param}`))
    } else if (name === AppRoute.LEARN_CHAPTER) {
      NavDestination() {
        LearnChapterView({
          chapterId: `${param}`,
          onOpenImage: (uri: string, caption: string): void => {
            this.pathStack.pushPath({ name: DOC_IMAGE_ROUTE, param: new DocImageParam(uri, caption) });
          }
        })
      }
      // [kh] 原为 HDS 的 titleBar（含系统材质 / 安全区避让），
      // 改用 NavDestination 原生标题 + 原生 menus（发布版入口，见 learnChapterMenus）。
      .title({ main: '学习', sub: '学习文档' })
      .menus(this.learnChapterMenus())
    } else if (name === DOC_IMAGE_ROUTE) {
      // 图片预览：独立 NavDestination 页（自带返回箭头与转场），不再走 bindSheet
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
    } else if (name === AppRoute.ACCOUNT_SAMPLE) {
      // 账号登录页范式（v3.40 从设置域迁出）
      NavDestination() {
        AccountSampleView()
      }
      .title('账号登录页范式')
    } else if (name === AppRoute.ICON_KIT) {
      // UI Design Kit 图标处理（v3.48 补齐 PC 入口缺注册：此前 push 后无匹配目的地 → 整页空白）
      NavDestination() {
        IconKitView()
      }
      .title('图标处理 Kit')
    } else if (name === AppRoute.TRANSITIONS) {
      // 转场动效合集（v3.48 补齐 PC 入口缺注册）
      NavDestination() {
        TransitionsView({
          onOpenTransitionDetail: (id: string): void => {
            RouterManager.getInstance().push(AppRoute.TRANSITION_DETAIL, id);
          }
        })
      }
      .title('转场动效合集')
    } else if (name === AppRoute.TRANSITION_DETAIL) {
      // 共享元素转场详情（v3.48 补齐 PC 入口缺注册）：param = 卡片 id
      NavDestination() {
        TransitionDetailView({ cardId: `${param}` })
      }
      .title({ main: '共享元素转场', sub: '列表卡与详情主体共用 sharedTransition key' })
    } else if (name === AppRoute.SYMBOL_TOOL) {
      NavDestination() {
        SymbolView()
      }
      .title({ main: 'Symbol 能力', sub: '渲染策略 / 多色 / 动效 / 阴影' })
    } else if (name === AppRoute.HASH_TOOL) {
      NavDestination() {
        HashToolView()
      }
      .title({ main: '哈希校验', sub: 'cryptoFramework 本地摘要' })
    } else if (name === AppRoute.CODEC_TOOL) {
      NavDestination() {
        CodecToolView()
      }
      .title({ main: '编码工作台', sub: 'Base64 / URL / HTML 实体 / JSON 转义' })
    } else if (name === AppRoute.ID_TOOL) {
      NavDestination() {
        IdToolView()
      }
      .title({ main: 'ID 生成', sub: 'UUID v4 / ULID' })
    } else if (name === AppRoute.REGEX_TOOL) {
      NavDestination() {
        RegexToolView()
      }
      .title({ main: '正则测试器', sub: '命中 / 捕获组 / 替换预览' })
    } else if (name === AppRoute.JSON_TOOL) {
      NavDestination() {
        JsonToolView()
      }
      .title({ main: 'JSON 工具台', sub: '格式化 / 压缩 / 排序 / 路径' })
    } else if (name === AppRoute.TEMPLATE_ABOUT) {
      NavDestination() {
        TemplateAboutView()
      }
      .title('关于模板')
    } else if (name === AppRoute.HOME_CATALOG) {
      NavDestination() {
        HomeListView({
          onOpenDetail: (item: HomeItem): void => {
            this.openHomeTarget(item);
          }
        })
      }
      .title('模板能力')
    } else if (name === AppRoute.DEVICE_CAPABILITY) {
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
      // （AGC 审核就是因此驳回「转场动效合集」）。改为给出可读提示 + 路由名，便于定位。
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

  /** 页签级页头：2in1 入口的示例页保留应用名 + 设备信息，学习/工具页给内容语义标题。 */
  private titleMain(): ResourceStr {
    if (this.currentTab === 1) {
      return '跟着模板学鸿蒙';
    }
    if (this.currentTab === 2) {
      return '开发工具';
    }
    return $r('app.string.app_name');
  }

  /** 与 titleMain 配套的副标题：学习/工具页给一句话说明，示例页仍展示运行形态。 */
  private titleSub(): string {
    if (this.currentTab === 1) {
      return '从安装配置查到多端适配，每篇都能照做';
    }
    if (this.currentTab === 2) {
      return '设备检测 / 图标处理 / 转场动效 / Symbol / 数据处理，共 9 项';
    }
    return `2in1 入口 · device=${CapabilityManager.getDeviceType()} · bp=${this.breakpoint.breakpoint} · grid=${this.breakpoint.gridColumns()}`;
  }

  build() {
    Stack() {
      Column() {
        Navigation(this.pathStack) {
          this.tabArea()
        }
        .navDestination(this.pageMap)
        // 开鸿线：华为独占的标题栏配置整块删除（scrollEffectOpts / 系统材质 / 安全区避让均为
        // 该 Kit 专有能力），改用 Navigation 原生标题栏 + 原生 menus 菜单槽；
        // 标题按当前页签切换（main/sub 由 titleMain()/titleSub() 给）。
        .title({
          main: this.titleMain(),
          sub: this.titleSub()
        })
        .hideBackButton(true)
        .hideToolBar(true)
        // 菜单槽：学习页搜索放大镜（搜索条收起时）+ 设置齿轮。
        // [kh] 原为 HDS titleBar 菜单，改原生 menus（见 navMenus 注释）
        .menus(this.navMenus())
        // 仅 xl 分栏（见 isPcSplit 注释）：lg 及以下走 Stack，页签落到底部，交互与手机同构
        .mode(this.isPcSplit() ? NavigationMode.Split : NavigationMode.Stack)
        // 分栏宽度约束（xl 分栏时生效，取值见 navBarRange）
        .navBarWidthRange(this.navBarRange)
        .minContentWidth(360)
        // Split 分栏右栏空态占位（PC 恒为 wide，占位在 2in1 上最常驻；B01-UI-005）
        .splitPlaceholder(this.getSplitPlaceholder())
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.app_bg_page'))
      // 鼠标悬停全局信号（v3.31）：HoverStore.isHover 从此有真实来源，
      // 供 PC 专属交互（悬浮控制条 / 快捷键提示等）按需消费。
      .onHover((isHover: boolean) => {
        this.hoverStore.reportHover(isHover);
      })

      // 「发布版」面板：入口层自己渲染（详情页只把平台数据写进单例）。
      // 放在 Navigation 之上，覆盖标题栏与内容区，点击遮罩或叉号关闭。
      if (this.publishPanelOn) {
        this.publishPanel()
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
      // 页签切到前台时更新 currentTab：顶层标题（titleMain/titleSub）与菜单槽跟着变
      .onWillShow((): void => {
        this.currentTab = 0;
      })

      TabContent() {
        LearnView({
          paneWidthVp: this.navPaneWidthVp(),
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
    // 页签恒在底部：分栏时若用 BarPosition.Start，页签栏会压在内容区顶部、
    // 与学习页的搜索框重叠（用户 2026-12-01 实测反馈）。
    .barPosition(BarPosition.End)
    // 分栏时页签栏**独立占位**（不悬浮、不覆盖内容）：barOverlap(true) 会把页签栏压在
    // 列表最后一张卡片上（用户 2026-12-01 全屏实测）。非分栏仍保留沉浸悬浮观感。
    // 开鸿线：华为独占的悬浮页签栏配置（跟随交互手切换左右 / 底部边距 / 沉浸材质）
    // 整块删除——OpenHarmony 原生 Tabs 无对应属性，视觉降级为普通底/侧页签栏。
    .barOverlap(!this.isPcSplit())
  }
}
