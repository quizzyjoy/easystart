/**
 * 政策子页（隐私政策 / 用户协议 / 第三方 SDK 清单共用）。
 *
 * `kind = 'privacy'`（v3.82 改版）：**不再渲染离线政策全文**，改为「授权状态 + 按钮」。
 * 理由：政策文本会随 AGC 侧更新而变，内置副本必然过期；用户真正要做的决策只有三件——
 * 看状态、同意、撤回，以及随时查看托管的最新版。
 *
 * `kind = 'terms' | 'sdk'`：仍走 `RawFileTextView` 离线正文（协议与 SDK 清单变化频率低，
 * 且 SDK 清单需要随依赖变更手改，离线更可控）。
 *
 * 三个能力都来自 AppGallery Kit `privacyManager`：
 * - 状态：`getAppPrivacyResult()`（封装在 `AppGalleryHelper.getPrivacySnapshot`）
 * - 同意：`requestAppPrivacyConsent(context)`（拉起系统标准弹窗）
 * - 撤回：`disableService()`
 * 未接入隐私托管时三者都会抛 `1006700003`，页面对应显示「未接入」并禁用授权/撤回。
 */
import { RawFileTextView } from '../../component/RawFileTextView';
import { AppDialog, ButtonVariant, CommonButton, DialogSemantic } from '@easystart/app-component';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { SelfSignature, SelfSignatureReader } from '@quizzyjoy/platform';
import { StorePrivacyLink, StorePrivacyLinkSnapshot } from '@quizzyjoy/platform';
import {
  AppGalleryHelper,
  MarketHelper,
  StoreCapabilityResult,
  StorePrivacyKind,
  StorePrivacyRecord,
  StorePrivacySnapshot,
  StorePrivacyState
} from '@quizzyjoy/platform';

@ComponentV2
export struct PolicyView {
  @Param kind: string = 'privacy';
  /** 状态文案（v3.54 来自 getAppPrivacyResult）。 */
  @Local privacyState: string = '状态检查中…';
  /** 是否已签署（决定「撤销授权」是否出现）。 */
  @Local privacyGranted: boolean = false;
  /** 是否接入隐私托管（未接入时授权/撤回都会抛 1006700003，按钮置灰）。 */
  @Local privacySubscribed: boolean = false;
  /** 操作进行中（防连点）。 */
  @Local privacyBusy: boolean = false;

  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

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

  aboutToAppear(): void {
    this.refreshPrivacyState();
  }

  /**
   * 查询隐私状态：把"查不到"的三种原因区分开，并同步决定按钮可用性。
   *
   * - UNSUPPORTED：系统形态不支持（如手表）→ 只留在线版；
   * - NOT_SUBSCRIBED：本应用未接入 AGC 隐私托管（1006700003）→ 只留在线版；
   * - NO_RECORD：接入但没签署记录 → 可授权；
   * - RECORDED：有记录 → 看 agreed 决定"已同意 / 已撤回"。
   */
  private refreshPrivacyState(): void {
    if (this.kind !== 'privacy') {
      return;
    }
    const snapshot: StorePrivacySnapshot = AppGalleryHelper.getInstance().getPrivacySnapshot();
    if (snapshot.state === StorePrivacyState.UNSUPPORTED) {
      this.privacyState = '当前设备不支持查询（未连接应用市场服务）';
      this.privacySubscribed = false;
      this.privacyGranted = false;
      return;
    }
    if (snapshot.state === StorePrivacyState.NOT_SUBSCRIBED) {
      this.privacyState = '本应用未接入应用市场隐私托管服务';
      this.privacySubscribed = false;
      this.privacyGranted = false;
      return;
    }
    this.privacySubscribed = true;
    if (snapshot.state === StorePrivacyState.NO_RECORD) {
      this.privacyState = '未签署';
      this.privacyGranted = false;
      return;
    }
    const records: StorePrivacyRecord[] = snapshot.records;
    const agreed: StorePrivacyRecord | undefined =
      records.find((r: StorePrivacyRecord): boolean => r.agreed);
    if (agreed === undefined) {
      this.privacyGranted = false;
      this.privacyState = records.length > 0 ? `已撤回（协议 v${records[0].versionCode}）` : '未签署';
      return;
    }
    this.privacyGranted = true;
    if (agreed.signingTimestamp > 0) {
      const d: Date = new Date(agreed.signingTimestamp);
      const day: string = `${d.getFullYear()}-${this.pad(d.getMonth() + 1)}-${this.pad(d.getDate())}`;
      this.privacyState = `已同意 · 协议版本 ${agreed.versionCode} · ${day}`;
    } else {
      this.privacyState = `已同意 · 协议版本 ${agreed.versionCode}`;
    }
  }

