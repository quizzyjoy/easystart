/**
 * 手表端骨架的常量与工具定义（v1.0.2 · 对齐 EasyTools WearableFeature）。
 *
 * 页序约定（与 EasyTools `WearableHomeSwiper` 同构）：
 *   - 第 0 页 = 设置页（首页右滑进入的"相对 -1 位"）
 *   - 中间页 = 开发者工具宫格（每页 4 格）
 *   - 末页   = 二维码页（手机端 / 官网 / 隐私）
 *
 * 之所以用"设置页排第 0 子页、初始 index=1"来表达 -1：
 * ArcSwiper 的 `index` 传负值会被当成 0（SDK 原文：小于 0 或超出子组件数时取默认值 0），
 * 因此"设置页在首页左边"只能靠页序实现。
 */

/** 尺寸令牌（对齐 EasyTools WearableMetrics 的取值区间）。 */
export class WearMetrics {
  /** 宫格块间距。 */
  static readonly TILE_GAP: number = 8;
  /** 宫格块圆角。 */
  static readonly TILE_RADIUS: number = 16;
  /** 宫格图标字号。 */
  static readonly ICON_SIZE: number = 22;
  /** 标签字号（官方穿戴推荐 ≥13vp）。 */
  static readonly LABEL_SIZE: number = 13;
  /** 弧钮标签字号。 */
  static readonly ARC_LABEL_SIZE: number = 13;
  /** 页面标题字号。 */
  static readonly TITLE_SIZE: number = 15;
  /** 脚注字号。 */
  static readonly FOOTNOTE_SIZE: number = 11;
  /** 工具页内容左右安全边距（对齐 EasyTools PAGE_PAD_H）。 */
  static readonly PAGE_PAD_H: number = 20;
  /** 工具页内容上下安全边距。 */
  static readonly PAGE_PAD_V: number = 16;
  /** 设置卡片高度 / 圆角。 */
  static readonly CARD_H: number = 44;
  static readonly CARD_RADIUS: number = 22;
  /** 圆屏内容向心系数：把宫格收进圆内接正方形（0.17 留约 20px 余量，EasyTools 实拍结论）。 */
  static readonly ROUND_INSET_RATIO: number = 0.17;
}

/** 右滑退出阈值（迁自 EasyRandom → EasyTools 的同一套数值）。 */
export class WearExitConfig {
  static readonly OFFSET_THRESHOLD: number = 45;
  static readonly VELOCITY_THRESHOLD: number = 800;
  /** 位移缩放除数：位移越大整页缩得越小，形成"往后推"的观感。 */
  static readonly SCALE_DIVISOR: number = 333;
  /** 未过阈值：橙；过阈值：红。 */
  static readonly BG_ARMED: string = '#55FF9450';
  static readonly BG_READY: string = '#55FF3B30';
}

/** 手表端工具入口定义。 */
export class WearToolDef {
  /** 路由键（页面壳 pageMap 的键）。 */
  route: string = '';
  label: ResourceStr = '';
  /** 宫格用短标签（可选）。 */
  gridLabel?: ResourceStr;
  icon: Resource = $r('sys.symbol.square_grid_2x2');

  constructor(route: string, label: ResourceStr, icon: Resource, gridLabel?: ResourceStr) {
    this.route = route;
    this.label = label;
    this.icon = icon;
    this.gridLabel = gridLabel;
  }
}

/** 手表端路由键（只注册手表真实提供的页面，不复用手机全量 AppRoute）。 */
export const WEAR_ROUTE_DEVICE: string = 'wear.device';
export const WEAR_ROUTE_HAPTIC: string = 'wear.haptic';
export const WEAR_ROUTE_SENSOR: string = 'wear.sensor';
export const WEAR_ROUTE_SYMBOL: string = 'wear.symbol';
export const WEAR_ROUTE_ADAPTIVE: string = 'wear.adaptive';
export const WEAR_ROUTE_PERF: string = 'wear.perf';
export const WEAR_ROUTE_ABOUT: string = 'wear.about';
export const WEAR_ROUTE_POLICY: string = 'wear.policy';

/** 页 1：环境与能力（手表上真能用的四项）。 */
export const WEAR_TOOLS_PAGE_ENV: WearToolDef[] = [
  new WearToolDef(WEAR_ROUTE_DEVICE, '设备信息', $r('sys.symbol.display'),
    '设备'),
  new WearToolDef(WEAR_ROUTE_HAPTIC, '触感测试', $r('sys.symbol.waveform'),
    '触感'),
  new WearToolDef(WEAR_ROUTE_SENSOR, '传感器', $r('sys.symbol.compass'),
    '传感器'),
  new WearToolDef(WEAR_ROUTE_SYMBOL, 'Symbol 图标', $r('sys.symbol.star'),
    'Symbol')
];

/** 页 2：一多与关于。 */
export const WEAR_TOOLS_PAGE_ADAPTIVE: WearToolDef[] = [
  new WearToolDef(WEAR_ROUTE_ADAPTIVE, '一多适配', $r('sys.symbol.rectangle_on_rectangle'),
    '一多'),
  new WearToolDef(WEAR_ROUTE_PERF, '性能快照', $r('sys.symbol.clock'),
    '性能'),
  new WearToolDef(WEAR_ROUTE_ABOUT, '关于应用', $r('sys.symbol.info_circle'),
    '关于'),
  new WearToolDef(WEAR_ROUTE_POLICY, '隐私政策', $r('sys.symbol.doc_text'),
    '隐私')
];

/** 全部路由（页壳 pageMap 用）。 */
export const WEAR_TOOL_PAGES: WearToolDef[] = WEAR_TOOLS_PAGE_ENV.concat(WEAR_TOOLS_PAGE_ADAPTIVE);

/** 二维码页三页地址：产品官网（GitHub 主页）/ 项目仓库（GitCode 镜像）/ 隐私政策（AGC 托管）。 */
export const WEAR_SITE_URL: string = 'https://quizzyjoy.com/';
export const WEAR_REPO_URL: string = 'https://gitcode.com/quizzyjoy/easystart';
export const WEAR_PRIVACY_URL: string =
  'https://agreement-drcn.hispace.dbankcloud.cn/index.html?lang=zh&agreementId=2065909374747958976';

/** 按路由取工具定义（页面标题用）。 */
export function wearToolOf(route: string): WearToolDef | undefined {
  return WEAR_TOOL_PAGES.find((tool: WearToolDef): boolean => tool.route === route);
}

/** 宫格圆屏内边距：把 2×2 收进圆内接正方形，避免四角被圆缘切掉。 */
export function wearRoundInset(screenWidthVp: number): number {
  const base: number = screenWidthVp > 0 ? screenWidthVp : 466;
  return Math.round(base * WearMetrics.ROUND_INSET_RATIO);
}
