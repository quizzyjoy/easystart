/**
 * 政策子页（隐私政策 / 用户协议 / 第三方 SDK 清单共用）。
 *
 * `kind = 'privacy'`（v3.84，**对齐 数易 的 PrivacyPolicy 页**）：
 * 只做三件事，正文交给系统弹窗与 AGC 托管服务——不再内置离线全文。
 *
 * 1. **状态**：`getAppPrivacyResult()` 归一成一句话（不支持 / 未接入 / 未签署 / 已签署 / 已撤回）；
 * 2. **授权**：`requestAppPrivacyConsent()` 拉起系统标准化隐私弹窗，弹窗里是 AGC 托管的**当前生效版本**；
 * 3. **在线版**：系统弹窗拉不起来时的兜底 —— **应用内 Web 弹窗**渲染托管 H5（不是甩到浏览器）；
 * 4. 已签署时额外给「撤销授权」。
 *
 * `kind = 'terms' | 'sdk'`：仍走 `RawFileTextView` 离线正文（协议与 SDK 清单变化频率低，
 * 且 SDK 清单需随依赖手改，离线更可控）。
 */
import { RawFileTextView } from '../../component/RawFileTextView';
import { HostedPrivacyDialog } from '../../component/HostedPrivacyDialog';
import { PrivacyLedger, SELF_PRIVACY_URL } from '../../privacy/PrivacyLedger';
import { AppDialog, ButtonVariant, CommonButton, CommonToast, DialogSemantic } from '@easystart/app-component';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import {
  AppGalleryHelper,
  ConsentOutcome,
  consentDialogShown,
  StoreCapabilityResult,
  StorePrivacyKind,
  StorePrivacyRecord,
  StorePrivacySnapshot,
  StorePrivacyState
} from '@quizzyjoy/platform';
import { BusinessError } from '@kit.BasicServicesKit';

@ComponentV2
export struct PolicyView {
  @Param kind: string = 'privacy';
  /** 状态文案（空串 = 尚未取到）。 */
  @Local privacyStateText: string = '';
  /** 是否已签署（决定「撤销授权」是否出现）。 */
  @Local privacyAgreed: boolean = false;
  /** 操作进行中（防连点）。 */
  @Local privacyBusy: boolean = false;
  /** 失败反馈条（应用内可见，不依赖系统 Toast 浮层）。 */
  @Local feedbackText: ResourceStr = '';
  private feedbackTimer: number = -1;

  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

  /** 托管版隐私政策弹窗控制器（每次打开时重建，保证取到最新 onlineUrl）。 */
  private hostedDialogController: CustomDialogController | null = null;

  private static readonly SDK_INFO_TIP: string =
    '本页是模板自带的真实 SDK 清单：实际的四个第三方依赖 + 系统 SDK，并标注均不收集个人信息。\n' +
      'fork 后请按你实际集成的第三方 SDK 逐条替换（名称 / 提供方 / 用途 / 收集的信息 / 链接）。\n' +
      '替换位置：commons/AppSettings/src/main/resources/rawfile/sdk_list.txt';

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  private policyFileName(): string {
    if (this.kind === 'terms') {
      return 'policy_terms.txt';
    }
    if (this.kind === 'sdk') {
      return 'sdk_list.txt';
    }
    return 'policy_privacy.txt';
  }

  /** 资源字符串取纯文本（Web 弹窗的字符串参数需要 string）。 */
  private str(res: Resource): string {
    try {
      return this.getUIContext().getHostContext()!
        .resourceManager.getStringSync(res.id);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      return '';
    }
  }

  /** 统一失败反馈：应用内反馈条（3.2s）+ 系统 Toast 双通道，避免「点了没反应」。 */
  private notifyFailure(res: ResourceStr): void {
    this.feedbackText = res;
    if (this.feedbackTimer >= 0) {
      clearTimeout(this.feedbackTimer);
    }
    this.feedbackTimer = setTimeout((): void => {
      this.feedbackText = '';
      this.feedbackTimer = -1;
    }, 3200);
    CommonToast.warn(res);
  }

  private pad(v: number): string {
    return v < 10 ? `0${v}` : `${v}`;
  }

