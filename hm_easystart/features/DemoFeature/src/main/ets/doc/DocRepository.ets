import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { Logger } from '@quizzyjoy/foundation';
import { DocIndex, DocMeta, DocPlatformLink } from './DocTypes';

const DOMAIN: string = '0x1001';
const TAG: string = 'DocRepository';
const ROOT: string = 'docs';

/**
 * 教程仓库（rawfile 读取 + 内存缓存）。
 *
 * 内容由 `scripts/sync-docs.mjs` 在构建前从仓根 `教程/` 同步进 `resources/rawfile/docs/`，
 * 应用侧只做两件事：读 `index.json` 作目录、把 `path` 交给 Markdown 组件按 rawfile 模式渲染。
 *
 * v3.50：不再 `JSON.parse(text) as DocIndex` 直接把普通对象当类实例用——真机实测这种读法下
 * `doc.minutes` 拿到 `undefined`（页面出现「约 undefined 分钟」）。改为按 `Record<string, Object>`
 * 逐字段显式构造 `DocMeta` 实例（与 SettingsContentModels 同一套口径），字段访问不再依赖
 * 未定义行为；单条字段缺失时给默认值，不把 undefined 渲染给用户。
 */
export class DocRepository {
  private static index: DocIndex | undefined = undefined;

  /** 读取目录（失败返回空数组，页面显示空态而不是白屏）。 */
  static async loadIndex(context: common.UIAbilityContext): Promise<DocMeta[]> {
    if (DocRepository.index !== undefined) {
      return DocRepository.index.docs;
    }
    try {
      const bytes: Uint8Array = await context.resourceManager.getRawFileContent(`${ROOT}/index.json`);
      const text: string = util.TextDecoder.create('utf-8').decodeToString(bytes);
      const docs: DocMeta[] = DocRepository.parse(text);
      DocRepository.index = new DocIndex(new Date().toISOString(), docs);
      return docs;
    } catch (err) {
      Logger.error(DOMAIN, TAG, `loadIndex failed: ${JSON.stringify(err)}`);
      return [];
    }
  }

  /** 解析 index.json：Record 逐字段读取 + 显式构造实例（缺字段给默认值）。 */
  private static parse(text: string): DocMeta[] {
    const root: Record<string, Object> = JSON.parse(text) as Record<string, Object>;
    const rawList: Object[] = root['docs'] as Object[];
    const docs: DocMeta[] = [];
    rawList.forEach((item: Object): void => {
      const r: Record<string, Object> = item as Record<string, Object>;
      const sections: Object[] = (r['sections'] as Object[]) ?? [];
      const sectionNames: string[] = [];
      sections.forEach((s: Object): void => {
        sectionNames.push(`${s}`);
      });
      docs.push(new DocMeta(
        DocRepository.str(r, 'id'),
        DocRepository.str(r, 'title'),
        DocRepository.str(r, 'summary'),
        DocRepository.num(r, 'minutes'),
        sectionNames,
        DocRepository.str(r, 'path'),
        DocRepository.str(r, 'category'),
        DocRepository.str(r, 'publishedAt'),
        DocRepository.str(r, 'series'),
        DocRepository.num(r, 'seriesIndex'),
        DocRepository.strArray(r, 'tags'),
        DocRepository.str(r, 'coverImage'),
        DocRepository.platformLinks(r)
      ));
    });
    return docs;
  }

  /**
   * 取发布平台链接数组（front-matter 的 platforms + platform_urls 已由导入脚本解析成
   * `[{name, url}]`）。弹层展示用，缺失回退空数组。
   */
  private static platformLinks(r: Record<string, Object>): DocPlatformLink[] {
    const out: DocPlatformLink[] = [];
    const raw: Object | undefined = r['platforms'];
    if (raw === undefined || !Array.isArray(raw)) {
      return out;
    }
    const arr: Object[] = raw as Object[];
    for (let i = 0; i < arr.length; i++) {
      const item: Record<string, Object> = arr[i] as Record<string, Object>;
      const name: string = DocRepository.str(item, 'name');
      const url: string = DocRepository.str(item, 'url');
      if (name.length > 0 && url.length > 0) {
        out.push(new DocPlatformLink(name, url));
      }
    }
    return out;
  }

  /** Record 取字符串数组字段（缺失回退空数组）。 */
  private static strArray(r: Record<string, Object>, key: string): string[] {
    const v: Object | undefined = r[key];
    const out: string[] = [];
    if (v === undefined || !Array.isArray(v)) {
      return out;
    }
    (v as Object[]).forEach((item: Object): void => {
      out.push(`${item}`);
    });
    return out;
  }

  /** Record 取字符串字段（缺失回退空串）。 */
  private static str(r: Record<string, Object>, key: string): string {
    const v: Object | undefined = r[key];
    return v === undefined ? '' : `${v}`;
  }

  /** Record 取数值字段（缺失 / 非法回退 0）。 */
  private static num(r: Record<string, Object>, key: string): number {
    const v: Object | undefined = r[key];
    if (v === undefined) {
      return 0;
    }
    const n: number = Number(v);
    return Number.isFinite(n) ? n : 0;
  }

  /** 按 id 取文档元数据（未知 id 返回 undefined）。 */
  static find(docs: DocMeta[], id: string): DocMeta | undefined {
    return docs.find((item: DocMeta): boolean => item.id === id);
  }
}
