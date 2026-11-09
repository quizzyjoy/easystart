import { promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { Logger } from '@quizzyjoy/foundation';

const DOMAIN: string = 'platform';
const TAG: string = 'ShareHelper';

/** 降级提示文案（平台层无独立资源包，用字面量；三语文案在调用方页面侧）。 */
const UNSUPPORTED_TOAST: string = '当前平台不支持系统分享';

/** 分享选项（可选字段，未提供走默认；回调可选订阅）。 */
export interface ShareOptions {
  /** 分享内容标题（原生面板的预览标题，kh 分支仅记录日志） */
  title?: string;
  /** 分享内容描述（原生面板的预览描述，kh 分支仅记录日志） */
  description?: string;
  /** 分享面板关闭回调 */
  onPanelDismiss?: () => void;
  /** 分享到目标应用完成回调（回传目标应用名） */
  onShareCompleted?: (targetName: string) => void;
}

/**
 * 系统分享机制封装（v3.2 → kh 分支降级 v0.1）。
 *
 * 【降级原因】原实现全部收敛在 `@kit.ShareKit`（`systemShare.SharedData` /
 * `ShareController`）上，该 kit 属厂商侧能力：OpenHarmony SDK 23 的 `ets/kits/` 下
 * **没有对应 d.ts**，编译期即不可解析。（本文件历史上就已预登记为「唯一 ShareKit 触点、
 * lite 分支整文件裁剪」——现在就是执行那次裁剪。）
 *
 * 【降级做法】保留**类名、单例入口、attach/detach 生命周期与全部公开方法签名**，
 * 内部统一改为 toast 提示 + 立刻回调 `onPanelDismiss`：
 * - `shareText` / `shareLink` / `shareFile` 仍是同步 `void`，调用点零改动；
 * - 面板既然没起来，就按「面板已关闭」通知宿主，页面上的反馈条/状态复位逻辑照常收口；
 * - `onShareCompleted` **不会**被调用（没有真实分享动作，绝不能让页面误报"已分享"）。
 *
 * 【替代路径】OpenHarmony 上需要"分享/发送"时，可直接用隐式 Want（`ohos.want.action.sendData`
 * 或 `viewData` + `entity.system.browsable`）交给浏览器/邮件等可处理方，
 * 参考同目录 `MarketHelper` 的 openInBrowser 写法；本类不代为实现该策略。
 *
 * 生命周期：attach 与 detach 成对（AppBootstrap.prepare / destroy 编排）。
 */
export class ShareHelper {
  private static instance: ShareHelper | undefined = undefined;

  private context: common.UIAbilityContext | undefined = undefined;

  private constructor() {
  }

  static getInstance(): ShareHelper {
    if (ShareHelper.instance === undefined) {
      ShareHelper.instance = new ShareHelper();
    }
    return ShareHelper.instance;
  }

  /** 注入上下文（UIAbility.onCreate 中调用，与 detach 成对）。 */
  attach(context: common.UIAbilityContext): void {
    this.context = context;
    Logger.info(DOMAIN, TAG, 'attached (kh: system share unavailable)');
  }

  /** 解绑（onDestroy 中调用，与 attach 成对）。 */
  detach(): void {
    this.context = undefined;
    Logger.info(DOMAIN, TAG, 'detached');
  }

  /** 分享纯文本。kh：无系统分享面板，toast 提示后立即回调关闭。 */
  shareText(content: string, options?: ShareOptions): void {
    Logger.info(DOMAIN, TAG, `shareText skipped (kh: unsupported), length=${content.length}`);
    this.notifyUnsupported(options);
  }

  /** 分享链接（https 等 URL）。kh：同 shareText。 */
  shareLink(url: string, options?: ShareOptions): void {
    Logger.info(DOMAIN, TAG, `shareLink skipped (kh: unsupported), url=${url}`);
    this.notifyUnsupported(options);
  }

  /**
   * 分享本地文件（应用沙箱内绝对路径）。kh：同 shareText。
   *
   * 保留 `path` 入参以维持签名不变；路径合法性校验归调用方，
   * 本分支不读文件、不做 URI 转换。
   */
  shareFile(path: string, options?: ShareOptions): void {
    Logger.info(DOMAIN, TAG, `shareFile skipped (kh: unsupported), path=${path}`);
    this.notifyUnsupported(options);
  }

  /** 统一降级反馈：toast 说明原因，并按「面板已关闭」通知宿主。 */
  private notifyUnsupported(options?: ShareOptions): void {
    try {
      promptAction.showToast({ message: UNSUPPORTED_TOAST, duration: 2000 });
    } catch (err) {
      // toast 本身失败（如无 UI 上下文）也不能让分享入口崩掉
      Logger.warn(DOMAIN, TAG, 'showToast failed in share fallback');
    }
    const onDismiss: (() => void) | undefined = options?.onPanelDismiss;
    if (onDismiss !== undefined) {
      onDismiss();
    }
  }
}
