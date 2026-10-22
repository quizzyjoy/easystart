import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, MarketHelper } from '@quizzyjoy/platform';

/** 关于模板的一节（标题 + 说明 + 要点）。 */
class TemplateAboutSection {
  readonly title: string;
  readonly desc: string;
  readonly bullets: string[];

  constructor(title: string, desc: string, bullets: string[]) {
    this.title = title;
    this.desc = desc;
    this.bullets = bullets;
  }
}

/** 开源仓库（三个镜像，同一份代码）。 */
class RepoLink {
  readonly name: string;
  readonly url: string;

  constructor(name: string, url: string) {
    this.name = name;
    this.url = url;
  }
}

const REPO_LINKS: RepoLink[] = [
  new RepoLink('GitHub', 'https://github.com/quizzyjoy/easystart'),
  new RepoLink('Gitee', 'https://gitee.com/quizzyjoy/easystart'),
  new RepoLink('GitCode', 'https://gitcode.com/quizzyjoy/easystart')
];

/**
 * 关于模板（L3，v3.93 刷新）。
 *
 * 顶部是**声明块**（一句话说清是什么、开不开源、去哪儿拿），下面三节回答
 * 「这是什么 / 怎么用 / 如何 fork」。
 *
 * v3.93 同步的状态：TV 端本版本暂缓（代码保留、不参与构建）→ 端数从「四端」改为「三端」；
 * 组件示例分组按当前实际结构刷新；补上「开发工具」Tab 的九项能力。
 */
const ABOUT_SECTIONS: TemplateAboutSection[] = [
  new TemplateAboutSection('这是什么', '「一次开发、多端部署」的鸿蒙应用模板：手机/折叠屏、2in1、手表三个入口共用同一套基础库与业务特性（TV 端代码保留、本版本暂缓构建）。',
    [
      '技术基线：API 23（HarmonyOS 6.1.0）· 状态管理 V2 全量（@ComponentV2 / @Local / @Param）· ArkTS 严格模式',
      '三库分层：Foundation（令牌与响应式）· Platform（脆弱系统能力收口）· VitalUI（通用视图组件）',
      '四层目录：quizzyjoy 三库 → commons 应用级域 → features 业务特性 → product 三端入口装配',
      'HDS 原生感：HdsNavigation / HdsTabs / HdsListItemCard 官方组件 + 官方沉浸光感与安全区姿势',
      '设计令牌单一来源：颜色、字阶、圆角、间距、动效一律走令牌与资源，禁止就地写字面量'
    ]),
  new TemplateAboutSection('怎么用', '示例 Tab 按「能力域 → 分组 → 单页」三级组织，学习 Tab 是配套教程——每章都对应仓库里真实存在的代码，开发工具 Tab 是九项可直接上手的实用工具。',
    [
      '组件示例：按内容分七组——操作与状态 / 输入与检索 / 容器 / 弹层与选择器 / 响应式与令牌 / 平台能力 / 应用组件与动效',
      'VitalUI 组件：库内组件独立专区（数据图表 / 加载与骨架 / 颜色选择器 / 状态与列表）',
      '场景示例：可整页复制的页面范式（反馈流 / 数据看板 / 表单 / 列表四态 / 搜索 / 折叠屏分屏）',
      '布局示例：瀑布流 / 列表多列 / 网格多列 / 自适应七能力 / RTL 与双向文本——都是「顶部切参数 + 下方一片数据」的可调演示',
      '工程能力：手势与拖拽 / 关系型数据库 / 运行时权限 / 网络请求 / 长列表性能 / 无障碍',
      '开发工具：设备能力检测 / 图标处理 / 转场动效 / Symbol 速查 / 编解码与哈希 / JSON 与正则 / ID 生成',
      '模板能力与令牌：设置中心、详情页范式、账号登录页范式 + 全量设计令牌对照页（换肤只改 AppScope 的 qj_ 品牌色）'
    ]),
  new TemplateAboutSection('如何 fork', '复制本仓后按顺序改这几处，其余结构照用；改动越少，后续跟模板升级越省力。',
    [
      'AppScope/app.json5 改 bundleName 与版本号；AppScope/resources 换 app_name 与品牌色',
      '删除 @easystart/demo-feature（本演示包）与示例 / 学习 / 开发工具三个 Tab，替换成自己的 feature',
      '新业务照 features/HomeFeature 的 MVVM 结构新建：data（Repository）→ viewmodel → view',
      '签名配置不入库（本仓 build-profile.json5 走 skip-worktree），fork 后用 DevEco 自动签名',
      '不需要的端直接把 build-profile.json5 里对应 module 注释掉（TV 端现在就是这么处理的）',
      '提交格式与版本号纪律见仓库 plan/git_constraints.md'
    ])
];

