import { ComponentContent } from '@kit.ArkUI';
import { AppEnvManager, AppEnvSnapshot, BreakpointManager, BreakpointType } from '@quizzyjoy/platform';
import { AppDialog, DialogSemantic } from '@easystart/app-component';
import { SettingsRoute } from '../model/SettingsRoute';
import { AppShare } from '../util/AppShare';
import { SettingsView } from './SettingsView';
import { AppearanceView } from './AppearanceView';
import { GeneralView } from './GeneralView';
import { AnnouncementView } from './AnnouncementView';
import { VersionLogView } from './VersionLogView';
import { HelpFeedbackView } from './HelpFeedbackView';
import { DeveloperView } from './DeveloperView';
import { AboutView } from './about/AboutView';
import { PolicyView } from './about/PolicyView';
import { LicenseView } from './about/LicenseView';
import { AppsView } from './about/AppsView';

/** 宽屏分栏右栏空态占位（未选中任何设置项时）。 */
@Builder
function settingsSplitPlaceholder() {
  Column() {
    SymbolGlyph($r('sys.symbol.gearshape'))
      .fontSize(48)
      .fontColor([$r('app.color.app_text_tertiary')])
    Text($r('app.string.settings_select_placeholder'))
      .fontSize(15)
      .fontColor($r('app.color.app_text_tertiary'))
      .margin({ top: 16 })
  }
  .width('100%')
  .height('100%')
  .justifyContent(FlexAlign.Center)
  .backgroundColor($r('app.color.app_bg_page'))
}

/**
 * 设置域目的地统一装配组件（v3.28 收口；v3.32 双层栈改造，TODO-023）。
 *
 * 【双层栈结构（外层应用 Stack + 设置域内层 Auto）】
 * - 外层：入口 `Navigation` 保持 `NavigationMode.Stack`，设置作为它的目的地之一；
 * - 内层：本组件内嵌 `Navigation(settingStack)`，`NavigationMode.Auto`——
 *   窄屏（≤600vp）Stack 单栏、宽屏 Split「左设置列表 + 右内容页」，按宽度自动切换；
 * - TV 例外：`deviceType === 'tv'` 时强制 `NavigationMode.Stack`（10-foot UI 不做左右分栏）。
 *
 * 【双层栈的三个关键接线（参考 EasyMath 实战解，2026-10-18 调研）】
 * 1. **返回归属**：`handleBack()` 先退内层、内层空才退外层；外层 `NavDestination`
 *    的 `onBackPressed` 拦截自行处理，避免系统默认行为与外层 Stack 抢事件；
 * 2. **外层栈获取**：`onReady(ctx)` 从 `NavDestinationContext.pathStack` 取外层栈；
 * 3. **内层栈下发**：以 `@Param settingsStack` 显式传给 SettingsView 及子组件
 *    （V2 不用 EasyMath 的 V1 `@Provide/@Consume`，保持单向显式依赖）。
 *
 * 【标题层级（kh 移植线）】外层 `hideTitleBar(true)`；内层 `Navigation` 用原生
 * 标题栏承载「设置」根页标题与返回键；每个内层目的地由 `NavDestination.title()`
 * 给标题（`titleOf(name)`），避免改造前「子页标题依赖外层标题栏」的耦合。
 * 原实现用的是华为独占的导航组件（UIDesign Kit），OpenHarmony SDK 无该 Kit，故改用原生
 * `Navigation` / `NavDestination`；其标题栏不支持自定义菜单项类型，分享入口改为
 * 自定义 Builder 挂 `menus()`，开发者页的 fork 说明入口改为页内浮层按钮。
 *
 * 【深链】进入设置时若携带子页目标（`AppStorage('settings_target')` 写入，或旧调用直接以
 * 外层子页路由进入），转为内层栈的初始 push。
 *
 * 【纪律】路由名/参数由入口经 isSettingsRoute 校验后传入；本组件不感知 AppRoutes（域包互禁）；
 * 标题走域 `$r`；未知路由渲染兜底空内容 + 默认标题。
 */
