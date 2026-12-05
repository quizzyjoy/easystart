import { DocMeta } from './DocTypes';

/**
 * 文章列表的分组模型（1.0.2 · 任务一 S2）。
 *
 * 为什么单独一层：`index.json` 里是「一篇一行」的扁平数组，而列表页要的是
 * 「分类分段 + 系列折叠」。把聚合逻辑放在这里（纯函数、无 UI），
 * View 只负责渲染，后续加「按标签筛」等也在这里扩展。
 */
export class LearnItem {
  /** 'doc' = 单篇文章；'series' = 系列折叠卡。 */
  readonly kind: string;
  /** 当前项的稳定 key（ForEach 用；系列为 `series:<系列名>`）。 */
  readonly key: string;
  /** 展示标题（系列为系列名）。 */
  readonly title: string;
  readonly category: string;
  /** 系列名（单篇为空串）。 */
  readonly series: string;
  /** 单篇文章（系列项为 undefined）。 */
  readonly doc: DocMeta | undefined;
  /** 系列内文章（单篇时只有它自己）。 */
  readonly docs: DocMeta[];

  constructor(kind: string, key: string, title: string, category: string, series: string,
    doc: DocMeta | undefined, docs: DocMeta[]) {
    this.kind = kind;
    this.key = key;
    this.title = title;
    this.category = category;
    this.series = series;
    this.doc = doc;
    this.docs = docs;
  }
}

/** 分类固定顺序（与 `scripts/sync-docs.mjs` 的 CATEGORY_ORDER 一致）。 */
export const LEARN_CATEGORIES: string[] = ['模板指南', '一多适配', '三方库与Kit', '开发提效', '基础与组件'];

/** 「全部」筛选项文案。 */
export const CATEGORY_ALL: string = '全部';

/** 把已排好序的 docs 按 series 聚合（同系列折叠成一项，位置取首次出现处）。 */
export function groupDocs(docs: DocMeta[]): LearnItem[] {
  // 用户 2026-11-27：一多系列六篇不再折叠成一张聚合卡，按普通文章逐篇平铺
  // （系列信息仍保留在 series 字段里，供排序与后续「相关文章」使用）。
  return docs.map((d: DocMeta): LearnItem =>
    new LearnItem('doc', d.id, d.title, d.category, d.series, d, [d]));
}

/** 实际出现的分类（按 LEARN_CATEGORIES 顺序，未收录的分类排在最后）。 */
export function categoriesOf(items: LearnItem[]): string[] {
  const present: string[] = [];
  items.forEach((it: LearnItem): void => {
    if (present.indexOf(it.category) < 0) {
      present.push(it.category);
    }
  });
  present.sort((a: string, b: string): number => {
    const ia: number = LEARN_CATEGORIES.indexOf(a);
    const ib: number = LEARN_CATEGORIES.indexOf(b);
    return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib);
  });
  return present;
}

/** 取某分类的条目；`category` 为「全部」时原样返回。 */
export function itemsOf(items: LearnItem[], category: string): LearnItem[] {
  if (category === CATEGORY_ALL) {
    return items;
  }
  return items.filter((it: LearnItem): boolean => it.category === category);
}

/**
 * 某分类的**文章篇数**（系列卡按它折叠的篇数累加）。
 *
 * 列表左侧展示的是条目数（一多适配 = 4 单篇 + 1 系列卡 = 5 项），
 * 而 chips / 分组标题应给用户看「多少篇」——否则 32 篇的总数会对不上（一多适配会显示 5 篇）。
 */
export function docCountOf(items: LearnItem[], category: string): number {
  let sum: number = 0;
  itemsOf(items, category).forEach((it: LearnItem): void => {
    sum += it.kind === 'series' ? it.docs.length : 1;
  });
  return sum;
}

/** 系列项的总阅读时长（分钟）。 */
export function totalMinutes(item: LearnItem): number {
  let sum: number = 0;
  item.docs.forEach((d: DocMeta): void => {
    sum += d.minutes;
  });
  return sum;
}

/** 发布日期显示成 `MM-DD`；无日期返回空串（界面据此隐藏该段）。 */
export function shortDate(publishedAt: string): string {
  return publishedAt.length >= 10 ? publishedAt.slice(5) : '';
}
