import { BreakpointManager, BreakpointType, CapabilityManager, RouterManager, WindowAdapter } from '@quizzyjoy/platform';
import { AppRoute } from '@easystart/app-routes';
import { isSettingsRoute, SettingsDestination } from '@easystart/app-settings';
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
import {
  HdsNavigation,
  HdsNavigationMenuContentOptions,
  HdsNavDestination,
  HdsTabs,
  HdsTabsController,
  ScrollEffectType,
  hdsMaterial
} from '@kit.UIDesignKit';
import { ComponentContent } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';

/**
 * lg+ Split 分栏右栏空态占位（B01-UI-005）。
 * 仅在 HdsNavigation 处于 Split 且路由栈为空时由组件渲染；Stack 模式不参与布局。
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
 * 入口只做装配：Tab 一律 HdsTabs，导航一律 HdsNavigation + HdsNavDestination，
 * 业务视图全部来自 @easystart/home-feature，本页不含业务逻辑。
 * 断点值来自平台（UIContext 断点枚举），页面不硬编码阈值。
 *
 * 注意：
 * 1. @Entry 组件的 build 必须有唯一容器根节点，HdsNavigation 不被识别为容器，
 *    因此这里用 Column 包一层。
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
  private tabController: HdsTabsController = new HdsTabsController();
  /** 运行时主题：页签选中色跟随换肤（传 hex，见 TabsBarModel 注释）。 */
  @Local theme: UiThemeManager = UiThemeManager.getInstance();
  /** 页签样式（BottomTabBarStyle 不响应状态，主题变化时用新颜色重建）。 */
  @Local tabsBar: BottomTabBarStyle[] = TabsBarModel.getTabBarByPage(UiThemeManager.getInstance().effectiveAccent());
  /**
   * 当前根页签（0 示例 / 1 学习 / 2 开发工具）。
   * titleBar 的标题与副标题按它切换 —— 三个页签内容语义不同，共用一个「趣开发」标题会让
   * 学习页/工具页没有自己的页头（用户 2026-11-27 要求解耦）。
   */
  @Local currentTab: number = 0;
  /** 文章「发布版」信息（按钮在 LEARN_CHAPTER 的 titleBar 右上角）。 */
  @Local publishState: DocPublishState = DocPublishState.get();
  /** 「发布版」面板显隐：入口层自己管（详情页只负责把平台数据写进单例）。 */
  @Local publishPanelOn: boolean = false;
  /** 学习页搜索栏状态：收起时 titleBar 菜单槽里多一个放大镜（与齿轮并排，EasyMath 同款结构）。 */
  @Local learnSearch: LearnSearchState = LearnSearchState.getInstance();
  /** Split 分栏右栏空态占位（aboutToAppear 中构建，getUIContext 就绪后可用） */
  private splitPlaceholder: ComponentContent<Object> | undefined = undefined;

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

  /** build 期取占位节点（aboutToAppear 必先于 build，兜底懒建消除非空断言）。 */
  /**
   * 首页分栏阈值（B01-UI-001，与 PcIndex 对齐）：**仅 xl（≥1440vp）分栏**。
   *
   * lg（840~1440vp）分栏后左栏只有 340~440vp，HdsTabs 页签被压到内容区上方并与
   * Swiper 重叠、点击落到内容层（PcIndex 在 bp_2in1 lg 窗口的实测结论）。lg 及以下
   * 改走 Stack，页签落到底部，交互与手机同构；xl 才具备双栏空间。
   */
  private isSplit(): boolean {
    return this.breakpoint.breakpoint === BreakpointType.XL;
  }

  /** 分栏左栏的数值宽度（vp），0 = 当前未分栏；供子视图按容器宽算列数。 */
  private navPaneWidthVp(): number {
    if (!this.isSplit()) {
      return 0;
    }
    const w: number = this.breakpoint.windowWidthVp;
    if (w <= 0) {
      return 400;
    }
    return Math.min(420, Math.max(340, Math.round(w * 0.32)));
  }

  private navBarWidthValue(): Length {
    if (!this.isSplit()) {
      return '100%';
    }
    const w: number = this.breakpoint.windowWidthVp;
    const pct: number = w > 0 ? Math.round(w * 0.32) : 400;
    return Math.min(420, Math.max(340, pct));
  }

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

  /** 打开设置独立子页（首页 titleBar 齿轮回调）。 */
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
   * titleBar 菜单槽：设置齿轮，所有 tab 常显（v3.12.1 用户裁定）。
   * 用具名方法返回菜单对象，保持 ArkTS 对象字面量类型推断清晰。
   */
  private titleBarMenu(): HdsNavigationMenuContentOptions {
    // 学习页搜索条收起时，顶栏补一个放大镜（与齿轮并排）——点它展开页面内搜索条。
    if (this.currentTab === 1 && this.learnSearch.collapsed) {
      return {
        value: [
          {
            content: {
              icon: $r('sys.symbol.magnifyingglass'),
              action: (): void => {
                this.learnSearch.requestExpand();
              }
            }
          },
          {
            content: {
              icon: $r('sys.symbol.gearshape_fill'),
              action: (): void => {
                this.openSettings();
              }
            }
          }
        ]
      };
    }
    return {
      value: [
        {
          content: {
            icon: $r('sys.symbol.gearshape_fill'),
            action: (): void => {
              this.openSettings();
            }
          }
        }
      ]
    };
  }

  /**
   * 文档详情页 titleBar 菜单：「发布版」入口。
   *
   * 文章有平台链接（front-matter 的 platforms）才出现，没有则返回空菜单——
   * HdsNavDestination 的 menu.value 传空数组时不渲染按钮，标题栏保持原样。
   * 点击只置 `show=true`，真正的内容由 LearnChapterView 里订阅同一单例的 bindSheet 呈现。
   */
  private learnChapterMenu(): HdsNavigationMenuContentOptions {
    return {
      value: [
        {
          content: {
            icon: $r('sys.symbol.arrow_up_right'),
            action: (): void => {
              this.publishPanelOn = true;
            }
          }
        }
      ]
    };
  }

  /**
   * 「发布版」面板：列出当前文章发布过的平台与原文链接。
   *
   * 由入口层直接渲染（`if (this.publishPanelOn)`），不经过详情页的 bindSheet：
   * titleBar 和详情页是两个组件，弹层状态只能由标题栏这一侧可靠驱动。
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
      HdsNavDestination() {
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
      // 详情页官方标题栏：沉浸光感材质 + 内容区自动避让 titlebar（enableComponentSafeArea）
      .titleBar({
        content: {
          title: {
            mainTitle: param instanceof HomeItem ? param.title : '详情',
            subTitle: param instanceof HomeItem ? param.description : `${param}`
          }
        },
        style: {
          scrollEffectOpts: {
            enableScrollEffect: false,
            scrollEffectType: ScrollEffectType.GRADIENT_BLUR
          },
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      // 组件自带避让：内容区延伸至系统安全区，titlebar 遮挡与避让由 HdsNavDestination 协调
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_TOKENS) {
      // 样例子页标题栏样板（×6 有意重复：入口装配层样板，勿抽共享 helper 进 feature）
      HdsNavDestination() {
        DesignTokensView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '令牌总览'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_FEEDBACK) {
      HdsNavDestination() {
        FeedbackFlowView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '反馈流'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_CHARTS) {
      HdsNavDestination() {
        ChartsDashboardView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '数据看板'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_FORM) {
      HdsNavDestination() {
        FormSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '表单范式'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_LIST) {
      HdsNavDestination() {
        ListStateView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '列表四态'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_SEARCH) {
      HdsNavDestination() {
        SearchView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '搜索场景'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_FOLD_HOVER) {
      HdsNavDestination() {
        HoverSplitView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '悬停态分屏'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.SECTION_NAV) {
      // 示例 Tab 二级导航页（v3.66）：param = gallery / vitalui / scene
      HdsNavDestination() {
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
      .titleBar({
        content: {
          title: {
            mainTitle: sectionNavTitle(`${param}`)
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_PERMISSION) {
      HdsNavDestination() {
        PermissionSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '运行时权限'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_NETWORK) {
      // v3.95 上架前准备：网络请求页暂不暴露（单机应用形态提交）。
      // 恢复时把下面的 HdsNavDestination 块取消注释、并还原 SectionNav 里的 network 行。
      HdsNavDestination() {
        Text('网络请求示例在本版本暂未开放')
          .fontSize(14)
          .fontColor($r('app.color.app_text_tertiary'))
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '网络请求'
          }
        }
      })
    } else if (name === AppRoute.DEMO_LIST_PERF) {
      HdsNavDestination() {
        ListPerfSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '长列表性能'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_A11Y) {
      HdsNavDestination() {
        A11ySampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '无障碍'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_LAYOUT_WATERFLOW) {
      HdsNavDestination() {
        LayoutWaterFlowView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '瀑布流'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_LAYOUT_LIST) {
      HdsNavDestination() {
        LayoutListView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '列表布局'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_LAYOUT_GRID) {
      HdsNavDestination() {
        LayoutGridView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '网格布局'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_RDB) {
      HdsNavDestination() {
        RdbSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '关系型数据库 RDB'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_GESTURE) {
      HdsNavDestination() {
        GestureSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '手势与拖拽'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_LAYOUT_RTL) {
      HdsNavDestination() {
        RtlSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: 'RTL 与双向文本'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEMO_LAYOUT_ADAPTIVE) {
      HdsNavDestination() {
        LayoutAdaptiveView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '自适应七能力'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.GALLERY_GROUP) {
      // L2 组件分组页（v3.38）：param = basic/visual/platform/app，标题由分组元数据决定
      HdsNavDestination() {
        ComponentGroupView({ groupId: `${param}` })
      }
      .titleBar({
        content: {
          title: {
            mainTitle: galleryGroupTitle(`${param}`)
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.LEARN_CHAPTER) {
      // 学习 Tab 章节详情（v3.38）：param = 章节 id，标题取章节标题
      HdsNavDestination() {
        LearnChapterView({
          chapterId: `${param}`,
          onOpenImage: (uri: string, caption: string): void => {
            this.pathStack.pushPath({ name: DOC_IMAGE_ROUTE, param: new DocImageParam(uri, caption) });
          }
        })
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '学习',
            subTitle: '学习文档'
          },
          // 「发布版」入口：只在当前文章有平台链接时出现（LearnChapterView 加载完 doc 后
          // 通过 DocPublishState 单例写入；点击置 show=true，由详情页的 bindSheet 弹面板）
          menu: this.learnChapterMenu()
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === DOC_IMAGE_ROUTE) {
      // 图片预览：独立 HdsNavDestination 页（自带返回箭头与转场），不再走 bindSheet。
      // 参数 DocImageParam{ uri, caption } 由 LearnChapterView 的 onOpenImage 传入。
      HdsNavDestination() {
        CommonImagePreview({
          uri: param instanceof DocImageParam ? param.uri : '',
          caption: param instanceof DocImageParam ? param.caption : '',
          onClose: (): void => {
            this.pathStack.pop();
          }
        })
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '图片预览'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .hideBackButton(false)
    } else if (name === AppRoute.ACCOUNT_SAMPLE) {
      // 账号登录页范式（v3.40 从设置域迁出）：作为模板页面范式展示，不再属于设置
      HdsNavDestination() {
        AccountSampleView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '账号登录页范式'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.ICON_KIT) {
      // UI Design Kit 图标处理（v3.42）
      HdsNavDestination() {
        IconKitView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '图标处理 Kit'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.TRANSITIONS) {
      // 转场动效合集（v3.42）
      HdsNavDestination() {
        TransitionsView({
          onOpenTransitionDetail: (id: string): void => {
            RouterManager.getInstance().push(AppRoute.TRANSITION_DETAIL, id);
          }
        })
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '转场动效合集'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.TRANSITION_DETAIL) {
      // 共享元素转场详情（v3.42）：param = 卡片 id
      HdsNavDestination() {
        TransitionDetailView({ cardId: `${param}` })
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '共享元素转场',
            subTitle: '列表卡与详情主体共用 sharedTransition key'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
        } else if (name === AppRoute.SYMBOL_TOOL) {
      HdsNavDestination() {
        SymbolView()
      }
      .titleBar({
        content: { title: { mainTitle: 'Symbol 能力', subTitle: '渲染策略 / 多色 / 动效 / 阴影' } },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.HASH_TOOL) {
      HdsNavDestination() {
        HashToolView()
      }
      .titleBar({
        content: { title: { mainTitle: '哈希校验', subTitle: 'cryptoFramework 本地摘要' } },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.CODEC_TOOL) {
      HdsNavDestination() {
        CodecToolView()
      }
      .titleBar({
        content: { title: { mainTitle: '编码工作台', subTitle: 'Base64 / URL / HTML 实体 / JSON 转义' } },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.ID_TOOL) {
      HdsNavDestination() {
        IdToolView()
      }
      .titleBar({
        content: { title: { mainTitle: 'ID 生成', subTitle: 'UUID v4 / ULID' } },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.REGEX_TOOL) {
      HdsNavDestination() {
        RegexToolView()
      }
      .titleBar({
        content: { title: { mainTitle: '正则测试器', subTitle: '命中 / 捕获组 / 替换预览' } },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.JSON_TOOL) {
      HdsNavDestination() {
        JsonToolView()
      }
      .titleBar({
        content: { title: { mainTitle: 'JSON 工具台', subTitle: '格式化 / 压缩 / 排序 / 路径' } },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.TEMPLATE_ABOUT) {
      // L3 关于模板（v3.38）：这是什么 / 怎么用 / 如何 fork
      HdsNavDestination() {
        TemplateAboutView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '关于模板'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.HOME_CATALOG) {
      HdsNavDestination() {
        HomeCatalogView({
          onOpenItem: (item: HomeItem): void => {
            this.openHomeTarget(item);
          }
        })
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '模板能力'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (name === AppRoute.DEVICE_CAPABILITY) {
      // 开发工具·设备能力检测（v3.37）：从工具 Tab 卡片进入
      HdsNavDestination() {
        DeviceCapabilityView()
      }
      .titleBar({
        content: {
          title: {
            mainTitle: '设备能力检测'
          }
        },
        style: {
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        avoidLayoutSafeArea: true,
        enableComponentSafeArea: true
      })
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
    } else if (isSettingsRoute(name)) {
      // 设置域目的地统一装配（v3.28 收口，TODO-019）：视图 + titleBar + 沉浸避让
      // 全部域内自理（SettingsDestination），入口只做一次收口判断
      SettingsDestination({ routeName: name, routeParam: `${param}` })
    } else {
      // 兜底（v3.48）：push 到本入口未注册的目的地时，旧行为是渲染一整页空白
      // （AGC 审核曾因「转场动效合集」空白页驳回）。改为给出可读提示 + 路由名，便于定位。
      HdsNavDestination() {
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
      .titleBar({ content: { title: { mainTitle: '页面未注册' } } })
    }
  }

  /**
   * 页签级页头：三个页签各有自己的标题，不再共用「趣开发」。
   * 示例页保留应用名 + 设备/断点信息（那是它的卖点）；学习页与开发工具页换成内容语义标题。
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
    Stack() {
      Column() {
        HdsNavigation(this.pathStack) {
          this.tabArea()
        }
        .navDestination(this.pageMap)
      // 官方标题栏（沉浸光感材质）：标题栏按钮 ADAPTIVE 材质随系统算力自适应
      .titleBar({
        content: {
          title: {
            mainTitle: this.titleMain(),
            subTitle: this.titleSub()
          },
          // 设置齿轮：所有 tab 常显（v3.12.1 用户裁定；HdsTitleBar 菜单槽，点击进 SETTINGS 独立子页）
          menu: this.titleBarMenu()
        },
        style: {
          // 滚动渐变模糊生效（官方示例）：列表滚动时 titleBar 呈现 GRADIENT_BLUR
          scrollEffectOpts: {
            enableScrollEffect: true,
            scrollEffectType: ScrollEffectType.GRADIENT_BLUR
          },
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        },
        // 组件自带避让属性：内容区自动避让 titlebar（组件安全区启用）
        avoidLayoutSafeArea: true, // ① titlebar 主动避让状态栏
        enableComponentSafeArea: true // ② 内容区自动避让 titlebar
      })
      // 内容延伸系统安全区，状态栏/手势条避让由 HdsNavigation 协调（官方沉浸光感完整姿势）
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      .mode(this.isSplit() ? NavigationMode.Split : NavigationMode.Stack)
      // Split 分栏右栏空态占位（xl 才分栏；Stack 模式不生效，B01-UI-001/005）
      .splitPlaceholder(this.getSplitPlaceholder())
      .navBarWidth(this.navBarWidthValue())
      // 上下限与 navPaneWidthVp 的取值区间保持一致，避免拖动分隔条后列数错算（B01-UI-001）
      .navBarWidthRange({ minWidth: 340, maxWidth: 420 })
      // 右栏最小内容宽：防止系统按比例把内容区压到逐字竖排
      .minContentWidth(360)
      .width('100%')
      .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.app_bg_page'))

      // 「发布版」面板：入口层自己渲染（详情页只把平台数据写进单例）。
      // 放在 HdsNavigation 之上，覆盖标题栏与内容区，点击遮罩或叉号关闭。
      if (this.publishPanelOn) {
        this.publishPanel()
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  tabArea() {
    HdsTabs({ controller: this.tabController }) {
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
    // 沉浸光感完整姿势（官方总览指南）：barOverlap 内容延伸至 bar 之下 + 悬浮态 barFloatingStyle
    .barOverlap(true)
    .barFloatingStyle({
      // 智感握姿（官方 SmartReach 示例）：页签栏自动跟随交互手切换左右位置，零代码无需权限
      adaptToHandedness: true,
      // 官方示例：bar 底边距 = 小白条避让高度（无小白条设备回落 padding_level8）
      barBottomMargin: this.windowAdapter.bottomAvoidVp > 0 ? this.windowAdapter.bottomAvoidVp :
        $r('sys.float.padding_level8'),
      // 沉浸光感：tab bar 用 IMMERSIVE 专用材质（官方 AdaptiveTab 示例），等级随算力自适应
      systemMaterialEffect: {
        materialType: hdsMaterial.MaterialType.IMMERSIVE,
        materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
      }
    })
  }
}
