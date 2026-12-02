#!/usr/bin/env node
/**
 * sync-docs.mjs —— 把仓内 `文章/` 同步进各端 rawfile（1.0.2 文章区管线 v2）
 *
 * 用法（在仓根执行）：
 *   node scripts/sync-docs.mjs
 *
 * 做四件事：
 *   1. 读 `文章/<分类>/<标题>/<标题>.md` 与同目录 `图片/`，复制到 product/{entry,entry_pc,entry_tv} 的 rawfile/docs；
 *   2. 生成 `index.json`（六基础字段 + category / publishedAt / series / seriesIndex / coverImage / tags）；
 *   3. 校验 md 里引用的图片是否都存在 —— 缺一张就退出码 1，避免应用里裂图；
 *   4. 体积断言：rawfile/docs 超过 14MB 直接失败（1.0.2 图片预算硬门）。
 *
 * 为什么这样设计：`文章/` 是应用唯一事实源（人在仓内写/改 md），
 * 应用只消费副本；`文章/.index.json` 由 scripts/import-articles.mjs 生成（外部博客导入的元数据），
 * 手写文章没有 meta 时自动从 md 推导，两者共存不冲突。
 */
import {
  copyFileSync, existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync,
} from 'node:fs';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = join(HERE, '..');
const SRC = join(REPO, '文章');
const META_FILE = join(SRC, '.index.json');
const TARGETS = ['entry', 'entry_pc', 'entry_tv']
  .map((m) => join(REPO, 'hm_easystart', 'product', m, 'src', 'main', 'resources', 'rawfile', 'docs'));

const IMAGE_EXT = /\.(png|jpe?g|webp|gif|svg)$/i;
/** 新增资源体积上限（docs 目录合计） */
const MAX_BYTES = 14 * 1024 * 1024;

/** 递归收集 md（跳过 `.`/`_` 开头的目录与文件）。 */
function walk(dir, out = []) {
  for (const name of readdirSync(dir)) {
    if (name.startsWith('.') || name.startsWith('_')) continue;
    const full = join(dir, name);
    const st = statSync(full);
    if (st.isDirectory()) walk(full, out);
    else if (name.toLowerCase().endsWith('.md')) out.push(full);
  }
  return out;
}

