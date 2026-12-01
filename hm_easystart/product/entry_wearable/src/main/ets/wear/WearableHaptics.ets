import { vibrator } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';

const DOMAIN: string = 'wear';
const TAG: string = 'WearableHaptics';

/** 触觉序列中的一个节拍：延时（ms）+ 震动时长（ms）。 */
interface HapticStep {
  delay: number;
  duration: number;
}

/** 触觉语义（对齐 EasyTools 的 5 语义：结果 / 达标 / 完成 / 警告 / 轻点）。 */
export enum WearHapticSemantic {
  /** 出结果（两次短震）。 */
  RESULT = 'result',
  /** 达标/达成（一次中震）。 */
  ACHIEVE = 'achieve',
  /** 流程完成（三次短震）。 */
  FINISH = 'finish',
  /** 警告/失败（长震 + 补一记）。 */
  WARN = 'warn',
  /** 轻点/切换（一次极短震）。 */
  BEAT = 'beat'
}

/**
 * 手表端触觉语言（对齐 EasyTools `WearableHaptics`）。
 *
 * 设计要点：
 * - **零视觉通道**：手表抬手看屏成本最高，反馈一律先震动、再看文字；
 * - 本类只负责「语义 → 时长序列」编排，不直接碰 vibrator 之外的业务；
 * - 序列用 setTimeout 串联（单次都在 120ms 内，重叠影响可忽略）；
 * - 开关由设置页写入，入口页 `initFromPref()` 恢复一次。
 *
 * 注意：模拟器没有马达，`startVibration` 会返回错误码（14600101）——
 * 只能证明调用到达，**真实手感必须在手表真机上验收**。
 */
export class WearableHaptics {
  private static enabled: boolean = true;

  private constructor() {
  }

  /** 设置页写入后调用。 */
  static setEnabled(on: boolean): void {
    WearableHaptics.enabled = on;
    Logger.info(DOMAIN, TAG, 'haptics enabled=' + on);
  }

  static isEnabled(): boolean {
    return WearableHaptics.enabled;
  }

  /** 触发一个语义的触觉序列。 */
  static fire(semantic: WearHapticSemantic): void {
    if (!WearableHaptics.enabled) {
      return;
    }
    switch (semantic) {
      case WearHapticSemantic.RESULT:
        WearableHaptics.play([{ delay: 0, duration: 25 }, { delay: 70, duration: 25 }]);
        break;
      case WearHapticSemantic.ACHIEVE:
        WearableHaptics.play([{ delay: 0, duration: 40 }]);
        break;
      case WearHapticSemantic.FINISH:
        WearableHaptics.play([
          { delay: 0, duration: 30 },
          { delay: 90, duration: 30 },
          { delay: 90, duration: 30 }
        ]);
        break;
      case WearHapticSemantic.WARN:
        WearableHaptics.play([{ delay: 0, duration: 120 }, { delay: 80, duration: 40 }]);
        break;
      case WearHapticSemantic.BEAT:
      default:
        WearableHaptics.play([{ delay: 0, duration: 18 }]);
        break;
    }
  }

  /** 触感测试页「全部试一遍」：5 语义依次各来一次，间隔 520ms。 */
  static playDemo(): void {
    const semList: WearHapticSemantic[] = [
      WearHapticSemantic.RESULT,
      WearHapticSemantic.ACHIEVE,
      WearHapticSemantic.FINISH,
      WearHapticSemantic.WARN,
      WearHapticSemantic.BEAT
    ];
    semList.forEach((semantic: WearHapticSemantic, index: number): void => {
      setTimeout((): void => {
        WearableHaptics.fire(semantic);
      }, index * 520);
    });
  }

  /** 单次定时震动（供"自定义时长"调试用）。 */
  static vibrateOnce(durationMs: number): void {
    WearableHaptics.play([{ delay: 0, duration: durationMs }]);
  }

  private static play(steps: HapticStep[]): void {
    let cursor: number = 0;
    steps.forEach((step: HapticStep): void => {
      cursor += step.delay;
      const duration: number = step.duration;
      setTimeout((): void => {
        WearableHaptics.vibrate(duration);
      }, cursor);
    });
  }

  /** 真正发起一次震动；失败只记日志（模拟器无马达属预期）。 */
  private static vibrate(durationMs: number): void {
    try {
      vibrator.startVibration({
        type: 'time',
        duration: durationMs
      }, {
        id: 0,
        usage: 'alarm'
      }).catch((err: BusinessError): void => {
        Logger.warn(DOMAIN, TAG, 'vibrate failed: ' + err.code);
      });
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'vibrate throw: ' + error.code);
    }
  }
}
