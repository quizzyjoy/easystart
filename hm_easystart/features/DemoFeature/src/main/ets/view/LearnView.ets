import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppFontWeight, AppRadius, AppSize, AppSpacing, DesignToken, Logger } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { common } from '@kit.AbilityKit';
import { DocMeta } from '../doc/DocTypes';
import { DocRepository } from '../doc/DocRepository';
import { LearnSearchState } from '../doc/LearnSearchState';
import {
  CATEGORY_ALL, LearnItem, categoriesOf, docCountOf, groupDocs, itemsOf, shortDate, totalMinutes
} from '../doc/LearnGrouping';

/**
 * 学习 Tab · 文章导航（v1.0.2 · S5 重构）。
 *
 * 重构目标：**让用户更快找到那篇文章**。三处结构变化：
 * 1. **搜索**（标题 / 摘要 / 标签 / 分类名 模糊匹配）—— 32 篇逐段翻页太慢，搜索是第一入口；
 *    搜索态改为**扁平命中列表**（不再按分类分组），命中项标题高亮权重靠前；
 * 2. **卡片信息层级**：标题（2 行）→ 摘要（2 行）→ 元信息 + 标签（一行），去掉固定卡高，
 *    内容自适应，避免长标题被截断、短标题留大片空白；
 * 3. **两列网格**（容器宽 ≥ 680vp）：大屏/折叠展开时一屏能看到更多文章，手机仍单列。
 *
 * 数据仍然来自仓内 `文章/`（经 `sync-docs.mjs` 生成 index.json），
 * 分组逻辑在 `doc/LearnGrouping.ets`（系列折叠 + 分类排序），本页只负责呈现与筛选。
 */
@ComponentV2
export struct LearnView {
  @Local theme: UiThemeManager = UiThemeManager.getInstance();
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 列表滚动控制器：onScroll 的 yOffset 是比例值，必须用 currentOffset() 取真实偏移（vp）。 */
  private contentScroller: Scroller = new Scroller();
  /** 内容容器实际宽度（vp），驱动两列判定。 */
  @Local containerW: number = 0;
  @Local docs: DocMeta[] = [];
  @Local items: LearnItem[] = [];
  @Local categories: string[] = [];
  @Local activeCategory: string = CATEGORY_ALL;
  /** 已展开的系列 key。 */
  @Local expandedKeys: string[] = [];
  /** 搜索关键词（空 = 不搜索）。 */
  @Local keyword: string = '';
  /** 搜索栏跨组件状态：顶栏（Index）画搜索图标、本页画搜索条，两者靠它同步。 */
  @Local searchState: LearnSearchState = LearnSearchState.getInstance();
  /** 分栏左栏宽（vp）：>0 表示当前在 PC 分栏窄栏里，底部需额外让出页签栏高度。 */
  @Param paneWidthVp: number = 0;
  /** 打开章节（由宿主路由）。 */
  @Param onOpenChapter: (chapterId: string) => void = (_chapterId: string): void => {
  };

  private hostContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  aboutToAppear(): void {
    this.loadDocs();
  }

  private async loadDocs(): Promise<void> {
    const list: DocMeta[] = await DocRepository.loadIndex(this.hostContext());
    this.docs = list;
    this.items = groupDocs(list);
    this.categories = categoriesOf(this.items);
    Logger.error('0x1001', 'LearnView',
      'docs=' + list.length + ' items=' + this.items.length + ' categories=' + this.categories.length);
  }

  // —————————————— 筛选 ——————————————

  /** 搜索栏是否收拢成小按钮：滚过 120vp 且用户没有主动展开。 */
  private searchCollapsed(): boolean {
    return this.searchState.collapsed;
  }

  private isSearching(): boolean {
    return this.keyword.trim().length > 0;
  }

  /** 单篇文章是否命中关键词（标题 / 摘要 / 标签 / 分类 任一包含）。 */
  private docMatches(doc: DocMeta): boolean {
    const kw: string = this.keyword.trim().toLowerCase();
    if (kw.length === 0) {
      return true;
    }
    const title: string = doc.title.toLowerCase();
    const summary: string = doc.summary === undefined ? '' : doc.summary.toLowerCase();
    const category: string = doc.category === undefined ? '' : doc.category.toLowerCase();
    if (title.includes(kw) || summary.includes(kw) || category.includes(kw)) {
      return true;
    }
    let hit: boolean = false;
    doc.tags.forEach((tag: string): void => {
      if (tag.toLowerCase().includes(kw)) {
        hit = true;
      }
    });
    return hit;
  }

