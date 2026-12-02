#!/usr/bin/env node
/**
 * import-articles.mjs —— 把仓外技术博客（BrainStorage）导入本仓 `文章/`
 *
 * 用法（在仓根执行）：
 *   node scripts/import-articles.mjs                 # 增量导入（meta 里源 hash 未变则跳过）
 *   node scripts/import-articles.mjs --force         # 全量重导
 *   node scripts/import-articles.mjs --dry           # 只打印清单，不写盘
 *
 * 事实源（本仓 `文章/` 是应用唯一读取源，单机离线打包）：
 *   D:\Project\BrainStorage\BrainStorage\70-发布\10-技术类\
 *     ├─ 90-归档-(已发布）\<日期>-<标题>\*.md      → 22 篇（剔除 Claw-HyperV）
 *     ├─ 10-工作区\10-技术博客\2026-11-21-一多系列-*\*.md → 6 篇（series=一多系列）
 *     └─ 10-工作区\10-技术博客\2026-11-24-audio-dsp音频频谱\audio-dsp三方库鸿蒙化-v6.md → 1 篇
 *
 * 做四件事：
 *   1. 选主稿（排除 发布版、文字目录版、_迭代备份、_过程文件、.bak- 这些衍生版）；
 *   2. 清洗（剥离 YAML front-matter、删手写「## 目录」段、改写图片引用）；
 *   3. 压缩配图（限宽 1080 + WebP 72，每篇最多 8 张，超出在文末注明）—— 调用 scripts/compress-images.py；
 *   4. 按分类落盘 `文章/<分类>/<slug>/<slug>.md` + `图片/`，并写 `文章/.index.json`（供 sync-docs.mjs 用）。
 */
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import {
  existsSync, mkdirSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync,
} from 'node:fs';
import { basename, dirname, extname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = join(HERE, '..');
const OUT = join(REPO, '文章');
const BRAIN = process.env.BRAIN_PUBLISH_DIR
  || 'D:/Project/BrainStorage/BrainStorage/70-发布/10-技术类';
const ARCHIVE = join(BRAIN, '90-归档-(已发布）');
const WORKSPACE = join(BRAIN, '10-工作区', '10-技术博客');

const MAX_IMAGES = 8;
const MAX_WIDTH = 1080;
const QUALITY = 72;
const FORCE = process.argv.includes('--force');
const DRY = process.argv.includes('--dry');

/** 归档目录里不进的（与鸿蒙主题无关，用户 2026-11-26 裁定） */
const EXCLUDE_DIR = [/Claw-HyperV/i];
/** 同一文章目录里的衍生版：一律不进应用 */
const DERIVED = /发布版|_迭代备份|_过程文件|\.bak-|_已拆分-勿用/i;

/**
 * 分类覆盖表（按目录名去日期前缀后匹配，优先级最高）。
 * 为什么需要它：`categorize` 只能看目录名，而「HarmonyOS Dev Assistant 系列」的主题词在
 * 标题里、目录名是「着色器库鸿蒙化 / 随易工具箱穿戴适配」这类词，规则会被"鸿蒙化/穿戴适配"先命中。
 * 用户 2026-11-27 裁定：Dev Assistant 系列统一归「开发提效」。放在这里而不是手工挪目录，
 * 是为了让 `--force` 全量重导也不会把手工调整冲掉。
 */
const CATEGORY_OVERRIDE = {
  '着色器库鸿蒙化': '开发提效',
  'audio-dsp三方库鸿蒙化': '开发提效',
  '随易工具箱穿戴适配': '开发提效',
  // 这两篇标题同样是「用 HarmonyOS Dev Assistant 做…」，但目录名是主题词，规则会先命中一多适配
  '临境声场一多适配': '开发提效',
  '趣开发多端适配': '开发提效',
  // 闪控窗这篇的 H1 也是「HarmonyOS Dev Assistant 助力…」，目录名不含该词 → 显式归类
  '临境声场闪控窗接入': '开发提效',
  // 2026-12-02：HarmonyOS7 专题闪控窗（比 11-27 那篇更完整，v14）归「鸿蒙特性」
  '闪控窗HarmonyOS7': '鸿蒙特性',
  '鸿蒙AI工具链接入工作流': '开发提效',
};

/** 分类规则：自上而下第一条命中即止，兜底「基础与组件」 */
const CATEGORY_RULES = [
  [/Dev\s*Assistant|DevAssistant|开发助手/, '开发提效'],
  [/一多|多端适配|穿戴适配|手表端/, '一多适配'],
  [/鸿蒙化|接入小艺/, '鸿蒙特性'],
  [/插件|ohpm-lint|CLI Skill|上架/, '开发提效'],
];
const DEFAULT_CATEGORY = '基础与组件';

/**
 * 副标题硬编码表（slug → 一句话摘要）。
 *
 * 为什么需要：自动摘要取正文第一个像句子的行，但有些文章开头就是代码/路径/HTML，
 * 取出来是 Text().fontColor(' 666666')、product/wearable/src/main/ets/ 这种东西。
 * 这里按 slug 指定人工挑过的句子（都取自正文，不编造）。
 */
const SUMMARY_OVERRIDE = {
  '一多系列-总览': '一款产品要同时活在六种屏幕上，难的不是适配，是代码该以什么形状存在。',
  '一多系列-工程层': 'feature 互相 import、公共层被业务污染——分层怎么切、依赖怎么保持单向。',
  '一多系列-界面层': '断点不能硬编码：官方阈值按应用窗口宽判定，分屏、折叠、自由窗口都会落进不同档。',
  '一多系列-设计层': '颜色写死在组件里，切到深色就看不见——令牌体系要解决的就是这类只在某一种形态下暴露的问题。',
  '一多系列-构建层': '多端项目最常见的死法不是跑不起来，是跑起来了装不下、或者压根发不出去。',
  '一多系列-能力层': '能力差异有三个来源：系统能力、设备形态、系统版本，混在一起谈就会漏掉降级路径。',
  '鸿蒙实战-手表端万能基础框架': '手表只有 233vp 圆屏，布局、触摸目标、安全边距都要重新算——这套基础框架解决这些事。'
};

/** 一多系列：目录关键词 → 系列序号（1~6） */
const SERIES_ORDER = [
  [/总览|能力全景/, 1],
  [/界面层/, 2],
  [/设计层/, 3],
  [/工程层/, 4],
  [/构建层/, 5],
  [/能力层/, 6],
];

function sha1(text) {
  return createHash('sha1').update(text, 'utf8').digest('hex');
}

function stripDatePrefix(name) {
  return name.replace(/^\d{4}-\d{2}-\d{2}-/, '');
}

/**
 * 找官方 16:9 封面（技术博客的「封面三件套」：母版 2400×1350 / 封面 1200×675 / 缩略图 240×135）。
 * 应用内卡片用 1200×675 这份生成 320×180 缩略图，比正文首图（多为竖屏截图）更适合做封面。
 */
function findCover(dir) {
  const p = join(dir, '封面', '封面-1200x675.png');
  return existsSync(p) ? p : '';
}

function walkMd(dir, out = []) {
  if (!existsSync(dir)) return out;
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    const st = statSync(full);
    if (st.isDirectory()) {
      // `_迭代备份` / `_过程文件` / `_已拆分-勿用` 等中间产物目录整棵跳过（否则备份稿会被当成主稿）
      if (name.startsWith('_')) continue;
      walkMd(full, out);
    } else if (name.toLowerCase().endsWith('.md') && !DERIVED.test(name) && !name.startsWith('_')) {
      out.push(full);
    }
  }
  return out;
}

