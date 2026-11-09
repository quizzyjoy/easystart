import { BreakpointManager, CapabilityManager, RouterManager, WindowAdapter } from '@quizzyjoy/platform';
import { AppRoute } from '@easystart/app-routes';
import { isSettingsRoute, SettingsDestination } from '@easystart/app-settings';
import { ComponentGalleryView, DeviceCapabilityView } from '@easystart/demo-feature';
import { AppFontSize, AppFontWeight, AppSize, AppSpacing } from '@quizzyjoy/foundation';

/**
 * TV 独立入口首页。
 *
 * 【[kh] 开鸿线】原实现用 HDS（`@kit.UIDesignKit` 的 HdsNavigation）作导航宿主；
 * 该 kit 在 OpenHarmony 6.1.0(23) SDK 无 d.ts，属华为独有能力，已按 kh 剥离口径
 * 换成原生 `Navigation`（`.navDestination()` 桥接保持不变，路由与设置子页装配零改动）。
 *
 * Tab 区原本就用原生 Tabs（HDS 设备矩阵不含 tv），本线无需改动。
 *
 * v3.12 起：导航宿主承载设置独立子页；标题区仍用自绘 header（TV 10-foot UI 大字号范式），
 * 设置入口为 header 右侧齿轮（圆形按钮，遥控器方向键可自然聚焦）。画廊子页 hub 仍隐藏。
 *
 * TV 形态其余要点：
 * - 10-foot UI：大字号、大间距、宽焦点区；
 * - 遥控器交互：依赖系统焦点与方向键，不使用触摸手势。
 *
 * 注意：自定义组件带尾随构建闭包时（Comp() { ... }）不能再链式调属性，
 * 需要外层容器承载样式，这是 ArkTS 的语法约束。
 */
@Entry
@ComponentV2
struct TvIndex {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  @Local currentIndex: number = 0;
  @Local pathStack: NavPathStack = new NavPathStack();

  aboutToAppear(): void {
    RouterManager.getInstance().attach(this.pathStack);
  }

  aboutToDisappear(): void {
    RouterManager.getInstance().detach();
  }

  build() {
    Column() {
      Navigation(this.pathStack) {
        Column() {
          this.header()
          this.tabArea()
        }
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.app_bg_page'))
      }
      .navDestination(this.pageMap)
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .padding({
      top: this.windowAdapter.topAvoidVp,
      bottom: this.windowAdapter.bottomAvoidVp
    })
  }

  @Builder
  header() {
    Row({ space: AppSpacing.MD }) {
      Column({ space: AppSpacing.XS }) {
        Text($r('app.string.app_name'))
          .fontSize(AppFontSize.DISPLAY)
          .fontWeight(AppFontWeight.LIGHT)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')
        Text(`TV · device=${CapabilityManager.getDeviceType()} · bp=${this.breakpoint.breakpoint} · tabs=native(kh)`)
          .fontSize(AppFontSize.BODY)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.app_text_secondary'))
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      // 设置入口：圆形图标按钮（TV 焦点可自然到达），进 SETTINGS 独立子页
      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.gearshape_fill'))
          .fontSize(AppFontSize.TITLE_LG)
          .fontColor([$r('sys.color.icon_primary')])
      }
      .width(AppSize.TOUCH_COMFORT)
      .height(AppSize.TOUCH_COMFORT)
      .backgroundColor($r('app.color.app_bg_card'))
      .onClick((): void => {
        RouterManager.getInstance().push(AppRoute.SETTINGS);
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: AppSpacing.XXXL, right: AppSpacing.XXXL, top: AppSpacing.XL, bottom: AppSpacing.SM })
  }

  @Builder
  pageMap(name: string, param: Object) {
    // 设置域目的地统一装配（v3.28 收口，TODO-019）：视图 + titleBar + 沉浸避让
    // 全部域内自理（SettingsDestination）；TV 仅开放设置域路由
    if (isSettingsRoute(name)) {
      SettingsDestination({ routeName: name, routeParam: `${param}` })
    }
  }

  @Builder
  tabArea() {
    Tabs({ barPosition: BarPosition.Start, index: this.currentIndex }) {
      TabContent() {
        // TV 无 Navigation 宿主，直接把全部组件分组按序全渲染（groupId 省略 = 全量长页）；
        // 样例子页（场景范式 / 模板能力 / 令牌 / 关于）不向 TV 开放，入口事件已随 v3.38 移除。
        // v3.75：页签文案改用独立的 tab_demo（原先复用 tab_gallery，其值是「学习」，
        // 造成"写学习、内容是组件示例"的串台）。
        ComponentGalleryView()
      }
      .tabBar($r('app.string.tab_demo'))

      TabContent() {
        DeviceCapabilityView()
      }
      .tabBar($r('app.string.tab_device'))
    }
    .onChange((index: number) => {
      this.currentIndex = index;
    })
    .layoutWeight(1)
    .width('100%')
    .barMode(BarMode.Fixed)
  }
}
