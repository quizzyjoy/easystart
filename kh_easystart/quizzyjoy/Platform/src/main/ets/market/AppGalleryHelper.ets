import { common } from '@kit.AbilityKit';
import { Logger } from '@quizzyjoy/foundation';
import { AppEnvManager } from '../device/AppEnvManager';
import { PrivacyLinks } from './PrivacyLinks';

const DOMAIN: string = 'platform';
const TAG: string = 'AppGalleryHelper';

/**
 * kh（OpenHarmony）分支：设备不具备华为应用市场服务能力。
 *
 * 本文件原实现统一收口「应用市场」的四项上架后能力（检查更新 / 应用内评分 /
 * 隐私托管 / 动态图标），每项都对厂商侧服务有hard依赖。OpenHarmony SDK 23 的
 * `ets/kits/` 下**没有对应 kit 的 d.ts**，四个 manager 在编译期即不可解析，
 * 因此改为**能力整体缺失**的降级实现（同 EasyMath kh 分支已验收做法）：
 *
 * 1. 保留**全部导出名、枚举、与公开方法签名**——上层（关于页 / 隐私页 / 设置页）零改动；
 * 2. 语义映射：原「接口抛错 → 错误码映射」这一步在 kh 分支不存在（无调用即无错误码），
 *    统一收敛为 `StoreCapabilityResult.NOT_SUPPORTED` / `ConsentOutcome.NOT_SUPPORTED`，
 *    由上层既有 `StoreFeedback` 改成文案并**降级跳应用市场详情页**，回退链闭环不破；
 * 3. `canIUse` 探测与 attach 门控**保留**：将来设备若恢复能力，`isSupported()` 会重新为真，
 *    届时只需把各方法体换回真实调用，接口形状不用动；
 * 4. 隐私协议**地址**仍可用：`getPrivacyLink()` 恒回落到 `PrivacyLinks` 内置托管地址，
 *    用户点「查看在线版」照样能看到真实协议正文。
 *
 * 原错误码（供将来恢复能力时对照，勿删）：
 * - 更新 1009400001/2/7 未上架 · 1009400003 网络 · 1009400004 非前台
 *   1009400005 未同意隐私 · 1009400006 限频
 * - 评分 1021500002/3 未上架 · 1021500006 未登录 · 1021500007/8/9 已评过
 * - 隐私 1006700001 系统内部错误 · 1006700003 未接入隐私托管 · 401 参数错误
 * - 图标 1006800013 当前为系统主题图标，不允许切换
 */
/** 系统能力常量（`canIUse` 探测用，逐字对齐 @syscap 声明）。 */
const SYSCAP_UPDATE: string = 'SystemCapability.AppGalleryService.Distribution.Update';
const SYSCAP_COMMENT: string = 'SystemCapability.AppGalleryService.Distribution.Comment';
const SYSCAP_PRIVACY: string = 'SystemCapability.AppGalleryService.PrivacyManager';
const SYSCAP_ICON: string = 'SystemCapability.AppGalleryService.AppInfoManager';

/** 应用市场能力（用于能力探测与设备门控分派）。 */
export enum StoreSkill {
  UPDATE,
  COMMENT,
  PRIVACY,
  ICON
}

/**
 * 应用市场能力的**语义化结果**（v3.39）。
 *
 * UI 只消费本枚举，错误码不出 Platform（与 MarketHelper 同纪律：失败不抛异常）。
 * kh 分支下绝大多数方法恒返回 `NOT_SUPPORTED`（能力整体缺失），语义与「本机未上架 /
 * 未接入服务」一致，上层文案与跳市场兜底都可直接复用。
 */