/** slug 只做文件名安全化，保留中文；空格、英文非法字符与中文标点统一处理 */
function toSlug(name) {
  return stripDatePrefix(name)
    .replace(/[\\/:*?"<>|]/g, '-')
    .replace(/[《》「」『』：，、！？（）()【】]/g, '')
    .replace(/\s+/g, '-')
    .replace(/&/g, '和')
    .replace(/-+/g, '-')
    .replace(/^-|-$/g, '');
}

function categorize(name) {
  const key = stripDatePrefix(name);
  if (CATEGORY_OVERRIDE[key]) return CATEGORY_OVERRIDE[key];
  for (const [re, cat] of CATEGORY_RULES) {
    if (re.test(name)) return cat;
  }
  return DEFAULT_CATEGORY;
}

/** 解析 YAML front-matter（只取需要的四五个字段，不引 yaml 依赖） */
function parseFrontMatter(raw) {
  const m = /^---\r?\n([\s\S]*?)\r?\n---\r?\n?/.exec(raw);
  if (!m) return { meta: {}, body: raw };
  const block = m[1];
  const meta = {};
  const created = /^created:\s*(\d{4}-\d{2}-\d{2})/m.exec(block);
  if (created) meta.created = created[1];
  const status = /^status:\s*(.+)$/m.exec(block);
  if (status) meta.status = status[1].trim();
  const tags = /^tags:\s*\[([^\]]*)\]/m.exec(block);
  if (tags) meta.tags = tags[1].split(',').map((t) => t.trim()).filter(Boolean);
  // 发布平台与链接：`platforms: [CSDN, 鸿蒙开发者社区]` +
  // `platform_urls:\n  CSDN: https://...\n  鸿蒙开发者社区: https://...`
  // App 内详情页右上角「发布版」面板要用（用户 2026-12-02 需求）。
  const platforms = [];
  const names = /^platforms:\s*\[([^\]]*)\]/m.exec(block);
  if (names) {
    const nameList = names[1].split(',').map((t) => t.trim()).filter(Boolean);
    const urlsBlock = /\nplatform_urls:\s*\r?\n((?:\s{2,}\S+:\s*\S+\r?\n?)+)/.exec(block);
    const urlMap = {};
    if (urlsBlock) {
      for (const line of urlsBlock[1].split(/\r?\n/)) {
        const kv = /^\s{2,}([^:]+):\s*(\S+)\s*$/.exec(line);
        if (kv) urlMap[kv[1].trim()] = kv[2].trim();
      }
    }
    for (const n of nameList) {
      if (urlMap[n]) platforms.push({ name: n, url: urlMap[n] });
    }
  }
  if (platforms.length > 0) meta.platforms = platforms;
  return { meta, body: raw.slice(m[0].length) };
}