  private pad(v: number): string {
    return v < 10 ? `0${v}` : `${v}`;
  }

  /** 状态色：已签署用品牌色，未接入/不支持用次要色，撤回用警示色。 */
  private statusColor(): Resource {
    if (this.privacyGranted) {
      return $r('app.color.qj_brand');
    }
    if (!this.privacySubscribed) {
      return $r('app.color.app_text_tertiary');
    }
    return $r('app.color.app_text_secondary');
  }

  /** ① 同意：拉起系统标准隐私弹窗，回来后重查状态（用户可能点了取消）。 */
  private async doRequestConsent(): Promise<void> {
    if (this.privacyBusy) {
      return;
    }
    this.privacyBusy = true;
    const result: StoreCapabilityResult = await AppGalleryHelper.getInstance().requestPrivacyConsent();
    this.privacyBusy = false;
    this.refreshPrivacyState();
    if (result === StoreCapabilityResult.NOT_SUPPORTED) {
      AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM, '无法拉起隐私弹窗',
        '本应用未接入应用市场隐私托管服务（错误码 1006700003），或当前设备不支持该能力。\n\n' +
          '接入方式：在 AGC「应用信息 → 隐私政策」提交政策并等待审核通过，托管生效后本按钮即可拉起系统标准弹窗。',
        (): void => {
        }, '我知道了');
      return;
    }
    if (result === StoreCapabilityResult.UNKNOWN) {
      AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM, '请求失败',
        '隐私弹窗调用异常，请稍后重试或检查网络。', (): void => {
        }, '我知道了');
    }
  }

  /** ② 查看在线版：必须显式拉浏览器（AppGallery 域名会被应用市场接管，落到市场首页）。 */
  private async openOnline(): Promise<void> {
    const url: string = this.onlineUrl();
    if (url.length === 0) {
      return;
    }
    const opened: boolean = await MarketHelper.getInstance().openInBrowser(url);
    if (!opened) {
      AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM, '无法打开浏览器',
        `请手动在浏览器中访问：\n${url}`, (): void => {
        }, '我知道了');
    }
  }

  /** ③ 撤回：二次确认后调 disableService，再重查状态。 */
  private doRevoke(): void {
    if (this.privacyBusy) {
      return;
    }
    AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM, '撤销隐私授权',
      '撤销后，检查更新、应用内评分等「上架后能力」会随之不可用，直到你重新同意隐私政策。\n\n确定撤销吗？',
      (): void => {
        this.revokeConfirmed();
      }, '确定撤销');
  }

  private async revokeConfirmed(): Promise<void> {
    this.privacyBusy = true;
    const result: StoreCapabilityResult = await Promise.resolve(
      AppGalleryHelper.getInstance().revokePrivacyConsent());
    this.privacyBusy = false;
    this.refreshPrivacyState();
    AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM, '撤销授权',
      result === StoreCapabilityResult.OK
        ? '已提交撤销。系统侧记录更新可能需要几秒，可点「刷新状态」确认。'
        : '撤销未完成（本应用未接入隐私托管或系统不支持），当前状态未改变。',
      (): void => {
      }, '我知道了');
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

  /**
   * 「查询隐私链接」诊断弹窗（对应官方示例第 9 项）。
   *
   * 直接展示 `getAppPrivacyMgmtInfo()` 的真实返回，排查"为什么在线版打不开/为什么
   * 没有签署记录"时比看日志快。
   */
  private showLinkDiagnostics(): void {
    const snapshot: StorePrivacyLinkSnapshot = AppGalleryHelper.getInstance().getPrivacyLinkSnapshot();
    const lines: string[] = [];
    lines.push(`系统能力：${snapshot.supported ? '可用' : '不可用（设备形态不支持或未连接市场服务）'}`);
    lines.push(`链接条数：${snapshot.links.length}`);
    if (snapshot.errorCode !== 0) {
      lines.push(`错误码：${snapshot.errorCode}`);
      if (snapshot.errorCode === 1006700003) {
        lines.push('含义：本应用未接入应用市场隐私托管服务，AGC 侧没有可查询的协议链接。');
        lines.push('此时「查看在线版」使用内置托管地址兜底：');
        lines.push(this.onlineUrl());
      }
    }
    for (const link of snapshot.links) {
      const label: string = link.kind === StorePrivacyKind.USER_AGREEMENT ? '用户协议' : '隐私声明';
      lines.push(`· ${label}：${link.url}`);
    }
    if (snapshot.errorCode === 0 && snapshot.links.length === 0) {
      lines.push('说明：接口可调用但未返回任何链接，同样会回退内置地址。');
    }
    const sig: SelfSignature = SelfSignatureReader.read();
    lines.push('———');
    lines.push(`签名类型：${sig.debugSignature ? '调试签名（debug）' : '正式签名'}`);
    lines.push(`分发类型：${sig.distributionType}`);
    if (sig.fingerprintColon.length > 0) {
      lines.push(`证书指纹（SHA-256）：${sig.fingerprintColon}`);
      lines.push('请与 AGC「应用信息 → 签名证书指纹」比对；不一致就会查不到托管数据。');
    }
    AppDialog.open(this.getUIContext(), DialogSemantic.CONFIRM,
      '隐私链接信息', lines.join('\n'), (): void => {
      }, '我知道了');
  }

  /** 状态卡片：图标 + 「隐私政策状态」+ 具体状态。 */
  @Builder
  statusCard() {
    Row({ space: AppSpacing.SM }) {
      SymbolGlyph(this.privacyGranted ? $r('sys.symbol.checkmark_circle') : $r('sys.symbol.exclamationmark_circle'))
        .fontSize(22)
        .fontColor([this.statusColor()])
      Column({ space: 2 }) {
        Text($r('app.string.settings_privacy_state_title'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')
        Text(this.privacyState)
          .fontSize(AppFontSize.BODY)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor(this.statusColor())
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text($r('app.string.settings_privacy_query_link'))
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.qj_brand'))
        .onClick((): void => {
          this.showLinkDiagnostics();
        })
    }
    .width('100%')
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.MD)
    .backgroundColor($r('app.color.app_bg_card'))
    .alignItems(VerticalAlign.Center)
  }

  /** 隐私政策：状态 + 2~3 个按钮，不再放离线全文。 */
  @Builder
  privacyPanel() {
    Column({ space: AppSpacing.MD }) {
      Text($r('app.string.settings_privacy_intro'))
        .fontSize(AppFontSize.BODY_SM)
        .fontColor($r('app.color.app_text_secondary'))
        .lineHeight(AppFontSize.BODY_SM * 1.6)
        .width('100%')

      this.statusCard()

      if (!this.privacySubscribed) {
        Text($r('app.string.settings_privacy_not_subscribed_tip'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .lineHeight(AppFontSize.CAPTION * 1.5)
          .width('100%')
          .padding(AppSpacing.SM)
          .borderRadius(AppRadius.SM)
          .backgroundColor($r('app.color.app_bg_page_deep'))
      }

      // ① 同意 / 重新确认（未接入托管时置灰）
      CommonButton({
        text: this.privacyGranted
          ? $r('app.string.settings_privacy_reconfirm')
          : $r('app.string.settings_privacy_agree'),
        variant: ButtonVariant.PRIMARY,
        disabled: this.privacyBusy || !this.privacySubscribed,
        onAction: (): void => {
          this.doRequestConsent();
        }
      })

      // ② 查看在线版（任何状态都可用）
      CommonButton({
        text: $r('app.string.settings_privacy_view_online'),
        variant: ButtonVariant.SECONDARY,
        disabled: this.privacyBusy,
        onAction: (): void => {
          this.openOnline();
        }
      })

      // ③ 撤销（仅已签署时出现）
      if (this.privacyGranted) {
        CommonButton({
          text: $r('app.string.settings_privacy_revoke'),
          variant: ButtonVariant.SECONDARY,
          disabled: this.privacyBusy,
          onAction: (): void => {
            this.doRevoke();
          }
        })
      }

      if (this.privacyGranted) {
        Text($r('app.string.settings_privacy_granted_tip'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .lineHeight(AppFontSize.CAPTION * 1.5)
          .width('100%')
      }
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  build() {
    if (this.kind === 'privacy') {
      Scroll() {
        Column() {
          this.privacyPanel()
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
        .padding({
          left: DesignToken.pagePadding(this.bp()),
          right: DesignToken.pagePadding(this.bp()),
          top: AppSpacing.MD,
          bottom: DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp)
        })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .backgroundColor($r('app.color.app_bg_page'))
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring)
    } else {
      // 用户协议 / SDK 清单：保留离线正文（变化频率低，且 SDK 清单需随依赖手改）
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