export enum StoreCapabilityResult {
  /** 成功（更新：存在新版本；评分：弹窗已拉起；隐私：动作已执行）。 */
  OK,
  /** 检查更新：已是最新。 */
  UP_TO_DATE,
  /** 系统能力不支持 / 本应用未接入该服务（含未上架）。 */
  NOT_SUPPORTED,
  /** 未登录华为账号。 */
  NOT_SIGNED_IN,
  /** 已评过 / 一年内已评 / 评论次数达上限。 */
  ALREADY_DONE,
  /** 应用不在前台（检查更新要求前台）。 */
  NOT_FOREGROUND,
  /** 未同意隐私协议（需先走隐私同意流程）。 */
  PRIVACY_NOT_AGREED,
  /** 网络错误。 */
  NETWORK,
  /** 请求过于频繁（服务侧限频）。 */
  THROTTLED,
  /** 连接应用市场失败（未安装 / 未上架）。 */
  UNPUBLISHED,
  /** 未 attach（调用方漏掉 AppBootstrap 编排）。 */
  NOT_ATTACHED,
  /** 其他未识别失败。 */
  UNKNOWN
}

/** 官方隐私链接（同 AppPrivacyLinkType）。 */
export enum StorePrivacyKind {
  STATEMENT = 1,
  USER_AGREEMENT = 2
}

/** 官方隐私链接条目。 */
export class StorePrivacyLink {
  readonly kind: StorePrivacyKind;
  readonly url: string;

  constructor(kind: StorePrivacyKind, url: string) {
    this.kind = kind;
    this.url = url;
  }
}

/**
 * 隐私签署记录（v3.54，原来自应用市场隐私托管服务的签署结果查询）。
 *
 * 与 `StorePrivacyLink` 的区别：Link 是"协议地址"，本类记录是"用户签没签、何时签"。
 * 用于设置页展示隐私状态，避免用户不知道自己是否同意过。
 */
export class StorePrivacyRecord {
  /** 协议标识（原始结果里的 id）。 */
  readonly id: string;
  /** 协议版本号。 */
  readonly versionCode: number;
  /** 是否已同意。 */
  readonly agreed: boolean;
  /** 签署时间戳（毫秒；未签署时为 0）。 */
  readonly signingTimestamp: number;

  constructor(id: string, versionCode: number, agreed: boolean, signingTimestamp: number) {
    this.id = id;
    this.versionCode = versionCode;
    this.agreed = agreed;
    this.signingTimestamp = signingTimestamp;
  }
}

/**
 * 隐私状态的可解释结果（v3.57）。
 *
 * 只返回数组时，空数组有三种完全不同的原因，UI 只能笼统显示"未知"。这里把
 * 「为什么查不到」显式建模，让页面能给出准确说明：
 * - `UNSUPPORTED`：设备/形态不支持隐私托管能力 —— **kh 分支恒为此态**；
 * - `NOT_SUBSCRIBED`：设备支持，但本应用未接入隐私托管服务，系统里没有签署记录；
 * - `NO_RECORD`：接口可调用但返回空（应用已接入但用户尚未走过系统隐私弹窗）；
 * - `RECORDED`：拿到了记录，`agreed` 决定"已同意 / 未同意"。
 */
export enum StorePrivacyState {
  UNSUPPORTED = 'unsupported',
  NOT_SUBSCRIBED = 'notSubscribed',
  NO_RECORD = 'noRecord',
  RECORDED = 'recorded'
}

/** 隐私状态快照：状态 + 记录 + 原始错误码（便于日志与页面文案）。 */
export class StorePrivacySnapshot {
  readonly state: StorePrivacyState;
  readonly records: StorePrivacyRecord[];
  /** 业务错误码（0 = 无错误；kh 分支恒为 0，即"不是出错，是本机没有这项服务"）。 */
  readonly errorCode: number;

  constructor(state: StorePrivacyState, records: StorePrivacyRecord[], errorCode: number) {
    this.state = state;
    this.records = records;
    this.errorCode = errorCode;
  }
}

/**
 * 隐私链接查询快照：查"签没签"是 `StorePrivacySnapshot`，查"协议正文在哪"是本类。
 * 保留 `errorCode` 是把失败原因如实暴露给诊断弹窗。
 */