@ComponentV2
export struct SettingsDestination {
  /** 路由名（与 AppRoute.* 同值，经 isSettingsRoute 校验后进入）。 */
  @Param routeName: string = SettingsRoute.SETTINGS;
  /** 路由参数（POLICY 的 kind：'privacy' | 'terms' | 'sdk'）。 */
  @Param routeParam: string = '';
  /** 设置域内层导航栈（域内子页跳转一律走它，不再压外层栈）。 */
  @Local settingStack: NavPathStack = new NavPathStack();
  /** 断点（决定内层是否分栏与左栏宽度）。 */
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  /** 环境快照（TV 判断）。 */
  @Local env: AppEnvSnapshot = AppEnvManager.get();

  /** 外层应用栈（onReady 时从 NavDestinationContext 取得）。 */
  private outerStack: NavPathStack = new NavPathStack();
  private placeholder: ComponentContent<Object> | undefined = undefined;

  aboutToAppear(): void {
    this.placeholder = new ComponentContent<Object>(this.getUIContext(), wrapBuilder(settingsSplitPlaceholder));
    this.pushInitialTarget();
  }

  /** build 期取占位节点（aboutToAppear 必先于 build，兜底懒建消除非空断言）。 */
  private getSplitPlaceholder(): ComponentContent<Object> {
    if (this.placeholder === undefined) {
      this.placeholder = new ComponentContent<Object>(this.getUIContext(), wrapBuilder(settingsSplitPlaceholder));
    }
    return this.placeholder;
  }

  /** 深链 / 旧路由兼容：把目标子页压入内层栈。 */
  private pushInitialTarget(): void {
    let initial: string = '';
    let initialParam: string = this.routeParam;
    const stored: string | undefined = AppStorage.get<string>('settings_target');
    if (stored !== undefined && stored.length > 0) {
      initial = stored;
      AppStorage.setOrCreate('settings_target', '');
    } else if (this.routeName !== SettingsRoute.SETTINGS) {
      initial = this.routeName;
    }
    if (initial.length === 0) {
      return;
    }
    if (initialParam.length > 0) {
      this.settingStack.pushPath({ name: initial, param: initialParam });
    } else {
      this.settingStack.pushPath({ name: initial });
    }
  }

  /** 是否 TV（强制单栏）。 */
  private isTv(): boolean {
    return this.env.deviceType === 'tv';
  }

  /** 共享容器是否有足够宽度分栏：仅 lg/xl 分栏（md 及以下整页列表，B04-UI-001）。 */
  private isSplit(): boolean {
    return this.breakpoint.breakpoint === BreakpointType.XL || this.breakpoint.breakpoint === BreakpointType.LG;
  }

  /** 左栏宽度（vp）：按窗口宽 36% 并 clamp 到 300–420，与 navBarWidthRange 保持一致。 */
  private navBarWidthValue(): Length {
    if (!this.isSplit()) {
      return '100%';
    }
    const w: number = this.breakpoint.windowWidthVp;
    const pct: number = w > 0 ? Math.round(w * 0.36) : 340;
    return Math.min(420, Math.max(300, pct));
  }

  /**
   * 分栏左栏宽度上下限。
   * [kh] OpenHarmony 23 的 `Navigation.navBarWidthRange` 只接受元组 `[Dimension, Dimension]`，
   * 不接受主线那种 `{ minWidth, maxWidth }` 对象；用具名元组字段承载，避免字面量被推断成 number[]。
   */
  private navBarRange: [Dimension, Dimension] = [300, 420];

  /** 双层栈返回：先退内层，内层空才退外层。 */
  private handleBack(): void {
    if (this.settingStack.size() > 0) {
      this.settingStack.pop();
    } else if (this.outerStack.size() > 0) {
      this.outerStack.pop();
    }
  }

  /**
   * 开发者页 fork 说明浮层按钮：说明 fork 时替换真实开发者信息的位置。
   *
   * 原实现挂在导航标题栏的菜单项里，原生导航的标题栏不开放自定义菜单类型，
   * 故改为开发者页右上角浮层按钮（`forkTipButton`）。
   */
  private showForkTip(): void {
    const uiCtx: UIContext = this.getUIContext();
    const host = uiCtx.getHostContext();
    let title: string = '开发者信息说明';
    let body: string = '';
    if (host !== undefined) {
      try {
        title = host.resourceManager.getStringSync($r('app.string.settings_developer_fork_tip_title'));
        body = host.resourceManager.getStringSync($r('app.string.settings_developer_fork_tip_body'));
      } catch (err) {
        body = '';
      }
    }
    AppDialog.open(uiCtx, DialogSemantic.CONFIRM, title, body, (): void => {
    });
  }