/** 删掉手写的「## 目录」段（App 内由 sections 自动生成 TOC） */
function stripManualToc(body) {
  const lines = body.split(/\r?\n/);
  const out = [];
  let skipping = false;
  for (const line of lines) {
    if (/^\[\s*TOC\s*\]$/i.test(line.trim())) continue;
    if (/^##\s*目录\s*$/.test(line.trim())) {
      skipping = true;
      continue;
    }
    if (skipping) {
      // 目录结束标志：一到二级标题都算（手写目录后常直接接 # 文章大标题，只认 ## 会把 H1 一起吃掉）
      if (/^#{1,2}\s+/.test(line)) {
        skipping = false;
        out.push(line);
      }
      continue;
    }
    out.push(line);
  }
  return out.join('\n');
}

function firstTitle(body, fallback) {
  // 代码块里的 `# xxx` 是注释（如构建输出 `# BUILD SUCCESSFUL`），不是标题：
  // 先剥掉围栏代码块再找 H1，否则没有 H1 的文章会被注释行顶成标题（一多系列踩过这个坑）。
  const noCode = body.replace(/```[\s\S]*?```/g, '');
  const m = /^#\s+(.+)$/m.exec(noCode);
  return m ? m[1].trim() : fallback;
}

function plain(text) {
  return text
    .replace(/```[\s\S]*?```/g, ' ')
    .replace(/!\[[^\]]*\]\([^)]*\)/g, ' ')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&[a-z#0-9]+;/gi, ' ')
    .replace(/[*_`>#|-]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function makeSummary(body) {
  for (const line of body.split(/\r?\n/)) {
    const t = line.trim();
    if (t.length > 24 && !t.startsWith('#') && !t.startsWith('!') && !t.startsWith('|')
      && !t.startsWith('-') && !t.startsWith('>') && !t.startsWith('```') && !/^https?:/.test(t)) {
      return plain(t).slice(0, 60);
    }
  }
  return '技术实践记录';
}