/** 去掉行内标记，用于摘要。 */
function plain(text) {
  return text
    .replace(/```[\s\S]*?```/g, ' ')
    .replace(/!\[[^\]]*\]\([^)]*\)/g, ' ')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/<[^>]+>/g, ' ').replace(/&[a-z#0-9]+;/gi, ' ').replace(/[*_`>#|-]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

/** 导入侧元数据（import-articles.mjs 产出），key = `<分类>/<slug>` */
function loadMeta() {
  if (!existsSync(META_FILE)) return new Map();
  try {
    const raw = JSON.parse(readFileSync(META_FILE, 'utf8'));
    const map = new Map();
    for (const a of raw.articles ?? []) {
      map.set(`${a.category}/${a.slug}`, a);
    }
    return map;
  } catch {
    console.warn('[sync-docs] 文章/.index.json 解析失败，按无 meta 处理');
    return new Map();
  }
}

/**
 * 解析一篇 md。
 * 结构约定：`文章/<分类>/<slug>/<slug>.md`；meta 命中时补齐 category/publishedAt/series 等。
 */
function parseDoc(file, meta) {
  const raw = readFileSync(file, 'utf8');
  const lines = raw.split(/\r?\n/);
  const rel = relative(SRC, file).replace(/\\/g, '/');
  const parts = rel.split('/');
  const category = parts[0];
  const slug = parts[1];
  const id = `${category}/${slug}`;

  let title = slug;
  let titleFound = false;
  let summary = '';
  const sections = [];
  for (const line of lines) {
    const h1 = /^#\s+(.*)$/.exec(line);
    if (h1 && !titleFound) {
      title = h1[1].trim();
      titleFound = true;
      continue;
    }
    const h2 = /^##\s+(.*)$/.exec(line);
    if (h2) {
      sections.push(h2[1].trim());
      continue;
    }
    if (!summary && line.trim().length > 20 && !line.startsWith('!') && !line.startsWith('|')
      && !line.startsWith('-') && !line.startsWith('>')) {
      summary = plain(line).slice(0, 60);
    }
  }

  // 封面：正文第一张本地图
  const cover = /!\[[^\]]*\]\((?!https?:)([^)]+)\)/.exec(raw.replace(/```[\s\S]*?```/g, ''));

  const chars = plain(raw).length;
  const m = meta.get(id);
  // 注意：md 实际落在 `docs/<分类>/<slug>/<slug>.md`（三层），
  // path 必须沿用相对路径，不能写成 `docs/${id}.md`（那会少一层目录，详情页读不到文件→空白）
  return {
    id,
    title: m?.title || title,
    summary: m?.summary || summary || '本工程实践记录',
    minutes: Math.max(1, Math.ceil(chars / 300)),
    sections,
    path: `docs/${rel}`,
    category,
    // 手写文章（模板指南）没有导入 meta，publishedAt 为空 → 列表页排最后
    publishedAt: m?.publishedAt || '',
    series: m?.series || '',
    seriesIndex: m?.seriesIndex || 0,
    tags: m?.tags || [],
    // 发布平台与链接（详情页「发布版」面板）
    platforms: m?.platforms || [],
    // 封面优先级：①import 阶段生成的 320×240 缩略图（meta.coverImage）
    //              ②文章目录下的 封面.webp（手写文章如模板指南也走这条）
    //              ③正文首图；都没有则为空（卡片不显示封面区）
    coverImage: m?.coverImage || (existsSync(join(dirname(file), '封面.webp'))
      ? `docs/${parts[0]}/${parts[1]}/封面.webp`
      : (cover ? `docs/${parts[0]}/${parts[1]}/${cover[1]}` : '')),
  };
}

/** 校验 md 内图片引用是否指向真实文件。 */
function checkImages(file, raw) {
  const missing = [];
  const dir = dirname(file);
  const scannable = raw.replace(/```[\s\S]*?```/g, '');
  for (const m of scannable.matchAll(/!\[[^\]]*\]\(([^)]+)\)/g)) {
    const ref = m[1].trim();
    if (/^https?:/i.test(ref)) continue;
    const target = join(dir, ref.replace(/\//g, '\\'));
    if (!existsSync(target)) missing.push(ref);
  }
  return missing;
}

/**
 * 把 md 里的相对图片引用改写成库可识别的 `$rawfile("...")`。
 * 仓内 md 保持 `图片/x.webp`（GitHub 能直接显示），应用副本才转成 rawfile 形式。
 */
function rewriteImages(raw, relDir) {
  return raw.replace(/!\[([^\]]*)\]\((?!https?:)([^)]+)\)/g, (_m, alt, src) => {
    const clean = src.trim().replace(/^\.\//, '');
    return `![${alt}]($rawfile("docs/${relDir}/${clean}"))`;
  });
}

function copyDir(from, to) {
  mkdirSync(to, { recursive: true });
  for (const name of readdirSync(from)) {
    const src = join(from, name);
    const dst = join(to, name);
    if (statSync(src).isDirectory()) copyDir(src, dst);
    else if (IMAGE_EXT.test(name)) copyFileSync(src, dst);
  }
}

function dirBytes(dir) {
  let total = 0;
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    const st = statSync(full);
    total += st.isDirectory() ? dirBytes(full) : st.size;
  }
  return total;
}

// ---- 主流程 ----
if (!existsSync(SRC)) {
  console.error(`[sync-docs] 找不到文章目录：${SRC}`);
  process.exit(1);
}

/** 只收录 `<分类>/<slug>/<slug>.md` 三层结构。 */
function isArticleDoc(file) {
  const parts = relative(SRC, file).replace(/\\/g, '/').split('/');
  if (parts.length !== 3) return false;
  return parts[2].replace(/\.md$/i, '') === parts[1];
}

