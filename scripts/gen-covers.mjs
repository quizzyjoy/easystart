/**
 * 封面缩略图生成（v1.0.2 · 16:9）。
 *
 * 流程位置：`import-articles.mjs` → **本脚本** → `sync-docs.mjs`
 *
 * 职责：
 * 1. 读 `文章/.index.json`，取每篇的 `coverSrc`（BrainStorage 里的官方 16:9 封面
 *    `封面/封面-1200x675.png`）；
 * 2. 交给 `make-covers.py` 统一生成 **320×180 WebP**（卡片预览比例 16:9）；
 * 3. 回写 `coverImage` 指向 `docs/<分类>/<slug>/封面.webp`。
 *
 * 兜底：没有官方封面的文章（`coverSrc` 为空），沿用已有的 `封面.webp`（如果之前生成过），
 * 否则 `coverImage` 留空 —— 卡片走"无封面不显示"分支。
 */

import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const ROOT = dirname(HERE);
const INDEX = join(ROOT, '文章', '.index.json');
const PY = join(HERE, 'make-covers.py');
const BRAIN = 'D:/Project/BrainStorage/BrainStorage/70-发布/10-技术类';

if (!existsSync(INDEX)) {
  console.error(`[covers] 找不到 ${INDEX}，先跑 import-articles.mjs`);
  process.exit(1);
}

const data = JSON.parse(readFileSync(INDEX, 'utf8'));
const jobs = [];
let withOfficial = 0;
let reused = 0;
let none = 0;

for (const a of data.articles) {
  const thumb = join(ROOT, '文章', a.category, a.slug, '封面.webp');
  // index 里存的是相对 BrainStorage 的路径，这里还原成绝对路径
  const coverAbs = a.coverSrc && a.coverSrc.length > 0 ? join(BRAIN, a.coverSrc) : '';
  if (coverAbs && existsSync(coverAbs)) {
    jobs.push({ src: coverAbs, dst: thumb });
    withOfficial++;
  } else if (existsSync(thumb)) {
    reused++;
  } else {
    none++;
  }
}

if (jobs.length > 0) {
  const jobsFile = join(ROOT, '文章', '.cover-jobs.json');
  writeFileSync(jobsFile, JSON.stringify(jobs), 'utf8');
  const out = execFileSync('python', [PY, jobsFile], { encoding: 'utf8' });
  console.log(`[covers] python: ${out.trim()}`);
}

// 回写 coverImage（只对真的存在 封面.webp 的文章）
let pointed = 0;
for (const a of data.articles) {
  const thumb = join(ROOT, '文章', a.category, a.slug, '封面.webp');
  a.coverImage = existsSync(thumb) ? `docs/${a.category}/${a.slug}/封面.webp` : '';
  if (a.coverImage) {
    pointed++;
  }
}
writeFileSync(INDEX, JSON.stringify(data, null, 2) + '\n', 'utf8');

console.log(`[covers] 官方封面 ${withOfficial} 篇 / 复用旧缩略图 ${reused} 篇 / 无封面 ${none} 篇`);
console.log(`[covers] coverImage 指向 ${pointed}/${data.articles.length} 篇`);
