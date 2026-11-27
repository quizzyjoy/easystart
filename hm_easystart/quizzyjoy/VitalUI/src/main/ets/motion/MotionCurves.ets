import { curves } from '@kit.ArkUI';

/**
 * 动效曲线工厂（D2 选型定稿，2026-11-04）。
 *
 * 见 `plan/动效体系-技术选型-2026-11-04.md` §2：预设三条弹簧 + 一条贝塞尔兜底。
 * 页面与组件**不得就地 `curves.xxx()`**，一律从这里取，保证全应用曲线口味一致。
 *
 * 关键语义（官方）：
 * - `springMotion` / `responsiveSpringMotion` / `interpolatingSpring`：**动画时长由曲线参数决定，
 *   `duration` 不生效**；配置 duration 不会报错，但不会缩短/延长动画，容易误判。
 * - `springCurve`：**受 `duration` 控制**，用于需要固定时长的弹簧手感。
 *
 * 2026-11-04 用户裁定：任何包都可以 import `@kit`，故本类直接放在 VitalUI（表现层）。
 */
export class MotionCurves {
  /**
   * 交互反馈（推荐默认）：按钮按下回落、开关切换、勾选。
   *
   * response 0.35s / dampingFraction 0.7：快而不弹过头。
   */
  static feedback(): curves.ICurve {
    return curves.springMotion(0.35, 0.7);
  }

  /**
   * 跟手（手势驱动）：拖拽、下拉缩放、滑动回弹。
   *
   * 与 `feedback` 的区别：响应更硬、跟随手指更紧，松手后自然收尾。
   */
  static follow(): curves.ICurve {
    return curves.responsiveSpringMotion(0.3, 0.8);
  }

  /**
   * 定长弹簧（受 duration 控制）：弹出卡片、强调出现。
   *
   * velocity 0 / mass 1 / stiffness 328 / damping 34 是系统常用的「干脆收尾」组合。
   */
  static snappy(): curves.ICurve {
    return curves.springCurve(0, 1, 328, 34);
  }

  /**
   * 柔和弹簧：大面积面板、底部弹层。
   *
   * response 更长（0.45s）、阻尼更足（0.85），减少"甩尾"感。
   */
  static gentle(): curves.ICurve {
    return curves.springMotion(0.45, 0.85);
  }

  /**
   * 贝塞尔兜底：需要 1:1 复刻设计稿给定的 cubic-bezier 时使用。
   *
   * 其余场景一律优先上面三个弹簧预设。
   */
  static bezier(x1: number, y1: number, x2: number, y2: number): curves.ICurve {
    return curves.cubicBezierCurve(x1, y1, x2, y2);
  }
}