  /**
   * 用户协议页「说明」按钮回调：小弹窗说明本页是离线副本、在线版本为准。
   * 与开发者页的 showForkTip 同构（[kh] 原为 HDS titleBar 的 menu 项，
   * 原生导航无自定义菜单槽，改由页内右上角浮层按钮承担）。
   */
  private showPolicyTip(): void {
    const uiCtx: UIContext = this.getUIContext();
    const host = uiCtx.getHostContext();
    let title: string = '用户协议说明';
    let body: string = '';
    if (host !== undefined) {
      try {
        title = host.resourceManager.getStringSync($r('app.string.settings_terms_tip_title'));
        body = host.resourceManager.getStringSync($r('app.string.settings_terms_tip_body'));
      } catch (err) {
        body = '';
      }
    }
    AppDialog.open(uiCtx, DialogSemantic.CONFIRM, title, body, (): void => {
    });
  }

  /** 按路由名给出子页标题（策略文本子页按 param 区分三态）。 */
  private titleOf(name: string, param: string): ResourceStr {
    if (name === SettingsRoute.APPEARANCE) {
      return $r('app.string.settings_appearance');
    }
    if (name === SettingsRoute.GENERAL) {
      return $r('app.string.settings_general_title');
    }
    if (name === SettingsRoute.ABOUT) {
      return $r('app.string.settings_about');
    }
    if (name === SettingsRoute.POLICY) {
      if (param === 'terms') {
        return $r('app.string.settings_terms');
      }
      if (param === 'sdk') {
        return $r('app.string.settings_sdk_list');
      }
      return $r('app.string.settings_privacy');
    }
    if (name === SettingsRoute.LICENSE) {
      return $r('app.string.settings_license');
    }
    if (name === SettingsRoute.ANNOUNCEMENT) {
      return $r('app.string.settings_announcement');
    }
    if (name === SettingsRoute.HELP_FEEDBACK) {
      return $r('app.string.settings_help_feedback');
    }
    if (name === SettingsRoute.VERSION_LOG) {
      return $r('app.string.settings_version_log');
    }
    if (name === SettingsRoute.DEVELOPER) {
      return $r('app.string.settings_developer');
    }
    if (name === SettingsRoute.SDK_LIST) {
      return $r('app.string.settings_sdk_list');
    }
    if (name === SettingsRoute.APPS) {
      return $r('app.string.settings_app_matrix');
    }
    return $r('app.string.settings_title');
  }

  /** 按路由名渲染设置视图（内层根内容与内层目的地共用）。 */
  @Builder
  renderSettingsPage(name: string, param: string) {
    if (name === SettingsRoute.SETTINGS) {
      SettingsView({ settingsStack: this.settingStack })
    } else if (name === SettingsRoute.APPEARANCE) {
      AppearanceView()
    } else if (name === SettingsRoute.GENERAL) {
      GeneralView()
    } else if (name === SettingsRoute.ABOUT) {
      AboutView()
    } else if (name === SettingsRoute.POLICY) {
      if (param === 'terms') {
        // [kh] 用户协议页需要右上角「说明」入口（主线挂在 HDS titleBar 菜单槽），
        // 原生导航无该能力，改为页内浮层按钮。
        Stack({ alignContent: Alignment.TopEnd }) {
          PolicyView({ kind: param })
          this.infoTipButton(false)
        }
        .width('100%')
        .height('100%')
      } else {
        PolicyView({ kind: param })
      }
    } else if (name === SettingsRoute.LICENSE) {
      LicenseView()
    } else if (name === SettingsRoute.ANNOUNCEMENT) {
      AnnouncementView()
    } else if (name === SettingsRoute.VERSION_LOG) {
      VersionLogView()
    } else if (name === SettingsRoute.HELP_FEEDBACK) {
      HelpFeedbackView()
    } else if (name === SettingsRoute.DEVELOPER) {
      // 开发者页叠加 fork 说明浮层按钮（[kh] 原入口在 HDS 导航标题栏菜单，原生导航无该能力）
      Stack({ alignContent: Alignment.TopEnd }) {
        DeveloperView()
        this.infoTipButton(true)
      }
      .width('100%')
      .height('100%')
    } else if (name === SettingsRoute.SDK_LIST) {
      // SDK 清单直达别名（深链用）：与关于组 SDK 行同落政策文本子页
      PolicyView({ kind: 'sdk' })
    } else if (name === SettingsRoute.APPS) {
      AppsView({
        onOpenSelf: (): void => {
          this.settingStack.pushPath({ name: SettingsRoute.ABOUT });
        }
      })
    }
  }

