/**
 * 全工程动效令牌（v2，2026-11-04 选型定稿）。
 *
 * 唯一出处：页面与组件**不得自造时长 / 位移 / 缩放值**，一律引用本类。
 * 见 `plan/动效体系-技术选型-2026-11-04.md` §3（D3 令牌集）。
 *
 * 分层：本类只存**纯数值与布尔**（零依赖、零 @kit）；曲线对象由 `MotionCurves` 提供
 *（该类 import `@kit.ArkUI` 的 curves；2026-11-04 用户裁定后允许全包引入 kit）。
 *
 * 减少动效（D4）：`setReduceMotion` 由入口 Ability 在启动时注入系统态
 *（`MotionReduceWatcher`），开启后 `duration()` 返回 0，`MotionEffects` 全部退化为瞬时切换。
 */
export class MotionSpec {
  // —— 时长（ms） ——
  /** 即时反馈：按钮按下、勾选 */
  static readonly DURATION_FAST: number = 150;
  /** 常规动画：卡片展开、列表增删 */
  static readonly DURATION_NORMAL: number = 250;
  /** 转场动画：页面切换、大范围布局变化 */
  static readonly DURATION_SLOW: number = 350;
  /** 强调转场：一镜到底、整页重排 */
  static readonly DURATION_EMPHASIS: number = 450;
  /** 循环动画：Loading 旋转 / 呼吸 / 扫掠（iterations: -1 专用） */
  static readonly DURATION_LOOP: number = 800;

  // —— 位移（vp） ——
  /** 微位移：图标抖动、状态点跳动 */
  static readonly SHIFT_XS: number = 4;
  /** 小位移：列表项入场 */
  static readonly SHIFT_SM: number = 8;
  /** 常规位移：卡片/面板入场 */
  static readonly SHIFT_MD: number = 16;

  // —— 编排（ms） ——
  /** 列表逐项入场的错峰步长 */
  static readonly STAGGER_STEP: number = 40;
  /** 同帧多元素的层级延迟（前景晚于背景） */
  static readonly LAYER_DELAY: number = 12;

  // —— 尺度与透明度 ——
  /** 按压缩放 */
  static readonly PRESS_SCALE: number = 0.96;
  /** 入场起始缩放 */
  static readonly ENTER_SCALE: number = 0.94;
  /** 弱化态透明度（遮罩下的内容） */
  static readonly DIM_OPACITY: number = 0.6;

  // —— 预设曲线（枚举形态；弹簧曲线见 MotionCurves） ——
  /** 标准缓动：进入 */
  static readonly CURVE_ENTER: Curve = Curve.Friction;
  /** 标准缓动：退出 */
  static readonly CURVE_EXIT: Curve = Curve.FastOutSlowIn;
  /** 强调缓动：锐利收尾（非弹簧；弹簧请用 MotionCurves.snappy()） */
  static readonly CURVE_SPRING: Curve = Curve.Sharp;
  /** 列表项增删的统一插值曲线 */
  static readonly CURVE_LIST: Curve = Curve.Friction;

  /** 系统「减少动效」状态（由 Ability 注入） */
  private static reduceMotion: boolean = false;

  /** 注入系统/用户偏好（幂等，重复调用无副作用）。 */
  static setReduceMotion(enabled: boolean): void {
    MotionSpec.reduceMotion = enabled;
  }

  /** 当前是否处于「减少动效」模式。 */
  static reduceMotionEnabled(): boolean {
    return MotionSpec.reduceMotion;
  }

  /**
   * 时长降级：减少动效开启时统一返回 0。
   *
   * 所有动效参数都应经此函数取值，不要直接读 `DURATION_*` 常量——
   * 否则「减少动效」只对部分动效生效，出现「有的跳、有的还动」的割裂感。
   */
  static duration(base: number): number {
    return MotionSpec.reduceMotion ? 0 : base;
  }

  /** 循环动画的帧率提示（省电：期望 30fps）。 */
  static frameRateLoop(): ExpectedFrameRateRange {
    return { min: 30, max: 60, expected: 30 };
  }

  /** 交互动画的帧率提示（期望 60fps）。 */
  static frameRateInteractive(): ExpectedFrameRateRange {
    return { min: 60, max: 120, expected: 60 };
  }
}
