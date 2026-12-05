/**
 * 文档条目（学习/文章 Tab 目录的数据模型）。
 *
 * 数据来源：构建期由 `scripts/sync-docs.mjs` 从仓内 `文章/<分类>/<标题>/<标题>.md` 生成，
 * 落在各端 `resources/rawfile/docs/index.json`。应用侧只读，不写。
 *
 * v1.0.2：新增分类与系列字段（category / publishedAt / series / seriesIndex / tags / coverImage），
 * 供列表页做「五分类 chips + 一多系列聚合 + 日期倒序」。派生自导入脚本产出的 `文章/.index.json`。
 */
/// 发布平台链接（来自博客 front-matter 的 platforms + platform_urls）。
export class DocPlatformLink {
  readonly name: string;
  readonly url: string;

  constructor(name: string, url: string) {
    this.name = name;
    this.url = url;
  }
}

export class DocMeta {
  /** 稳定 id，形如 `一多适配/一多系列-总览`（= 分类/slug）。 */
  readonly id: string;
  /** 首个 H1。 */
  readonly title: string;
  /** 首段摘要（≤60 字）。 */
  readonly summary: string;
  /** 预计阅读时长（分钟），按正文字数估算。 */
  readonly minutes: number;
  /** 文中所有 H2 标题，用于大纲与检索。 */
  readonly sections: string[];
  /** rawfile 内的 md 路径，如 `docs/一多适配/一多系列-总览/一多系列-总览.md`。 */
  readonly path: string;
  /** 分类：模板指南 / 一多适配 / 三方库与Kit / 开发提效 / 基础与组件。 */
  readonly category: string;
  /** 发布日期 `YYYY-MM-DD`；手写文章为空串（列表排最后）。 */
  readonly publishedAt: string;
  /** 系列名（目前只有「一多系列」），非系列文章为空串。 */
  readonly series: string;
  /** 系列内序号（1 基），非系列为 0。 */
  readonly seriesIndex: number;
  /** 原文标签（来自博客 front-matter）。 */
  readonly tags: string[];
  /** 封面图相对 rawfile 路径（如 `docs/.../图片/01-x.webp`），无封面为空串。 */
  readonly coverImage: string;
  /** 发布过的平台与原文链接（详情页右上角「发布版」面板），无则空数组。 */
  readonly platforms: DocPlatformLink[];

  constructor(id: string, title: string, summary: string, minutes: number, sections: string[],
    path: string, category: string, publishedAt: string, series: string, seriesIndex: number,
    tags: string[], coverImage: string, platforms: DocPlatformLink[] = []) {
    this.id = id;
    this.title = title;
    this.summary = summary;
    this.minutes = minutes;
    this.sections = sections;
    this.path = path;
    this.category = category;
    this.publishedAt = publishedAt;
    this.series = series;
    this.seriesIndex = seriesIndex;
    this.tags = tags;
    this.coverImage = coverImage;
    this.platforms = platforms;
  }
}

/** index.json 的顶层结构。 */
export class DocIndex {
  readonly generatedAt: string;
  readonly docs: DocMeta[];

  constructor(generatedAt: string, docs: DocMeta[]) {
    this.generatedAt = generatedAt;
    this.docs = docs;
  }
}

/**
 * 图片预览路由参数（入口层 pageMap 的 docImage destination 用）。
 * 图片预览已从 bindSheet 改为独立 HdsNavDestination 页，参数需要能跨路由传递。
 */
export class DocImageParam {
  uri: string = '';
  caption: string = '';

  constructor(uri: string, caption: string) {
    this.uri = uri;
    this.caption = caption;
  }
}