/** 收集待导入条目 */
function collect() {
  const items = [];

  // 1) 归档
  if (existsSync(ARCHIVE)) {
    const dirs = readdirSync(ARCHIVE).filter((n) => statSync(join(ARCHIVE, n)).isDirectory());
    for (const dirName of dirs.sort()) {
      if (EXCLUDE_DIR.some((re) => re.test(dirName))) continue;
      const mdFiles = walkMd(join(ARCHIVE, dirName));
      if (mdFiles.length === 0) {
        console.warn(`[import] 跳过（无主稿）：${dirName}`);
        continue;
      }
      // 主稿规则（2026-12-02 调整）：优先「文字目录版」（纯文字目录、无锚点链接），
      // 其次文件名与目录名匹配的普通版，最后取最短名。文字目录版按版本号取最大。
      const stem = stripDatePrefix(dirName);
      const verOf2 = (f) => {
        const m = /-v(\d+)\.md$/.exec(basename(f));
        return m ? Number(m[1]) : 0;
      };
      const textTocArchive = mdFiles
        .filter((f) => basename(f).includes('文字目录版'))
        .sort((a, b) => verOf2(b) - verOf2(a));
      const exact = mdFiles.find((f) => basename(f, '.md').replace(/-v\d+$/, '') === stem
        || basename(f, '.md') === stem);
      const picked = textTocArchive[0] ?? exact ?? mdFiles.sort((a, b) => a.length - b.length)[0];
      items.push({
        src: picked,
        coverSrc: findCover(join(ARCHIVE, dirName)),
        dirName,
        slug: toSlug(dirName),
        category: categorize(dirName),
        series: null,
        seriesIndex: 0,
      });
    }
  }

  // 2) 一多系列（草稿）
  if (existsSync(WORKSPACE)) {
    const series = readdirSync(WORKSPACE).filter((n) => n.startsWith('2026-11-21-一多系列')).sort();
    for (const dirName of series) {
      const mdFiles = walkMd(join(WORKSPACE, dirName));
      if (mdFiles.length === 0) continue;
      // 先定系列序号（下面选主稿要用它匹配 `一多系列0N-` 前缀）
      let seriesIndex = 0;
      for (const [re, idx] of SERIES_ORDER) {
        if (re.test(dirName)) {
          seriesIndex = idx;
          break;
        }
      }
      // 主稿规则：**同序号里版本号最大的那篇**。
      // 原来用「文件名 === 目录名」匹配，但实际文件叫 `一多系列02-界面层-v24.md`（带序号与版本），
      // 匹配不上就退化成"路径最短"→ 取到 v10 旧版；「总览」甚至取到了 `00-系列规划.md`（写作规划文档）。
      const prefix = `一多系列${String(seriesIndex).padStart(2, '0')}-`;
      const verOf = (f) => {
        const m = /-v(\d+)\.md$/.exec(basename(f));
        return m ? Number(m[1]) : 0;
      };
      const sameSeries = mdFiles.filter((f) => basename(f).startsWith(prefix));
      // 用户 2026-12-02 裁定：优先取「文字目录版」（目录是纯文字、不带 [标题](#锚点) 链接，
      // 应用内不再需要锚点跳转）；没有文字目录版时才回退普通版。两者都按版本号取最大。
      const textToc = sameSeries.filter((f) => basename(f).includes('文字目录版'));
      const candidates = (textToc.length > 0 ? textToc : sameSeries).sort((a, b) => verOf(b) - verOf(a));
      const picked = candidates[0] ?? mdFiles[0];
      // 发布顺序取标题里的中文编号（一/二/三…）：文件序号 01-06 是写作顺序，
      // 与对外编号不一致（工程层是「二」但文件是 04），不按它排会变成 (一)(三)(四)(二)。
      let publishOrder = seriesIndex;
      try {
        const head0 = readFileSync(picked, 'utf8').slice(0, 4000);
        const h1 = /^#\s+(.+)$/m.exec(head0.replace(/```[\s\S]*?```/g, ''));
        const cn = h1 ? /（([一二三四五六七八九十])）/.exec(h1[1]) : null;
        const CN = { '一': 1, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9, '十': 10 };
        if (cn && CN[cn[1]] !== undefined) {
          publishOrder = CN[cn[1]];
        }
      } catch {
        // 读失败就用文件序号兜底
      }
      console.log(`[import] 系列 ${seriesIndex} 主稿：${basename(picked)}（发布序 ${publishOrder}，候选 ${candidates.length} 个）`);
      items.push({
        src: picked,
        coverSrc: findCover(join(WORKSPACE, dirName)),
        dirName,
        slug: toSlug(dirName),
        category: '一多适配',
        series: '一多系列',
        seriesIndex,
        publishOrder,
      });
    }
  }

  // 3) audio-dsp（已正式发布，只取 v6）
  const audio = join(WORKSPACE, '2026-11-24-audio-dsp音频频谱', 'audio-dsp三方库鸿蒙化-v6.md');
  if (existsSync(audio)) {
    items.push({
      src: audio,
      coverSrc: findCover(join(WORKSPACE, '2026-11-24-audio-dsp音频频谱')),
      dirName: '2026-11-24-audio-dsp三方库鸿蒙化',
      slug: toSlug('2026-11-24-audio-dsp三方库鸿蒙化'),
      category: categorize('audio-dsp三方库鸿蒙化'),
      series: null,
      seriesIndex: 0,
    });
  } else {
    console.warn(`[import] 未找到 audio-dsp v6：${audio}`);
  }

  // 4) 临境声场闪控窗（工作区，取 v9 主稿；`-文字目录版` 与 `_导入版` 都属衍生版，不取）
  const flash = join(WORKSPACE, '2026-11-27-临境声场闪控窗', '临境声场闪控窗接入-v9.md');
  if (existsSync(flash)) {
    items.push({
      src: flash,
      coverSrc: findCover(join(WORKSPACE, '2026-11-27-临境声场闪控窗')),
      dirName: '2026-11-27-临境声场闪控窗接入',
      slug: toSlug('2026-11-27-临境声场闪控窗接入'),
      category: categorize('临境声场闪控窗接入'),
      series: 'HarmonyOS Dev Assistant',
      seriesIndex: 0,
    });
  } else {
    console.warn(`[import] 未找到闪控窗 v9：${flash}`);
  }

  // 5) HarmonyOS7 专题 · 闪控窗（2026-12-01，比 11-27 那篇更完整的正式版 v14）
  //    主稿取「文字目录版 v14」，归「鸿蒙特性」分类
  const flash7 = join(WORKSPACE, '2026-12-01-HarmonyOS7闪控窗', '鸿蒙开发实战·HarmonyOS7专题-闪控窗-v14-文字目录版.md');
  if (existsSync(flash7)) {
    items.push({
      src: flash7,
      coverSrc: findCover(join(WORKSPACE, '2026-12-01-HarmonyOS7闪控窗')),
      dirName: '2026-12-01-闪控窗HarmonyOS7',
      slug: toSlug('2026-12-01-闪控窗HarmonyOS7'),
      category: categorize('闪控窗HarmonyOS7'),
      series: null,
      seriesIndex: 0,
    });
  } else {
    console.warn(`[import] 未找到 HarmonyOS7 闪控窗 v14：${flash7}`);
  }

  // 6) 鸿蒙 AI 工作流（2026-12-01，DeepSeek Harness 实战，v8 文字目录版）
  const aiFlow = join(WORKSPACE, '2026-12-01-鸿蒙AI工具链接入工作流', '正文-v8-文字目录版.md');
  if (existsSync(aiFlow)) {
    items.push({
      src: aiFlow,
      coverSrc: findCover(join(WORKSPACE, '2026-12-01-鸿蒙AI工具链接入工作流')),
      dirName: '2026-12-01-鸿蒙AI工具链接入工作流',
      slug: toSlug('2026-12-01-鸿蒙AI工具链接入工作流'),
      category: categorize('鸿蒙AI工具链接入工作流'),
      series: null,
      seriesIndex: 0,
    });
  } else {
    console.warn(`[import] 未找到 AI 工作流 v8：${aiFlow}`);
  }

  return items;
}