  aboutToAppear(): void {
    this.refreshPrivacyState();
  }

  aboutToDisappear(): void {
    if (this.feedbackTimer >= 0) {
      clearTimeout(this.feedbackTimer);
      this.feedbackTimer = -1;
    }
  }

  /**
   * 查询隐私状态，归一成一句话（对齐 EasyMath `PrivacyPolicy.refreshState`）。
   *
   * 五种态各有独立文案：不把"查不到"说成"没同意"。
   */
  /**
   * 是否走**本地台账**（开鸿端）。
   *
   * 判据来自能力层：`AppGalleryHelper.getPrivacySnapshot()` 在 kh 分支恒为 `UNSUPPORTED`
   * （没有应用市场 / 没有 AGC）。此时 AGC 的三件套（授权 / 在线版 / 撤回）全部不可用，
   * 统一改走 `PrivacyLedger` 的本地三态台账，页面文案与按钮也据此切换。
   *
   * 不用 `isSupported(skill)` 是因为隐私能力没有单独的 StoreSkill 枚举，
   * 而 snapshot 的 UNSUPPORTED 就是「本机没有隐私托管能力」的权威信号。
   */
  private useLocalLedger(): boolean {
    return AppGalleryHelper.getInstance().getPrivacySnapshot().state === StorePrivacyState.UNSUPPORTED;
  }

  private refreshPrivacyState(): void {
    if (this.kind !== 'privacy') {
      return;
    }
    // 开鸿：本地台账三态（未签署 / 已同意 vN / 已撤回 vN）
    if (this.useLocalLedger()) {
      this.privacyStateText = PrivacyLedger.summary();
      this.privacyAgreed = PrivacyLedger.hasAgreed();
      return;
    }
    const snapshot: StorePrivacySnapshot = AppGalleryHelper.getInstance().getPrivacySnapshot();
    if (snapshot.state === StorePrivacyState.UNSUPPORTED) {
      this.privacyStateText = this.str($r('app.string.settings_privacy_st_unsupported'));
    } else if (snapshot.state === StorePrivacyState.NOT_SUBSCRIBED) {
      this.privacyStateText = this.str($r('app.string.settings_privacy_st_not_subscribed'));
    } else if (snapshot.state === StorePrivacyState.NO_RECORD) {
      this.privacyStateText = this.str($r('app.string.settings_privacy_st_none'));
    } else {
      const records: StorePrivacyRecord[] = snapshot.records;
      const agreed: StorePrivacyRecord | undefined =
        records.find((r: StorePrivacyRecord): boolean => r.agreed);
      if (agreed === undefined) {
        const version: number = records.length > 0 ? records[0].versionCode : 0;
        this.privacyStateText = this.str($r('app.string.settings_privacy_st_revoked')) + ` v${version}`;
      } else if (agreed.signingTimestamp > 0) {
        const d: Date = new Date(agreed.signingTimestamp);
        const day: string = `${d.getFullYear()}-${this.pad(d.getMonth() + 1)}-${this.pad(d.getDate())}`;
        this.privacyStateText = this.str($r('app.string.settings_privacy_st_agreed'))
          + ` v${agreed.versionCode} · ${day}`;
      } else {
        this.privacyStateText = this.str($r('app.string.settings_privacy_st_agreed'))
          + ` v${agreed.versionCode}`;
      }
    }
    const agreedRecord: StorePrivacyRecord | undefined =
      snapshot.records.find((r: StorePrivacyRecord): boolean => r.agreed);
    this.privacyAgreed = agreedRecord !== undefined;
  }

