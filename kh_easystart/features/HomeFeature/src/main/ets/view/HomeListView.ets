import { ActionCard } from '@easystart/app-component';
import { ListStatus, RefreshList, ViewState } from '@quizzyjoy/vitalui';
import { AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { HomeItem } from '../data/HomeRepository';
import { HomeViewModel } from '../viewmodel/HomeViewModel';

/**
 * 栅格行模型：把 columns(breakpoint) 列卡片打包成一个 RefreshList 行。
 * RefreshList 不支持泛型（items 为 Object[]），行内 instanceof 收窄。
 */
class HomeCardRow {
  cards: HomeItem[] = [];

  constructor(cards: HomeItem[]) {
    this.cards = cards;
  }
}

/**
 * 首页视图：响应式卡片栅格 + 下拉刷新 + 四态。
 *
 * 由入口装配（TabContent / 分栏均可），本组件不感知导航——
 * 打开详情经 @Event onOpenDetail 上抛，由入口注入 RouterManager 跳转。
 * RefreshList 的 items 为 Object[]，行内用 instanceof 收窄取字段。
 * 带参数的 @BuilderParam 不能用尾随闭包初始化（ArkTS 限制），
 * 必须以参数形式传入，并用箭头包裹保持 this 指向本组件。
 * 布局走 DesignToken 响应式令牌：pagePadding/contentMaxWidth 随断点伸缩，
 * 宽屏内容限宽居中（ListStateView 同范式）；列数走 HomeViewModel.columns
 * （xs/sm 单列、md 两列、lg/xl 三列），行内卡片 cardGap、行间 listItemSpacing。
 */
@ComponentV2
export struct HomeListView {
  @Local viewModel: HomeViewModel = new HomeViewModel();
  /** 断点注册表（pagePadding/contentMaxWidth/columns 令牌入参）。 */
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  /** 窗口适配器（tabPageBottomPadding 的底部避让高度入参）。 */
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 列表容器实际宽度（vp）：由 onAreaChange 回填，驱动列数（v3.71）。 */
  @Local containerW: number = 0;
  /** 点击卡片打开详情（入口注入跳转实现；feature 不感知导航）。 */
  @Event onOpenDetail: (item: HomeItem) => void = () => {
  };
  /**
   * 是否作为「底部页签 Tab 子页」使用（默认 true）。
   * false 用于 HdsNavDestination 压栈的普通页（如模板能力目录）：那里没有悬浮页签栏，
   * 再套 tabPageBottomPadding 会多留一个页签高度（B01-UI-003）。
   */
  @Param insideTabPage: boolean = true;

  aboutToAppear(): void {
    this.viewModel.load();
  }

  private listStatus(): ListStatus {
    if (this.viewModel.viewState === ViewState.LOADING) {
      return ListStatus.LOADING;
    }
    if (this.viewModel.viewState === ViewState.EMPTY) {
      return ListStatus.EMPTY;
    }
    if (this.viewModel.viewState === ViewState.ERROR) {
      return ListStatus.ERROR;
    }
    return ListStatus.SUCCESS;
  }

  private openDetail(card: HomeItem): void {
    this.viewModel.select(card.id);
    this.onOpenDetail(card);
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  /** 按断点列数把 items 打包成栅格行（build 期求值，items/断点变化即重算）。 */
  /**
   * 列数：按**容器实际宽度**算（v3.71）。
   * 原先用断点（md→2 / lg→3），分栏左栏 340–420vp 时目录被 push 进右栏仍取 3 列 → 卡片被压窄。
   * 单卡最小可读宽 280vp。
   */
  private gridColumns(): number {
    const widthVp: number = this.containerW > 0 ? this.containerW : this.breakpoint.windowWidthVp;
    return DesignToken.gridColumns(widthVp, 280);
  }

  private gridRows(): Object[] {
    const columns: number = this.gridColumns();
    const source: HomeItem[] = this.viewModel.items;
    const rows: Object[] = [];
    for (let i = 0; i < source.length; i += columns) {
      const chunk: HomeItem[] = [];
      const end: number = Math.min(i + columns, source.length);
      for (let j = i; j < end; j++) {
        chunk.push(source[j]);
      }
      rows.push(new HomeCardRow(chunk));
    }
    return rows;
  }

  /** 栅格行内容键：行内卡片 id 组合（断点重分块后键必变，强制 ForEach 重建行节点）。 */
  private rowKey(item: Object, index: number): string {
    if (item instanceof HomeCardRow) {
      return item.cards.map((card: HomeItem) => card.id).join('+');
    }
    return `${index}`;
  }

  /** 列表底部内边距：Tab 子页要给悬浮页签留位；普通页只避手势条 + 呼吸间距（B01-UI-003）。 */
  private bottomPadding(): number {
    if (this.insideTabPage) {
      return DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp);
    }
    return Math.max(this.windowAdapter.bottomAvoidVp, 0) + AppSpacing.LG;
  }

  /** 栅格行内补齐占位：末行不足列数时保持单卡宽度，避免被拉伸成整行（B01-UI-004）。 */
  private spacerKeys(cardCount: number): string[] {
    const gap: number = this.gridColumns() - cardCount;
    const keys: string[] = [];
    for (let i = 0; i < gap; i++) {
      keys.push(`spacer-${i}`);
    }
    return keys;
  }

  build() {
    Column() {
      Column() {
        RefreshList({
          items: this.gridRows(),
          keyOf: (item: Object, index: number): string => {
            return this.rowKey(item, index);
          },
          status: this.listStatus(),
          hasMore: false,
          onRefresh: () => {
            this.viewModel.load();
          },
          onRetry: () => {
            this.viewModel.load();
          },
          itemBuilder: (item: Object, index: number) => {
            this.itemRow(item, index)
          }
        })
      }
      .width('100%')
      .layoutWeight(1)
      .onAreaChange((_old: Area, area: Area): void => {
        this.containerW = Number(area.width);
      })
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.LG,
        bottom: this.bottomPadding()
      })
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.app_bg_page'))
  }

  @Builder
  itemRow(item: Object, index: number) {
    if (item instanceof HomeCardRow) {
      Row({ space: DesignToken.cardGap() }) {
        ForEach(item.cards, (card: HomeItem) => {
          ActionCard({
            title: card.title,
            subtitle: card.description,
            onAction: () => {
              this.openDetail(card);
            }
          })
          .layoutWeight(1)
          // 鼠标 / 触控板悬浮高亮（v3.31）：系统 Highlight 属渲染层效果，不侵入
          // ActionCard 内部令牌；触屏设备无 hover 事件，零副作用。
          .hoverEffect(HoverEffect.Highlight)
        }, (card: HomeItem) => card.id)
        // 末行不足列数时补等宽占位，保证单卡宽度恒为 1/columns（B01-UI-004）
        ForEach(this.spacerKeys(item.cards.length), (key: string) => {
          Row()
            .layoutWeight(1)
            .height(1)
        }, (key: string) => key)
      }
      .width('100%')
      .margin({ bottom: DesignToken.listItemSpacing() })
    }
  }
}