/** 读旧 meta（幂等判断用） */
function loadMeta() {
  const p = join(OUT, '.index.json');
  if (!existsSync(p)) return { generatedAt: '', articles: [] };
  try {
    return JSON.parse(readFileSync(p, 'utf8'));
  } catch {
    return { generatedAt: '', articles: [] };
  }
}

function main() {
  const items = collect();
  if (items.length === 0) {
    console.error('[import] 没有收集到任何文章，检查 BRAIN 路径：' + BRAIN);
    process.exit(1);
  }

  const prev = loadMeta();
  const prevBySlug = new Map(prev.articles.map((a) => [a.slug, a]));
  const plan = [];
  const jobs = [];
  let skipped = 0;

  for (const item of items) {
    const raw = readFileSync(item.src, 'utf8');
    const hash = sha1(raw);
    const before = prevBySlug.get(item.slug);
    const targetDir = join(OUT, item.category, item.slug);
    const targetMd = join(targetDir, `${item.slug}.md`);

    if (!FORCE && before && before.srcHash === hash && existsSync(targetMd)) {
      skipped += 1;
      plan.push({ ...item, skipped: true, ...before, srcHash: hash });
      continue;
    }

    const { meta, body } = parseFrontMatter(raw);
    const cleaned = stripManualToc(body).replace(/^\s*\n/, '');
    const title = firstTitle(cleaned, stripDatePrefix(item.dirName));
    const publishedAt = meta.created
      ?? (/^\d{4}-\d{2}-\d{2}/.exec(item.dirName) ?? [''])[0];

    // 图片：按出现顺序取前 MAX_IMAGES 张，其余降级为文字说明
    const imgDir = join(targetDir, '图片');
    const hits = [...cleaned.matchAll(/!\[([^\]]*)\]\(([^)\s]+)\)/g)];
    let kept = 0;
    let dropped = 0;
    const body2 = cleaned.replace(/!\[([^\]]*)\]\(([^)\s]+)\)/g, (full, alt, refRaw) => {
      if (/^https?:/i.test(refRaw)) return full; // 远程图原样保留（App 内不加载，保留信息）

      // 源仓库里存在 URL 编码（屏幕截图%20…）与子目录引用（_迭代备份/xx.png），统一解码后按相对路径解析
      let ref = refRaw.trim();
      try {
        ref = decodeURIComponent(ref);
      } catch {
        // 保留原样
      }
      ref = ref.split('?')[0];
      const mdDir = dirname(item.src);
      let srcImg = join(mdDir, ref.replace(/^\.\//, '').replace(/\//g, '\\'));
      // 容错：部分历史文章用了「从仓根起算」的长路径，实际文件就在 md 同目录 → 回落到 basename
      if (!existsSync(srcImg)) {
        const byBase = join(mdDir, basename(ref.replace(/\//g, '\\')));
        if (existsSync(byBase)) srcImg = byBase;
      }
      if (!existsSync(srcImg)) {
        console.warn(`[import] 图片缺失：${relative(REPO, srcImg)}（${basename(item.src)}）`);
        return `> 图：${alt || '配图'}（原图缺失）`;
      }
      if (kept >= MAX_IMAGES) {
        dropped += 1;
        return `> 图 ${hits.length - dropped + 1}：${alt || '配图'}（图略，见原仓库）`;
      }
      kept += 1;
      const outName = `${String(kept).padStart(2, '0')}-${basename(srcImg, extname(srcImg))
        .replace(/[\\/:*?"<>|]/g, '-').replace(/\s+/g, '-')}.webp`;
      if (!DRY) {
        jobs.push({
          src: srcImg,
          dst: join(imgDir, outName),
          maxWidth: MAX_WIDTH,
          quality: QUALITY,
        });
      }
      return `![${alt}](图片/${outName})`;
    });

    let finalBody = body2;
    if (dropped > 0) {
      finalBody += `\n\n---\n\n> 本文共 ${hits.length} 张配图，应用内展示前 ${MAX_IMAGES} 张，其余 ${dropped} 张见原仓库。\n`;
    }

    plan.push({
      ...item,
      skipped: false,
      title,
      publishedAt,
      status: meta.status ?? '',
      tags: meta.tags ?? [],
      // 发布平台与链接（详情页「发布版」面板）
      platforms: meta.platforms ?? [],
      summary: SUMMARY_OVERRIDE[item.slug] ?? makeSummary(finalBody),
      imageKept: kept,
      imageDropped: dropped,
      srcHash: hash,
      body: finalBody,
    });
  }

  // 写盘（md + 图片压缩任务）
  if (!DRY) {
    mkdirSync(OUT, { recursive: true });
    // 分类可能变过：先把「任何分类」下的同名旧目录删掉，避免同一篇在新旧分类各留一份
    for (const c of readdirSync(OUT).filter((n) => statSync(join(OUT, n)).isDirectory())) {
      for (const p of plan) {
        if (p.skipped) continue;
        rmSync(join(OUT, c, p.slug), { recursive: true, force: true });
      }
    }
    // 分类可能变过：先清掉旧分类下的同名目录，避免两处各一份
    for (const p of plan) {
      if (p.skipped) continue;
      const targetDir = join(OUT, p.category, p.slug);
      rmSync(targetDir, { recursive: true, force: true });
      mkdirSync(targetDir, { recursive: true });
      writeFileSync(join(targetDir, `${p.slug}.md`), p.body, 'utf8');
    }

    if (jobs.length > 0) {
      const tmp = join(REPO, 'scripts', '.compress-jobs.json');
      writeFileSync(tmp, JSON.stringify(jobs, null, 2), 'utf8');
      const py = process.env.PYTHON || 'python';
      let outJson = '';
      try {
        outJson = execFileSync(py, [join(HERE, 'compress-images.py'), tmp], { encoding: 'utf8' });
      } finally {
        rmSync(tmp, { force: true });
      }
      const res = JSON.parse(outJson.trim().split(/\r?\n/).pop());
      console.log(`[import] 图片压缩：${res.ok} 张成功，${res.failed.length} 张失败，`
        + `${(res.srcBytes / 1048576).toFixed(1)}MB → ${(res.dstBytes / 1048576).toFixed(2)}MB`);
      if (res.failed.length > 0) {
        for (const f of res.failed) console.error(`  ✗ ${f.src} — ${f.err}`);
        process.exitCode = 1;
      }
    }
  }

  // 写 meta
  const articles = plan
    .slice()
    .sort((a, b) => {
      if (a.series && b.series) {
        return (a.publishOrder ?? 99) - (b.publishOrder ?? 99);
      }
      return 0;
    })
    .map((p) => ({
    slug: p.slug,
    title: p.title,
    category: p.category,
    publishedAt: p.publishedAt ?? '',
    series: p.series ?? null,
    seriesIndex: p.seriesIndex ?? 0,
    summary: p.summary ?? '',
    tags: p.tags ?? [],
    srcHash: p.srcHash,
    src: relative(BRAIN, p.src).replace(/\\/g, '/'),
    // 发布平台与链接（详情页右上角「发布版」面板用）
    platforms: p.platforms ?? [],
    // 官方 16:9 封面源（BrainStorage 的 封面/封面-1200x675.png），给 gen-covers.mjs 用
    coverSrc: p.coverSrc && p.coverSrc.length > 0 ? relative(BRAIN, p.coverSrc).replace(/\\/g, '/') : '',
  }));

  if (!DRY) {
    writeFileSync(join(OUT, '.index.json'), JSON.stringify({
      generatedAt: new Date().toISOString(),
      sourceRoot: BRAIN,
      articles,
    }, null, 2), 'utf8');
  }

  // 清单
  const byCat = new Map();
  for (const p of plan) {
    byCat.set(p.category, (byCat.get(p.category) ?? 0) + 1);
  }
  console.log(`\n[import] ${DRY ? '（dry-run）' : ''}共 ${plan.length} 篇`
    + `（新导入 ${plan.filter((p) => !p.skipped).length}，跳过 ${skipped}）`);
  for (const [cat, n] of [...byCat.entries()].sort()) {
    console.log(`  ${cat}：${n} 篇`);
  }
  if (plan.some((p) => !p.skipped)) {
    console.log('  明细：');
    for (const p of plan.filter((x) => !x.skipped)) {
      console.log(`   - [${p.category}] ${p.slug}  图 ${p.imageKept}`
        + `${p.imageDropped > 0 ? `(+${p.imageDropped} 略)` : ''}  ${p.publishedAt}`);
    }
  }
}

main();