  /** 条目是否命中：单篇看自身，系列看任一子篇。 */
  private itemMatches(item: LearnItem): boolean {
    if (!this.isSearching()) {
      return true;
    }
    if (item.kind === 'series') {
      let hit: boolean = false;
      item.docs.forEach((doc: DocMeta): void => {
        if (this.docMatches(doc)) {
          hit = true;
        }
      });
      return hit;
    }
    return item.doc === undefined ? false : this.docMatches(item.doc);
  }

  /** 分类内命中条目（搜索态返回空数组 —— 搜索走扁平列表）。 */
  private visibleItems(category: string): LearnItem[] {
    const all: LearnItem[] = itemsOf(this.items, category);
    if (!this.isSearching()) {
      return all;
    }
    return all.filter((item: LearnItem): boolean => this.itemMatches(item));
  }

  /** 搜索态：所有命中条目拍平，标题命中优先。 */
  private searchHits(): LearnItem[] {
    const kw: string = this.keyword.trim().toLowerCase();
    const hits: LearnItem[] = this.items.filter((item: LearnItem): boolean => this.itemMatches(item));
    const titleHit: LearnItem[] = hits.filter((item: LearnItem): boolean => item.title.toLowerCase().includes(kw));
    const other: LearnItem[] = hits.filter((item: LearnItem): boolean => !item.title.toLowerCase().includes(kw));
    return titleHit.concat(other);
  }

  private chipList(): string[] {
    const list: string[] = [CATEGORY_ALL];
    this.categories.forEach((c: string): void => {
      list.push(c);
    });
    return list;
  }

  /** 非搜索态展示的分类：选了"全部"就全列，否则只列选中分类。 */
  private displayCategories(): string[] {
    if (this.isSearching()) {
      return [];
    }
    if (this.activeCategory === CATEGORY_ALL) {
      return this.categories;
    }
    return [this.activeCategory];
  }

  private countOf(category: string): number {
    if (category === CATEGORY_ALL) {
      return this.docs.length;
    }
    return docCountOf(this.items, category);
  }

  private switchCategory(category: string): void {
    this.activeCategory = category;
  }

  private clearKeyword(): void {
    this.keyword = '';
  }

  // —————————————— 系列折叠 ——————————————

  private isExpanded(key: string): boolean {
    return this.expandedKeys.some((k: string): boolean => k === key);
  }

  private toggleSeries(key: string): void {
    if (this.isExpanded(key)) {
      this.expandedKeys = this.expandedKeys.filter((k: string): boolean => k !== key);
    } else {
      const next: string[] = this.expandedKeys.slice();
      next.push(key);
      this.expandedKeys = next;
    }
  }

  // —————————————— 文案 ——————————————

  private indexLabel(index: number): string {
    const n: number = index + 1;
    return n < 10 ? ('0' + n.toString()) : n.toString();
  }

  private metaLabel(doc: DocMeta): string {
    const minutes: string = doc.minutes > 0 ? (doc.minutes.toString() + ' 分钟') : '';
    const date: string = shortDate(doc.publishedAt);
    if (minutes.length > 0 && date.length > 0) {
      return minutes + ' · ' + date;
    }
    return minutes.length > 0 ? minutes : date;
  }

  private seriesLabel(item: LearnItem): string {
    const count: number = item.docs.length;
    const minutes: number = totalMinutes(item);
    return count.toString() + ' 篇 · 共 ' + minutes.toString() + ' 分钟';
  }

  /** 两列判定：容器够宽就双列（手机单列）。 */
  private isTwoColumn(): boolean {
    return this.containerW >= 680;
  }

  /**
   * 卡片宽度按容器宽分档：
   * - ≥1024vp（2in1 全屏 / 平板横屏）：三列，避免两列时单卡过宽、摘要行被拉长；
   * - 680~1024vp：两列；
   * - 更窄：单列。
   * 卡高给固定值，保证 Flex wrap 下同一行的卡等高，不出现右列下方空一块。
   */
  private cardWidth(): string {
    if (this.containerW >= 1024) {
      return '31.8%';
    }
    return this.containerW >= 680 ? '48.5%' : '100%';
  }

