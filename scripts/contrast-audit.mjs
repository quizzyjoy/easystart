/**
 * 色彩对比度审计（AGC「色彩对比度」检测口径对齐）。
 *
 * 口径：sRGB 相对亮度（WCAG 2.x / 鸿蒙 UX 规范），并按 8 位 alpha 把文字色合成到背景上
 * （`#AARRGGBB` 里的 AA 就是透明度，例如 app_text_quaternary = #33182431 是 20% 不透明）。
 *
 * 用法：node scripts/contrast-audit.mjs
 * 输出：每对「文字色 × 背景色」的对比度，低于阈值标 FAIL。
 */

import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(import.meta.dirname, '..', 'hm_easystart', 'AppScope', 'resources');

function loadColors(file) {
  const raw = JSON.parse(fs.readFileSync(file, 'utf8'));
  const map = new Map();
  for (const c of raw.color) {
    map.set(c.name, c.value);
  }
  return map;
}

/** '#AARRGGBB' | '#RRGGBB' → {r,g,b,a} 0..255 / a 0..1 */
function parse(hex) {
  let h = hex.trim().replace('#', '');
  let a = 255;
  if (h.length === 8) {
    a = parseInt(h.slice(0, 2), 16);
    h = h.slice(2);
  }
  return {
    r: parseInt(h.slice(0, 2), 16),
    g: parseInt(h.slice(2, 4), 16),
    b: parseInt(h.slice(4, 6), 16),
    a: a / 255,
  };
}

/** 文字色合成到不透明背景上（背景本身必须是不透明白/深色）。 */
function composite(fg, bg) {
  const a = fg.a;
  return {
    r: fg.r * a + bg.r * (1 - a),
    g: fg.g * a + bg.g * (1 - a),
    b: fg.b * a + bg.b * (1 - a),
  };
}

function relLum(c) {
  const f = (v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
  };
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

function ratio(fg, bg) {
  const f = composite(parse(fg), parse(bg));
  const l1 = relLum(f);
  const l2 = relLum(parse(bg));
  const hi = Math.max(l1, l2);
  const lo = Math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

/** 必须达标的「文字 × 背景」组合（本轮 AGC 举证页面 + 全局基础组合）。 */
const PAIRS = [
  // 学习 Tab
  ['app_text_primary', 'app_bg_card', '学习页 · 章节标题'],
  ['app_text_tertiary', 'app_bg_card', '学习页 · 章节摘要'],
  ['app_text_quaternary', 'app_bg_card', '学习页 · 约 N 分钟 · N 节'],
  ['qj_brand', 'app_bg_card', '学习页 · 章节序号 01/02/03'],
  ['app_text_tertiary', 'app_bg_page', '学习页 · 页头说明'],
  // 隐私政策页
  ['app_text_primary', 'app_bg_card', '政策页 · 状态值'],
  ['app_text_tertiary', 'app_bg_card', '政策页 · 状态标签'],
  ['qj_brand', 'app_bg_page', '政策页 · 描边按钮文字'],
  ['qj_on_brand', 'qj_brand', '政策页 · 主按钮文字'],
  // 通用容器
  ['app_text_secondary', 'app_bg_page', '页面级辅助文字'],
  ['app_text_secondary', 'app_bg_card', '卡片级辅助文字'],
];

const light = loadColors(path.join(ROOT, 'base', 'element', 'color.json'));
const dark = loadColors(path.join(ROOT, 'dark', 'element', 'color.json'));

function audit(label, palette, min) {
  console.log(`\n=== ${label}（普通文字门槛 ${min}:1）===`);
  let fails = 0;
  for (const [fgName, bgName, usage] of PAIRS) {
    const fg = palette.get(fgName);
    const bg = palette.get(bgName);
    if (!fg || !bg) {
      console.log(`  ?? ${fgName} / ${bgName}`);
      continue;
    }
    const r = ratio(fg, bg);
    const ok = r >= min;
    if (!ok) fails++;
    console.log(`  ${ok ? 'OK  ' : 'FAIL'} ${r.toFixed(2).padStart(6)}  ${usage.padEnd(28)} ${fgName} on ${bgName}`);
  }
  console.log(`  → ${fails} 处未达标`);
}

audit('浅色', light, 4.5);
audit('深色', dark, 4.5);
