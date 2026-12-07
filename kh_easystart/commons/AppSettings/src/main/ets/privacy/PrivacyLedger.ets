import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';

const DOMAIN: string = '0x0001';
const TAG: string = 'PrivacyLedger';

/**
 * 隐私政策版本。
 *
 * **政策实质变更时递增**：`records()` 会拿「已同意版本」与它比对，旧同意自动失效
 * （表现为用户下次启动重新看到首启同意门）。
 */
export const PRIVACY_POLICY_VERSION: number = 1;

/**
 * 本应用隐私政策的公网 URL（开鸿上架表单「隐私声明」字段要的就是这个）。
 *
 * 与 `rawfile/policy_privacy.txt`（页面内置正文）内容同源：开鸿审核先看 URL，
 * 安装后再看首启门里的正文，两者不能对不上。
 */
export const SELF_PRIVACY_URL: string = 'https://quizzyjoy.com/privacy/easystart';

const STORE_NAME: string = 'easystart_privacy';
const KEY_LEDGER: string = 'consent_ledger_v1';

/**
 * 本地同意台账（开鸿落地版）。
 *
 * ### 为什么不用 AGC 托管
 * 应用原来的隐私一致走 `AppGalleryHelper`（AGC 隐私托管：`getAppPrivacyMgmtInfo` /
 * `requestPrivacyConsent`）。开鸿（KaihongOS）没有应用市场、没有 AGC 服务 →
 * `hasAgreed()` 恒 false、`requestConsent()` 恒「不支持」，用户永远处于
 * 「未同意、又无法同意」的死锁。所以开鸿端改成**本地台账 + 首启明文告知**。
 *
 * ### 三态设计（单 key 表达，避免多字段组合出非法状态）
 *
 * | 存储值 | 语义 | 页面文案 |
 * |---|---|---|
 * | 无 / `0` | 从未同意 | 「未签署」 |
 * | 正 `N` | 已同意政策 vN | 「已同意 · vN · 日期」 |
 * | 负 `-N` | 曾同意 vN 但已撤回 | 「已撤回 · vN」 |
 *
 * ### 生命周期
 * 1. `EntryAbility.onCreate` 调 `initPrivacyLedger(ctx)`（幂等）—— 只在这时能拿到
 *    可直接给 `preferences` 的 context，页面里再取会多一层异步；
 * 2. 页面同步读 `hasAgreed()` / `summary()`（读的是内存缓存，不 await）；
 * 3. 用户点「同意」→ `agree()` 落台账并 flush；
 * 4. 用户点「撤回」→ `revoke()` 把版本号取负（保留 vN，页面能显示「已撤回 vN」）。
 */
export class PrivacyLedger {
  private static store: preferences.Preferences | undefined = undefined;

  /** 内存缓存：页面同步读取用（读盘只在 init 时做一次）。 */
  private static ledgerValue: number = 0;

  /**
   * 初始化（幂等）。
   *
   * 必须在 `EntryAbility.onCreate` 里调：那里有 `UIAbilityContext`；
   * 页面里再调会因为拿不到稳定 context 而读出空台账。
   */
  static async init(ctx: common.UIAbilityContext): Promise<void> {
    if (PrivacyLedger.store !== undefined) {
      return;
    }
    try {
      const opts: preferences.Options = { name: STORE_NAME };
      PrivacyLedger.store = await preferences.getPreferences(ctx, opts);
      const raw: string = PrivacyLedger.store.getSync(KEY_LEDGER, '0') as string;
      const parsed: number = Number(raw);
      PrivacyLedger.ledgerValue = Number.isNaN(parsed) ? 0 : parsed;
      Logger.info(DOMAIN, TAG, `init ok, ledger=${PrivacyLedger.ledgerValue}`);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `init failed: ${e.code} ${e.message}`);
    }
  }

  /** 是否已同意当前版本（未初始化 / 无记录 / 版本过期 都返回 false）。 */
  static hasAgreed(): boolean {
    const v: number = PrivacyLedger.ledgerValue;
    return v > 0 && v >= PRIVACY_POLICY_VERSION;
  }

  /** 是否曾同意过（含已撤回）：页面据此显示「已撤回 vN」。 */
  static everAgreed(): boolean {
    return PrivacyLedger.ledgerValue !== 0;
  }

  /** 记录的版本号（正负取绝对值）。 */
  static agreedVersion(): number {
    return Math.abs(PrivacyLedger.ledgerValue);
  }

  /** 是否处于「已撤回」态。 */
  static isRevoked(): boolean {
    return PrivacyLedger.ledgerValue < 0;
  }

  /** 页面文案：未签署 / 已同意 · vN / 已撤回 · vN。 */
  static summary(): string {
    const v: number = PrivacyLedger.ledgerValue;
    if (v > 0) {
      return v >= PRIVACY_POLICY_VERSION ? `已同意 · v${v}` : `已同意旧版 v${v}（需重新确认）`;
    }
    if (v < 0) {
      return `已撤回 · v${Math.abs(v)}`;
    }
    return '未签署';
  }

  /**
   * 落「已同意」。
   *
   * 开鸿端没有 AGC 弹窗流程：调用方（首启门 / 隐私页）已经向用户**展示了完整正文**
   * 并等到了显式的「同意」点击 —— 这一步就是明示同意，直接落台账即可。
   */
  static agree(): void {
    PrivacyLedger.ledgerValue = PRIVACY_POLICY_VERSION;
    PrivacyLedger.persist();
    Logger.info(DOMAIN, TAG, `agree v${PRIVACY_POLICY_VERSION}`);
  }

  /** 撤回：保留版本号并取负，页面显示「已撤回 vN」。 */
  static revoke(): void {
    const v: number = Math.abs(PrivacyLedger.ledgerValue);
    PrivacyLedger.ledgerValue = v === 0 ? -PRIVACY_POLICY_VERSION : -v;
    PrivacyLedger.persist();
    Logger.info(DOMAIN, TAG, `revoke, ledger=${PrivacyLedger.ledgerValue}`);
  }

  private static persist(): void {
    const store: preferences.Preferences | undefined = PrivacyLedger.store;
    if (store === undefined) {
      Logger.warn(DOMAIN, TAG, 'persist skipped: store not initialized');
      return;
    }
    try {
      store.putSync(KEY_LEDGER, String(PrivacyLedger.ledgerValue));
      store.flush().catch((err: BusinessError): void => {
        Logger.error(DOMAIN, TAG, `flush failed: ${err.code}`);
      });
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `putSync failed: ${e.code} ${e.message}`);
    }
  }
}