  /**
   * 「隐私政策授权」：拉起系统标准化隐私弹窗（内容为 AGC 托管的最新版）。
   *
   * 失败分流成 Toast 而不是弹窗：这里只是"没拉起来"，轻提示更合适，
   * 用户看完可以立刻点下面的「查看隐私政策在线版」。
   */
  private async authorize(): Promise<void> {
    if (this.privacyBusy) {
      return;
    }
    this.privacyBusy = true;
    // 开鸿：页面已内置完整正文（见 privacyPanel 的 RawFileTextView），
    // 用户点「授权」就是明示同意，直接落本地台账，不再依赖 AGC 弹窗
    if (this.useLocalLedger()) {
      PrivacyLedger.agree();
      this.privacyBusy = false;
      this.refreshPrivacyState();
      CommonToast.info(('app.string.settings_privacy_agree_done'));
      return;
    }
    let outcome: ConsentOutcome = ConsentOutcome.FAILED;
    try {
      outcome = await AppGalleryHelper.getInstance().requestPrivacyConsent();
    } catch (err) {
      outcome = ConsentOutcome.FAILED;
    }
    this.privacyBusy = false;
    this.refreshPrivacyState();
    if (consentDialogShown(outcome)) {
      // 弹窗已经走完（同意或拒绝都算走通），不需要再引导
      return;
    }
    let msg: Resource = $r('app.string.settings_privacy_dialog_failed');
    if (outcome === ConsentOutcome.NOT_SUPPORTED) {
      msg = $r('app.string.settings_privacy_dialog_unsupported');
    } else if (outcome === ConsentOutcome.NOT_SUBSCRIBED) {
      msg = $r('app.string.settings_privacy_dialog_not_subscribed');
    }
    this.notifyFailure(msg);
  }

  /** 「查看在线版」：应用内 Web 弹窗渲染 AGC 托管协议（失败可在弹窗内重试或转浏览器）。 */
  private openOnline(): void {
    const url: string = this.onlineUrl();
    if (url.length === 0) {
      CommonToast.info($r('app.string.settings_privacy_open_failed'));
      return;
    }
    const dialog: CustomDialogController = new CustomDialogController({
      builder: HostedPrivacyDialog({
        url: url,
        title: this.str($r('app.string.settings_privacy_hosted_title')),
        closeText: this.str($r('app.string.settings_privacy_hosted_close')),
        loadingText: this.str($r('app.string.settings_privacy_hosted_loading')),
        failText: this.str($r('app.string.settings_privacy_hosted_fail')),
        retryText: this.str($r('app.string.settings_privacy_hosted_retry')),
        browserText: this.str($r('app.string.settings_privacy_hosted_browser')),
        loadFailToast: this.str($r('app.string.settings_privacy_web_load_failed')),
        browserFailToast: this.str($r('app.string.settings_privacy_browser_failed')),
        // 关闭走显式回调：真机实测 @CustomDialog 的 controller 自动注入在该场景拿不到实例
        onClose: (): void => {
          this.hostedDialogController?.close();
        }
      }),
      alignment: DialogAlignment.Center,
      autoCancel: true,
      maskColor: '#66000000'
    });
    this.hostedDialogController = dialog;
    dialog.open();
  }

