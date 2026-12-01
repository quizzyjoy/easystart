import { Logger } from '@quizzyjoy/foundation';
import { PreferencesStore } from '@quizzyjoy/platform';

const DOMAIN: string = 'wear';
const TAG: string = 'WearPrivacyState';
/** 同意标记（手表端独立键；手机端的同意走 AGC 隐私托管，两者互不影响）。 */
const KEY_AGREED: string = 'wear_privacy_agreed';

/**
 * 手表端隐私同意状态。
 *
 * 合规要求：**首装先出简版说明页，同意后才放开宫格**（EasyTools / EasyRandom 同一做法）。
 * 同意状态落偏好，二次启动不再拦截。
 */
@ObservedV2
export class WearPrivacyState {
  @Trace agreed: boolean = false;
  /** 是否已完成首次读取（避免启动瞬间先闪一下主页再跳到同意页）。 */
  @Trace ready: boolean = false;

  private static instance: WearPrivacyState | undefined = undefined;

  static getInstance(): WearPrivacyState {
    if (WearPrivacyState.instance === undefined) {
      WearPrivacyState.instance = new WearPrivacyState();
    }
    return WearPrivacyState.instance;
  }

  /** 入口页启动时读偏好。 */
  load(): void {
    this.agreed = PreferencesStore.getBoolSync(KEY_AGREED, false);
    this.ready = true;
    Logger.info(DOMAIN, TAG, 'privacy agreed=' + this.agreed);
  }

  /** 同意页点「同意」后调用。 */
  accept(): void {
    this.agreed = true;
    this.ready = true;
    PreferencesStore.putSync(KEY_AGREED, true);
    Logger.info(DOMAIN, TAG, 'privacy accepted');
  }

  /** 撤回（调试/设置页预留）。 */
  revoke(): void {
    this.agreed = false;
    PreferencesStore.putSync(KEY_AGREED, false);
    Logger.info(DOMAIN, TAG, 'privacy revoked');
  }
}

/** 单例快捷入口。 */
export const wearPrivacyState: WearPrivacyState = WearPrivacyState.getInstance();