@ComponentV2
export struct TemplateAboutView {
  @Local theme: UiThemeManager = UiThemeManager.getInstance();

  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  /** 打开仓库（显式走浏览器组件，失败静默——本页不打断阅读）。 */
  private openRepo(url: string): void {
    MarketHelper.getInstance().openInBrowser(url);
  }

  /** 顶部声明块：一眼看到「是什么 / 开不开源 / 去哪拿」。 */
  @Builder
  declareCard() {
    Column({ space: AppSpacing.SM }) {
      Row({ space: AppSpacing.XS }) {
        SymbolGlyph($r('sys.symbol.checkmark_circle'))
          .fontSize(18)
          .fontColor([this.theme.brandColor()])
        Text('声明')
          .fontSize(AppFontSize.TITLE_SM)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor($r('app.color.app_text_primary'))
      }

      Text('趣开发：基于 API 23 与状态管理 V2 打造的鸿蒙应用模板，已全面开源。')
        .fontSize(AppFontSize.BODY)
        .fontWeight(AppFontWeight.MEDIUM)
        .fontColor($r('app.color.app_text_primary'))
        .lineHeight(24)
        .width('100%')

      Text('附带完整教程与开发者工具：学习 Tab 是逐章教程（每章对应仓库真实源码），开发工具 Tab 是九项本地实用工具，全部可离线运行。')
        .fontSize(AppFontSize.BODY_SM)
        .fontColor($r('app.color.app_text_secondary'))
        .lineHeight(22)
        .width('100%')

      Text('开源地址（三处镜像，代码同一份）')
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_tertiary'))
        .width('100%')
        .margin({ top: AppSpacing.XS })

      ForEach(REPO_LINKS, (link: RepoLink) => {
        Row({ space: AppSpacing.XS }) {
          SymbolGlyph($r('sys.symbol.link'))
            .fontSize(14)
            .fontColor([this.theme.brandColor()])
          Text(link.url)
            .fontSize(AppFontSize.CAPTION)
            .fontColor(this.theme.brandColor())
            .decoration({ type: TextDecorationType.Underline })
            .layoutWeight(1)
        }
        .width('100%')
        .onClick((): void => {
          this.openRepo(link.url);
        })
      }, (link: RepoLink): string => link.name)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.XL)
    .backgroundColor($r('app.color.app_bg_card'))
    .border({ width: 1, color: $r('app.color.app_bg_page_deep') })
  }

  @Builder
  sectionBody(section: TemplateAboutSection) {
    Column({ space: AppSpacing.SM }) {
      Text(section.title)
        .fontSize(AppFontSize.TITLE_SM)
        .fontWeight(AppFontWeight.MEDIUM)
        .fontColor($r('app.color.app_text_primary'))
        .width('100%')
      Text(section.desc)
        .fontSize(AppFontSize.BODY_SM)
        .fontColor($r('app.color.app_text_secondary'))
        .lineHeight(22)
        .width('100%')
      Column({ space: AppSpacing.SM }) {
        ForEach(section.bullets, (item: string, index: number) => {
          Row({ space: AppSpacing.SM }) {
            Text('·')
              .fontSize(AppFontSize.BODY)
              .fontColor(this.theme.brandColor())
            Text(item)
              .fontSize(AppFontSize.BODY_SM)
              .fontColor($r('app.color.app_text_primary'))
              .lineHeight(22)
              .layoutWeight(1)
          }
          .width('100%')
          .alignItems(VerticalAlign.Top)
        }, (item: string, index: number): string => `${index}_${item}`)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.XL)
    .backgroundColor($r('app.color.app_bg_card'))
  }

  build() {
    Scroll() {
      Column({ space: DesignToken.sectionSpacing() }) {
        this.declareCard()

        ForEach(ABOUT_SECTIONS, (section: TemplateAboutSection) => {
          this.sectionBody(section)
        }, (section: TemplateAboutSection): string => section.title)

        Text('本页只给上手路径；上面每条结论都能在仓库里找到对应源码。')
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.LG,
        bottom: AppSpacing.XXXL
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