export class StorePrivacyLinkSnapshot {
  /** 系统能力 / 设备形态是否允许调用该接口。 */
  readonly supported: boolean;
  /** 拿到的协议链接（0~2 条：隐私声明 / 用户协议）。kh 分支恒为 0 条。 */
  readonly links: StorePrivacyLink[];
  /** 业务错误码（0 = 无错误）。 */
  readonly errorCode: number;

  constructor(supported: boolean, links: StorePrivacyLink[], errorCode: number) {
    this.supported = supported;
    this.links = links;
    this.errorCode = errorCode;
  }
}

/** 动态图标条目。 */
export class StoreDynamicIcon {
  readonly iconId: string;
  readonly iconUrl: string;
  readonly enabled: boolean;

  constructor(iconId: string, iconUrl: string, enabled: boolean) {
    this.iconId = iconId;
    this.iconUrl = iconUrl;
    this.enabled = enabled;
  }
}

/**
 * 隐私弹窗调用结果（v3.84）。
 *
 * 为什么要分这五态而不是一个 boolean：调用方要能区分
 * "用户拒绝了"（弹窗走完了，不需要兜底）与"弹窗根本没起来"（需要引导去看在线版）。
 */
export enum ConsentOutcome {
  /** 弹窗走完，且结果里至少一条为已同意。 */
  CONSENTED = 'consented',
  /** 弹窗走完，但没有任何已同意记录（用户拒绝/未勾选）。 */
  DECLINED = 'declined',
  /** 设备/形态不支持隐私托管能力 —— **kh 分支恒为此态**。 */
  NOT_SUPPORTED = 'notSupported',
  /** 本应用未接入隐私托管服务。 */
  NOT_SUBSCRIBED = 'notSubscribed',
  /** 其它异常。 */
  FAILED = 'failed'
}

/** 是否属于"弹窗已成功走完"（此时不需要再引导用户去看在线版）。 */
export function consentDialogShown(outcome: ConsentOutcome): boolean {
  return outcome === ConsentOutcome.CONSENTED || outcome === ConsentOutcome.DECLINED;
}

/**
 * 应用市场能力收口（v3.39；kh 分支降级 v0.1）。
 *
 * 定位：**上架后能力**的唯一入口——检查更新 / 应用内评分 / 隐私链接与撤回 / 动态图标。
 *
 * kh 分支的三条纪律（与原实现一致，只是把"调用失败"提前成"能力不存在"）：
 * 1. **先探测再调用**：`canIUse(syscap)` 为 false 直接 `NOT_SUPPORTED`，不赌异常；
 * 2. **失败不抛**：所有方法仍返回语义枚举 / 空集合，界面永远有东西可显示；
 * 3. **降级交给调用方**：本类不做 UI，调用方拿到 `NOT_SUPPORTED` 后自行
 *    回退（跳应用市场详情页 / 本地协议文本 / 隐藏入口），保证「点了有反应」。
 *
 * 生命周期：attach / detach 成对（AppBootstrap.prepare / destroy 编排）。
 */
export class AppGalleryHelper {
  private static instance: AppGalleryHelper | undefined = undefined;

  private context: common.UIAbilityContext | undefined = undefined;

  private constructor() {
  }

  static getInstance(): AppGalleryHelper {
    if (AppGalleryHelper.instance === undefined) {
      AppGalleryHelper.instance = new AppGalleryHelper();
    }
    return AppGalleryHelper.instance;
  }

  attach(context: common.UIAbilityContext): void {
    this.context = context;
    Logger.info(DOMAIN, TAG, 'attached (kh: market services unavailable)');
  }

  detach(): void {
    this.context = undefined;
    Logger.info(DOMAIN, TAG, 'detached');
  }

  // ———————— 能力探测 ————————

