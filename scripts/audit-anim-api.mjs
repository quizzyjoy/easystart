/**
 * 从本机 SDK d.ts 提取动画相关 API 的 @since 版本（判断 API 23 基线是否可用）。
 * 用法: node scripts/audit-anim-api.mjs
 */
import fs from 'node:fs';
import path from 'node:path';

const SDK = 'C:/Program Files/Huawei/DevEco Studio 26/DevEco Studio/sdk/default/openharmony/ets';
const FILES = [
  ...fs.readdirSync(path.join(SDK, 'component')).filter((f) => f.endsWith('.d.ts'))
    .map((f) => path.join(SDK, 'component', f)),
  ...fs.readdirSync(path.join(SDK, 'api')).filter((f) => f.endsWith('.d.ts'))
    .map((f) => path.join(SDK, 'api', f)),
];

const TARGETS = [
  'animateTo', 'keyframeAnimateTo', 'animateToImmediately', 'animation', 'transition',
  'sharedTransition', 'geometryTransition', 'symbolEffect', 'effectStrategy', 'motionPath',
  'springCurve', 'springMotion', 'responsiveSpringMotion', 'interpolatingSpring', 'cubicBezierCurve',
  'stepCurve', 'initCurve', 'Animator', 'createAnimator', 'customTransition', 'pageTransition',
  'AnimatableExtend', 'ExpectedFrameRateRange', 'onFrame', 'scrollSnap', 'playMode',
  'iterations', 'onFinish', 'NodeController', 'renderFit', 'displaySync', 'Trace',
];

const out = new Map();

for (const file of FILES) {
  let text;
  try {
    text = fs.readFileSync(file, 'utf8');
  } catch {
    continue;
  }
  if (!/animat|transition|curve|symbolEffect|displaySync/i.test(text)) continue;
  const lines = text.split(/\r?\n/);
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    for (const t of TARGETS) {
      // 只匹配声明行（含目标标识符且形如 function/属性/接口成员）
      if (!line.includes(t)) continue;
      if (!/(declare function|function |\breadonly |^\s*\w+\??:|interface |class |enum |type )/.test(line)) continue;
      // 向前回溯找最近的 @since
      let since = '';
      let deprecated = '';
      for (let j = i; j >= Math.max(0, i - 40); j--) {
        const m = lines[j].match(/@since\s+([\w.()]+)/);
        if (m && !since) since = m[1];
        if (/@deprecated/.test(lines[j]) && !deprecated) deprecated = lines[j].trim().slice(0, 60);
        if (/^\s*\/\*\*/.test(lines[j])) break;
      }
      const key = `${t}`;
      const prev = out.get(key) ?? [];
      prev.push({
        target: t,
        file: path.basename(file),
        line: i + 1,
        since,
        deprecated,
        decl: line.trim().slice(0, 110),
      });
      out.set(key, prev);
      break;
    }
  }
}

const rows = [];
for (const [, list] of out) {
  // 取每个目标的首次（最早）声明，以及全部 distinct since
  const sinces = Array.from(new Set(list.map((x) => x.since).filter(Boolean))).sort(
    (a, b) => Number(a.split('(')[0]) - Number(b.split('(')[0]));
  rows.push({ target: list[0].target, count: list.length, sinces: sinces.join(',') || '?', sample: list[0] });
}
rows.sort((a, b) => a.target.localeCompare(b.target));
for (const r of rows) {
  console.log(`${r.target.padEnd(26)} n=${String(r.count).padEnd(4)} since=[${r.sinces}]  ${r.sample.file}:${r.sample.line}\n    ${r.sample.decl}`);
}