  // —————————————— 视图 ——————————————

  /** 搜索框：清空按钮在右侧（有内容时出现）。 */
  @Builder
  searchBar() {
    Row({ space: AppSpacing.SM }) {
      SymbolGlyph($r('sys.symbol.magnifyingglass'))
        .fontSize(AppFontSize.BODY)
        .fontColor([$r('app.color.app_text_tertiary')])
        .width(AppSize.ICON_SM)
        .height(AppSize.ICON_SM)
      TextInput({ placeholder: '搜索标题 / 摘要 / 标签', text: this.keyword })
        .layoutWeight(1)
        .height(40)
        .fontSize(AppFontSize.BODY_SM)
        .backgroundColor(Color.Transparent)
        .padding(0)
        .onChange((value: string): void => {
          this.keyword = value;
        })
      if (this.isSearching()) {
        SymbolGlyph($r('sys.symbol.xmark_circle_fill'))
          .fontSize(AppFontSize.BODY_SM)
          .fontColor([$r('app.color.app_text_tertiary')])
          .width(AppSize.ICON_SM)
          .height(AppSize.ICON_SM)
          .onClick((): void => {
            this.clearKeyword();
          })
      }
    }
    .width('100%')
    .height(44)
    .padding({ left: AppSpacing.MD, right: AppSpacing.MD })
    .backgroundColor($r('app.color.app_fill_subtle'))
    .borderRadius(AppRadius.FULL)
    .alignItems(VerticalAlign.Center)
  }

  /** 分类 chips。 */
  @Builder
  categoryChips() {
    Scroll() {
      Row({ space: AppSpacing.SM }) {
        ForEach(this.chipList(), (chip: string) => {
          Text(chip === CATEGORY_ALL ? chip : (chip + ' ' + this.countOf(chip).toString()))
            .fontSize(AppFontSize.CAPTION)
            .fontWeight(this.activeCategory === chip ? AppFontWeight.MEDIUM : AppFontWeight.REGULAR)
            .fontColor(this.activeCategory === chip ? Color.White : $r('app.color.app_text_secondary'))
            .padding({
              left: AppSpacing.MD,
              right: AppSpacing.MD,
              top: AppSpacing.XS,
              bottom: AppSpacing.XS
            })
            .backgroundColor(this.activeCategory === chip ? this.theme.brandColor() :
              $r('app.color.app_fill_subtle'))
            .borderRadius(AppRadius.FULL)
            .onClick((): void => {
              this.switchCategory(chip);
            })
        }, (chip: string): string => chip)
      }
      .padding({ right: AppSpacing.XL })
    }
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .width('100%')
  }

  /** 单篇文章卡（自适应高度）。 */
  @Builder
  articleCard(item: LearnItem, index: number) {
    if (item.doc !== undefined) {
      Column({ space: AppSpacing.XS }) {
        Row({ space: AppSpacing.MD }) {
          // ── 左侧封面缩略图（96×72 / 4:3）：只有 coverImage 非空时才占位，
          //    没有封面的文章文字直接左对齐（用户 2026-12-01 裁定：无封面不显示占位图）。
          if (item.doc.coverImage.length > 0) {
            Image($rawfile(item.doc.coverImage))
              // 只给高度 + aspectRatio：宽度按 16:9 自动算（76 → ≈135），避免 width/height 互相打架
              .height(76)
              .aspectRatio(16 / 9)
              .objectFit(ImageFit.Cover)
              .borderRadius(AppRadius.MD)
              .backgroundColor($r('app.color.app_fill_subtle'))
              .flexShrink(0)
          }

          Column({ space: AppSpacing.XS }) {
            Row({ space: AppSpacing.SM }) {
              Text(this.indexLabel(index))
                .fontSize(AppFontSize.CAPTION)
                .fontWeight(AppFontWeight.MEDIUM)
                .fontColor(this.theme.brandColor())
                .width(24)
                .textAlign(TextAlign.Center)
              Text(item.title)
                .fontSize(AppFontSize.BODY)
                .fontWeight(AppFontWeight.MEDIUM)
                .fontColor($r('app.color.app_text_primary'))
                .layoutWeight(1)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)

        Text(item.doc.summary)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ left: 24 + AppSpacing.SM })

        Row({ space: AppSpacing.SM }) {
          Text(this.metaLabel(item.doc))
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_quaternary'))
          if (item.doc.tags.length > 0) {
            ForEach(item.doc.tags.slice(0, 2), (tag: string) => {
              Text('#' + tag)
                .fontSize(AppFontSize.CAPTION)
                .fontColor(this.theme.brandColor())
                .padding({ left: 6, right: 6, top: 1, bottom: 1 })
                .backgroundColor(this.theme.brandSoftColor())
                .borderRadius(AppRadius.SM)
            }, (tag: string): string => item.key + '-' + tag)
          }
          Blank()
        }
        .width('100%')
        .padding({ left: 24 + AppSpacing.SM })
        .alignItems(VerticalAlign.Center)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
      }
      .width(this.cardWidth())
      // 固定卡高：Flex wrap 下同一行的卡自动等高，不会出现右列下方空一块
      .height(140)
      .padding(AppSpacing.MD)
      .borderRadius(AppRadius.XL)
      .backgroundColor($r('app.color.app_bg_card'))
      .margin({ bottom: AppSpacing.SM })
      .alignItems(HorizontalAlign.Start)
      .onClick((): void => {
        this.onOpenChapter(item.key);
      })
    }
  }