  /** 系统是否提供该能力（canIUse 全局函数，API 12+）。kh 分支恒为 false。 */
  isSupported(skill: StoreSkill): boolean {
    let syscap: string = SYSCAP_UPDATE;
    if (skill === StoreSkill.COMMENT) {
      syscap = SYSCAP_COMMENT;
    } else if (skill === StoreSkill.PRIVACY) {
      syscap = SYSCAP_PRIVACY;
    } else if (skill === StoreSkill.ICON) {
      syscap = SYSCAP_ICON;
    }
    try {
      return canIUse(syscap);
    } catch (err) {
      return false;
    }
  }

  /**
   * 设备形态门控（与设备能力矩阵一致，逐能力不同）。
   * 评分仅 phone / tablet / 2in1；隐私无 wearable；更新与图标不额外限制。
   */
  private deviceAllowed(skill: StoreSkill): boolean {
    const device: string = AppEnvManager.get().deviceType;
    if (skill === StoreSkill.COMMENT) {
      return device === 'phone' || device === 'tablet' || device === '2in1';
    }
    if (skill === StoreSkill.PRIVACY) {
      return device !== 'wearable';
    }
    return true;
  }

  /** 能力是否可用（系统能力 + 设备形态 + 已 attach 三者同时满足）。 */
  usable(skill: StoreSkill): boolean {
    return this.context !== undefined && this.deviceAllowed(skill) && this.isSupported(skill);
  }

  // ———————— 检查更新 ————————

  /**
   * 检查是否有新版本。
   *
   * kh：无升级服务，`OK`（有新版）与 `UP_TO_DATE`（已最新）都不可能产生，
   * 恒返回 `NOT_SUPPORTED`；上层按既有映射提示「暂不可用」并降级跳市场详情页。
   *
   * @param force true = 忽略节流（用户主动点击时用）；kh 分支无请求可节流，仅保留签名
   */
  async checkUpdate(force: boolean): Promise<StoreCapabilityResult> {
    if (this.context === undefined) {
      return StoreCapabilityResult.NOT_ATTACHED;
    }
    Logger.info(DOMAIN, TAG, `checkUpdate skipped (kh: unsupported, force=${force})`);
    return StoreCapabilityResult.NOT_SUPPORTED;
  }

  /** 拉起系统升级弹框（用户主动点击后调用）。kh：无该弹框，恒 `NOT_SUPPORTED`。 */
  async showUpdateDialog(): Promise<StoreCapabilityResult> {
    if (this.context === undefined) {
      return StoreCapabilityResult.NOT_ATTACHED;
    }
    Logger.info(DOMAIN, TAG, 'showUpdateDialog skipped (kh: unsupported)');
    return StoreCapabilityResult.NOT_SUPPORTED;
  }

  // ———————— 应用内评分 ————————

  /** 拉起应用内评分弹窗（不离开应用）。kh：无评分服务，恒 `NOT_SUPPORTED`。 */
  async showCommentDialog(): Promise<StoreCapabilityResult> {
    if (this.context === undefined) {
      return StoreCapabilityResult.NOT_ATTACHED;
    }
    Logger.info(DOMAIN, TAG, 'showCommentDialog skipped (kh: unsupported)');
    return StoreCapabilityResult.NOT_SUPPORTED;
  }

  // ———————— 隐私管理 ————————

  /**
   * 读取官方隐私声明 / 用户协议链接。
   *
   * kh：无隐私托管服务可查，恒返回空数组；调用方的回退顺序不受影响——
   * `getPrivacyLink()` 会继续落到 `PrivacyLinks` 内置托管地址。
   */
  getPrivacyLinks(): StorePrivacyLink[] {
    const links: StorePrivacyLink[] = [];
    Logger.info(DOMAIN, TAG, 'getPrivacyLinks (kh: no hosted privacy service)');
    return links;
  }

  /** 链接查询快照（含失败码）。kh：`supported` 如实反映探测结果，链接 0 条、错误码 0。 */
  getPrivacyLinkSnapshot(): StorePrivacyLinkSnapshot {
    const supported: boolean = this.usable(StoreSkill.PRIVACY);
    return new StorePrivacyLinkSnapshot(supported, this.getPrivacyLinks(), 0);
  }