const meta = loadMeta();
const mdFiles = walk(SRC).filter(isArticleDoc).sort();
if (mdFiles.length === 0) {
  console.error('[sync-docs] 文章目录下没有符合 <分类>/<slug>/<slug>.md 的文档');
  process.exit(1);
}

const docs = [];
let broken = 0;
for (const file of mdFiles) {
  const raw = readFileSync(file, 'utf8');
  const missing = checkImages(file, raw);
  if (missing.length > 0) {
    broken += missing.length;
    console.error(`[sync-docs] 图片缺失：${relative(REPO, file)} -> ${missing.join(', ')}`);
  }
  docs.push(parseDoc(file, meta));
}

if (broken > 0) {
  console.error(`[sync-docs] 共 ${broken} 处图片引用失效，已中止（先补齐图片再同步）`);
  process.exit(1);
}

// 排序：先分类（固定顺序），分类内 publishedAt 倒序（无日期排最后），系列内按 seriesIndex
const CATEGORY_ORDER = ['模板指南', '一多适配', '鸿蒙特性', '开发提效', '基础与组件'];
function categoryRank(cat) {
  const i = CATEGORY_ORDER.indexOf(cat);
  return i < 0 ? CATEGORY_ORDER.length : i;
}
/** 标题里的中文序号（一/二/三…）→ 数字；取不到返回 99。 */
function titleOrder(title) {
  const m = /（([一二三四五六七八九十])）/.exec(title || '');
  const CN = { '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9, '十': 10 };
  return m && CN[m[1]] !== undefined ? CN[m[1]] : 99;
}

docs.sort((a, b) => {
  const byCat = categoryRank(a.category) - categoryRank(b.category);
  if (byCat !== 0) return byCat;
  // 同一系列内按**标题编号**排（文件序号 01-06 是写作顺序，与对外的「一/二/三…」不一致：
  // 工程层文件是 04 但对外是「二」，按 seriesIndex 排会变成 (一)(三)(四)(二)）。
  if (a.series && a.series === b.series) return titleOrder(a.title) - titleOrder(b.title);
  if (a.publishedAt !== b.publishedAt) return (b.publishedAt || '').localeCompare(a.publishedAt || '');
  return a.id.localeCompare(b.id);
});

const categories = CATEGORY_ORDER
  .map((name) => ({ name, count: docs.filter((d) => d.category === name).length }))
  .filter((c) => c.count > 0);

const index = { generatedAt: new Date().toISOString(), categories, docs };

for (const target of TARGETS) {
  rmSync(target, { recursive: true, force: true });
  mkdirSync(target, { recursive: true });
  for (const file of mdFiles) {
    const rel = relative(SRC, file);
    const relDir = dirname(rel).replace(/\\/g, '/');
    const dst = join(target, rel);
    mkdirSync(dirname(dst), { recursive: true });
    writeFileSync(dst, rewriteImages(readFileSync(file, 'utf8'), relDir), 'utf8');
    const imgDir = join(dirname(file), '图片');
    if (existsSync(imgDir)) copyDir(imgDir, join(dirname(dst), '图片'));
    // 封面缩略图（import 阶段生成）随文章一起同步
    const coverFile = join(dirname(file), '封面.webp');
    if (existsSync(coverFile)) copyFileSync(coverFile, join(dirname(dst), '封面.webp'));
  }
  writeFileSync(join(target, 'index.json'), JSON.stringify(index, null, 2), 'utf8');

  const bytes = dirBytes(target);
  const mb = bytes / 1048576;
  const flag = bytes > MAX_BYTES ? '❌ 超预算' : '✅';
  console.log(`[sync-docs] ${relative(REPO, target)}：${docs.length} 篇 / ${mb.toFixed(2)}MB ${flag}`);
  if (bytes > MAX_BYTES) {
    console.error(`[sync-docs] 体积断言失败：${mb.toFixed(2)}MB > 上限 14MB（先压缩图片再同步）`);
    process.exit(1);
  }
}

console.log(`[sync-docs] 完成：${docs.length} 篇，分类 `
  + categories.map((c) => `${c.name}=${c.count}`).join(' / '));