  /** 系列折叠卡。 */
  @Builder
  seriesCard(item: LearnItem, index: number) {
    Column({ space: AppSpacing.SM }) {
      Row({ space: AppSpacing.MD }) {
        Text(this.indexLabel(index))
          .fontSize(AppFontSize.CAPTION)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor(this.theme.brandColor())
          .width(24)
          .textAlign(TextAlign.Center)
        Column({ space: AppSpacing.XXS }) {
          Row({ space: AppSpacing.XS }) {
            SymbolGlyph($r('sys.symbol.square_grid_2x2'))
              .fontSize(AppFontSize.CAPTION)
              .fontColor([this.theme.brandColor()])
              .width(AppSize.ICON_SM)
              .height(AppSize.ICON_SM)
            Text(item.title)
              .fontSize(AppFontSize.BODY)
              .fontWeight(AppFontWeight.MEDIUM)
              .fontColor($r('app.color.app_text_primary'))
          }
          .alignItems(VerticalAlign.Center)

          Text(this.seriesLabel(item))
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)

        SymbolGlyph(this.isExpanded(item.key) ? $r('sys.symbol.chevron_up') : $r('sys.symbol.chevron_down'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor([$r('app.color.app_text_secondary')])
          .width(AppSize.ICON_SM)
          .height(AppSize.ICON_SM)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .onClick((): void => {
        this.toggleSeries(item.key);
      })

      if (this.isExpanded(item.key)) {
        Column({ space: AppSpacing.XXS }) {
          ForEach(item.docs, (sub: DocMeta, subIndex: number) => {
            Row({ space: AppSpacing.SM }) {
              Text(this.indexLabel(subIndex))
                .fontSize(AppFontSize.CAPTION)
                .fontColor($r('app.color.app_text_tertiary'))
                .width(20)
              Text(sub.title)
                .fontSize(AppFontSize.CAPTION)
                .fontColor($r('app.color.app_text_primary'))
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Text(this.metaLabel(sub))
                .fontSize(AppFontSize.CAPTION)
                .fontColor($r('app.color.app_text_quaternary'))
              SymbolGlyph($r('sys.symbol.chevron_right'))
                .fontSize(AppFontSize.CAPTION)
                .fontColor([$r('app.color.app_text_tertiary')])
                .width(AppSize.ICON_SM)
                .height(AppSize.ICON_SM)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
            .padding({ top: AppSpacing.SM, bottom: AppSpacing.SM })
            .onClick((): void => {
              this.onOpenChapter(sub.id);
            })
          }, (sub: DocMeta): string => sub.id)
        }
        .width('100%')
        .padding({ left: AppSpacing.MD })
      }
    }
    .width(this.cardWidth())
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.XL)
    .backgroundColor($r('app.color.qj_brand_light'))
    .margin({ bottom: AppSpacing.SM })
    .alignItems(HorizontalAlign.Start)
  }

  /** 条目网格：两列时用 Flex wrap，单列时直接堆叠。 */
  @Builder
  itemsGrid(list: LearnItem[]) {
    Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.SpaceBetween }) {
      ForEach(list, (item: LearnItem, index: number) => {
        if (item.kind === 'series') {
          this.seriesCard(item, index)
        } else {
          this.articleCard(item, index)
        }
      }, (item: LearnItem): string => item.key)
    }
    .width('100%')
  }

  build() {
    Column() {
      // —— 搜索栏（固定在列表上方，等同页头的一部分）——
      // 展开态：整宽输入框；列表向下滚过 120vp 后收成一个小搜索按钮，点它再展开。
      // 收起时整条搜索栏隐藏（不占高度）—— 唤起方式在顶栏：Index 的 titleBar 菜单槽里
      // 画一个放大镜图标（与齿轮并排），点击 → LearnSearchState.requestExpand()，与 EasyMath 学习空间页一致。
      if (!this.searchCollapsed()) {
        Row() {
          this.searchBar()
        }
        .width('100%')
        .padding({
          left: DesignToken.pagePadding(this.bp()),
          right: DesignToken.pagePadding(this.bp()),
          top: AppSpacing.SM,
          bottom: AppSpacing.SM
        })
      }

      Scroll(this.contentScroller) {
      Column({ space: DesignToken.sectionSpacing() }) {
        // 页头（标题 / 篇数 / 副标题）已上移到 HdsNavigation.titleBar（按页签切换），这里不再重复画
        // 分类 chips 暂时注释（用户 2026-11-27：分类 UI 先注释掉，搜索已是主入口）；恢复时取消下面一行
        // this.categoryChips()

        // —— 搜索态：扁平命中列表 ——
        if (this.isSearching()) {
          Row({ space: AppSpacing.SM }) {
            Text('搜索结果')
              .fontSize(AppFontSize.BODY)
              .fontWeight(AppFontWeight.MEDIUM)
              .fontColor($r('app.color.app_text_primary'))
            Text(this.searchHits().length.toString() + ' 项')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
            Blank()
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)

          if (this.searchHits().length === 0) {
            Column({ space: AppSpacing.SM }) {
              Text('没有匹配的文章')
                .fontSize(AppFontSize.BODY_SM)
                .fontColor($r('app.color.app_text_secondary'))
              Text('试试更短的关键词，比如「一多」「ohpm」「Dev Assistant」。')
                .fontSize(AppFontSize.CAPTION)
                .fontColor($r('app.color.app_text_tertiary'))
            }
            .width('100%')
            .padding({ top: AppSpacing.XL, bottom: AppSpacing.XL })
            .alignItems(HorizontalAlign.Start)
          } else {
            this.itemsGrid(this.searchHits())
          }
        } else {
          // —— 浏览态：分类分组 ——
          ForEach(this.displayCategories(), (category: string) => {
            Column({ space: AppSpacing.SM }) {
              Row({ space: AppSpacing.SM }) {
                Text(category)
                  .fontSize(AppFontSize.BODY)
                  .fontWeight(AppFontWeight.MEDIUM)
                  .fontColor($r('app.color.app_text_primary'))
                Text(this.countOf(category).toString() + ' 篇')
                  .fontSize(AppFontSize.CAPTION)
                  .fontColor($r('app.color.app_text_tertiary'))
                Blank()
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)

              this.itemsGrid(this.visibleItems(category))
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
          }, (category: string): string => category)

          if (this.docs.length === 0) {
            Text('未找到文章：请先在仓根执行 node scripts/import-articles.mjs 与 node scripts/sync-docs.mjs。')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .width('100%')
          }
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.LG,
        // 分栏窄栏里页签栏占独立高度（实测含底部安全区约 96vp），整窗算的 tabPageBottomPadding 不含它 → 额外补 104vp
        bottom: DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp) +
          (this.paneWidthVp > 0 ? 104 : 0)
      })
      .onAreaChange((_old: Area, area: Area): void => {
        this.containerW = Number(area.width);
      })
    }
    .layoutWeight(1)
    .width('100%')
    .align(Alignment.Top)
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    // 滚动偏移决定搜索栏形态：>120vp 收成小按钮（点它再展开）
    .onScroll((): void => {
      const offset: number = this.contentScroller.currentOffset().yOffset;
      this.searchState.setCollapsed(offset > 120);
    })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