  /**
   * 取某一类协议链接（三层顺序，与原实现一致）：
   *
   * 1. 隐私托管服务返回的官方链接 —— kh 分支恒无；
   * 2. **内置真实托管地址** `PrivacyLinks.hostedUrl(kind)` —— kh 分支的实际着陆点，
   *    用户点「查看在线版」照样能看到真实协议正文；
   * 3. 返回空串表示连常量都没有（理论上不会发生），调用方回退本地 rawfile 离线副本。
   */
  getPrivacyLink(kind: StorePrivacyKind): string {
    const links: StorePrivacyLink[] = this.getPrivacyLinks();
    for (let i: number = 0; i < links.length; i++) {
      if (links[i].kind === kind) {
        return links[i].url;
      }
    }
    return PrivacyLinks.hostedUrl(kind);
  }

  /** 查询隐私政策签署结果（v3.54）。kh：无托管服务，恒无签署记录 → 空数组。 */
  getPrivacyResults(): StorePrivacyRecord[] {
    return [];
  }

  /**
   * 查询隐私状态（v3.57）：把"查不到"的原因区分开。
   *
   * kh 分支返回 `UNSUPPORTED`（本机没有该服务），而不是 `NO_RECORD`
   * （那会被页面说成"你还没同意过"——不实）。页面据此显示
   * 「当前设备不支持隐私托管服务」，语义准确。
   */
  getPrivacySnapshot(): StorePrivacySnapshot {
    return new StorePrivacySnapshot(StorePrivacyState.UNSUPPORTED, [], 0);
  }

  /**
   * 撤回隐私授权（用户在设置页主动撤回）。
   *
   * kh：没有托管授权可撤回，恒 `NOT_SUPPORTED`，页面据此提示而不误报"已撤回"。
   */
  revokePrivacyConsent(): StoreCapabilityResult {
    Logger.info(DOMAIN, TAG, 'revokePrivacyConsent skipped (kh: unsupported)');
    return StoreCapabilityResult.NOT_SUPPORTED;
  }

  /**
   * 拉起系统标准隐私弹窗请求授权（v3.82）。
   *
   * kh：系统隐私弹窗不存在，恒返回 `NOT_SUPPORTED`；调用方（隐私政策页）据此
   * 提示「当前设备不支持」并引导到下方「查看隐私政策在线版」——在线版走
   * `getPrivacyLink()` 的内置托管地址，正文仍可见。
   */
  async requestPrivacyConsent(): Promise<ConsentOutcome> {
    Logger.info(DOMAIN, TAG, 'requestPrivacyConsent skipped (kh: unsupported)');
    return ConsentOutcome.NOT_SUPPORTED;
  }

  // ———————— 动态图标 ————————

  /** 查询可用动态图标（未配置 / 未上架时返回空数组）。kh：恒空数组。 */
  async queryDynamicIcons(): Promise<StoreDynamicIcon[]> {
    const icons: StoreDynamicIcon[] = [];
    Logger.info(DOMAIN, TAG, 'queryDynamicIcons (kh: unsupported)');
    return icons;
  }

  /** 切换到指定动态图标。kh：恒 `NOT_SUPPORTED`，页面据此隐藏/禁用切换入口。 */
  async selectDynamicIcon(iconId: string): Promise<StoreCapabilityResult> {
    Logger.info(DOMAIN, TAG, `selectDynamicIcon skipped (kh: unsupported, id=${iconId})`);
    return StoreCapabilityResult.NOT_SUPPORTED;
  }

  /** 恢复默认图标。kh：恒 `NOT_SUPPORTED`。 */
  async disableDynamicIcon(): Promise<StoreCapabilityResult> {
    Logger.info(DOMAIN, TAG, 'disableDynamicIcon skipped (kh: unsupported)');
    return StoreCapabilityResult.NOT_SUPPORTED;
  }
}