  /**
   * 页面右上角「说明」入口（小号信息按钮浮层）。
   * [kh] 主线由 HDS titleBar 菜单槽承载，原生导航无自定义菜单 → 页内浮层；
   * 开发者页（forDeveloper=true）弹 fork 替换说明，用户协议页弹离线副本说明。
   */
  @Builder
  infoTipButton(forDeveloper: boolean) {
    Column() {
      SymbolGlyph($r('sys.symbol.info_circle'))
        .fontSize(20)
        .fontColor([$r('app.color.app_text_secondary')])
    }
    .width(36)
    .height(36)
    .borderRadius(18)
    .backgroundColor($r('app.color.app_bg_card'))
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .margin({ top: 8, right: 12 })
    .onClick((): void => {
      if (forDeveloper) {
        this.showForkTip();
      } else {
        this.showPolicyTip();
      }
    })
  }

  /** 设置根页标题栏：返回 + 标题（原生标题栏无自定义返回图标位，故用自定义 title）。 */
  @Builder
  settingsTitleBar() {
    Row({ space: 8 }) {
      Row() {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontColor([$r('app.color.app_text_primary')])
      }
      .padding({ right: 4 })
      .onClick((): void => {
        this.handleBack();
      })
      Text($r('app.string.settings_title'))
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.app_text_primary'))
    }
    .alignItems(VerticalAlign.Center)
  }

  /** 设置根页标题栏右侧分享入口（原生标题栏无菜单项类型，改用自定义 Builder）。 */
  @Builder
  shareMenu() {
    Row() {
      SymbolGlyph($r('sys.symbol.share'))
        .fontSize(20)
        .fontColor([$r('app.color.app_text_primary')])
    }
    .height('100%')
    .padding({ left: 12, right: 12 })
    .alignItems(VerticalAlign.Center)
    .onClick((): void => {
      AppShare.share(this.getUIContext());
    })
  }

  /** 内层导航的目的地映射（设置域 12 子页；每个目的地自带标题与返回）。 */
  @Builder
  innerPageMap(name: string, param: Object) {
    NavDestination() {
      this.renderSettingsPage(name, `${param}`)
    }
    .title(this.titleOf(name, `${param}`))
    .backgroundColor($r('app.color.app_bg_page'))
  }

  build() {
    NavDestination() {
      Navigation(this.settingStack) {
        // 根内容 = 设置主页：Split 时即左栏，Stack 时即整页
        SettingsView({ settingsStack: this.settingStack })
      }
      // TV 强制单栏；md 及以下也单栏，仅 lg/xl 显式分栏（B04-UI-001）
      .mode(this.isTv() || !this.isSplit() ? NavigationMode.Stack : NavigationMode.Split)
      .hideToolBar(true)
      .hideBackButton(false)
      .navDestination(this.innerPageMap)
      .splitPlaceholder(this.getSplitPlaceholder())
      .navBarWidth(this.navBarWidthValue())
      // 分栏宽度上下限与内容最小宽，避免窄右栏把设置行挤断（B04-UI-001）
      .navBarWidthRange(this.navBarRange)
      .minContentWidth(320)
      .backgroundColor($r('app.color.app_bg_page'))
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
      .title(this.settingsTitleBar)
      .titleMode(NavigationTitleMode.Mini)
      .menus(this.shareMenu)
    }
    // 外层不显示标题栏（标题由内层 Navigation 承载，避免双层标题）
    .hideTitleBar(true)
    .onBackPressed(() => {
      this.handleBack();
      return true;
    })
    .onReady((context: NavDestinationContext) => {
      // 从上下文取外层应用栈（双层栈返回时使用）
      this.outerStack = context.pathStack;
    })
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