  /** 撤销授权（不可逆操作，先二次确认）。 */
  private confirmRevoke(): void {
    const title: string = this.str($r('app.string.settings_privacy_revoke'));
    AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM, title,
      this.str($r('app.string.settings_privacy_revoke_msg')),
      (): void => {
        this.doRevoke();
      }, title);
  }

  private doRevoke(): void {
    if (this.useLocalLedger()) {
      PrivacyLedger.revoke();
      this.refreshPrivacyState();
      CommonToast.info(('app.string.settings_privacy_revoked_done'));
      return;
    }
    const result: StoreCapabilityResult = AppGalleryHelper.getInstance().revokePrivacyConsent();
    const ok: boolean = result === StoreCapabilityResult.OK;
    this.refreshPrivacyState();
    CommonToast.info(ok
      ? $r('app.string.settings_privacy_revoked_done')
      : $r('app.string.settings_privacy_revoke_failed'));
  }

  /**
   * 在线托管地址：AppGallery 返回的官方链接优先，未托管 / 未上架时回退内置托管地址。
   */
  private onlineUrl(): string {
    if (this.kind === 'terms') {
      return AppGalleryHelper.getInstance().getPrivacyLink(StorePrivacyKind.USER_AGREEMENT);
    }
    if (this.kind === 'privacy') {
      return AppGalleryHelper.getInstance().getPrivacyLink(StorePrivacyKind.STATEMENT);
    }
    return '';
  }

  /** 状态卡（完全对齐 EasyMath：恒定 info 图标 + 标签 + 状态值，无额外入口）。 */
  @Builder
  statusCard() {
    Row({ space: AppSpacing.SM }) {
      SymbolGlyph($r('sys.symbol.info_circle'))
        .fontSize(15)
        .fontColor([$r('app.color.app_text_secondary')])
      Column({ space: 2 }) {
        Text($r('app.string.settings_privacy_state_label'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')
        Text(this.privacyStateText)
          .fontSize(AppFontSize.BODY)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.LG)
    .backgroundColor($r('app.color.app_bg_card'))
    .alignItems(VerticalAlign.Center)
  }

  /** 隐私政策：状态 + 2~3 个按钮（与 EasyMath 同构）。 */
  @Builder
  privacyPanel() {
    Column({ space: AppSpacing.MD }) {
      this.statusCard()

      // 内置正文（《开鸿上架流程》§2.3）：开鸿端没有 AGC 弹窗，正文必须画在页面里，
      // 否则用户点「授权」时屏幕上没有任何可读内容，不构成明示同意。
      // 高度给固定值而不是 layoutWeight：外层是 Scroll，正文自己再滚会出双滚动条。
      if (this.useLocalLedger()) {
        Column() {
          RawFileTextView({
            fileName: 'policy_privacy.txt',
            infoTip: '',
            onlineUrl: SELF_PRIVACY_URL
          })
        }
        .width('100%')
        .height(420)
        .borderRadius(AppRadius.MD)
        .backgroundColor($r('app.color.app_bg_card'))
        .clip(true)
      }

      if (``.length > 0) {
        Text(this.feedbackText)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_warning'))
          .width('100%')
          .padding(AppSpacing.SM)
          .borderRadius(AppRadius.MD)
          .backgroundColor($r('app.color.app_warning_container'))
      }

      // ① 授权（系统标准化弹窗）——《开鸿上架流程》§2.4：已同意就隐藏，
      //    否则状态显示「已同意」但按钮还在，用户会以为没生效
      if (!this.privacyAgreed) {
        CommonButton({
          text: $r('app.string.settings_privacy_authorize'),
          variant: ButtonVariant.PRIMARY,
          disabled: this.privacyBusy,
          onAction: (): void => {
            this.authorize();
          }
        })
      }

      // ② 在线版（应用内 Web 弹窗）——开鸿端隐藏：正文已在上面内置，
      //    再给一个打不开的 AGC 链接只会让用户困惑
      if (!this.useLocalLedger()) {
        CommonButton({
          text: $r('app.string.settings_privacy_online_link'),
          variant: ButtonVariant.SECONDARY,
          disabled: this.privacyBusy,
          onAction: (): void => {
            this.openOnline();
          }
        })
      }

      // ③ 撤销（仅已签署）
      if (this.privacyAgreed) {
        CommonButton({
          text: $r('app.string.settings_privacy_revoke'),
          variant: ButtonVariant.SECONDARY,
          disabled: this.privacyBusy,
          onAction: (): void => {
            this.confirmRevoke();
          }
        })
      }

      Blank()
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.kind === 'privacy') {
      Column() {
        // 隐私面板内容可滚动，保证短窗口 / 大字号下按钮可达（B04-UI-003）
        Scroll() {
          this.privacyPanel()
        }
        .width('100%')
        .layoutWeight(1)
        .align(Alignment.Top)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
      .width('100%')
      .height('100%')
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.MD,
        // 设置子页没有底部页签，只避让真实手势条 + 呼吸间距（B04-UI-003）
        bottom: Math.max(this.windowAdapter.bottomAvoidVp, 0) + AppSpacing.LG
      })
      .backgroundColor($r('app.color.app_bg_page'))
    } else {
      Column() {
        RawFileTextView({
          fileName: this.policyFileName(),
          infoTip: this.kind === 'sdk' ? PolicyView.SDK_INFO_TIP : '',
          onlineUrl: this.onlineUrl()
        })
          .layoutWeight(1)
      }
      .width('100%')
      .height('100%')
    }
  }
}
