import { webview } from '@kit.ArkWeb';
import { BusinessError } from '@kit.BasicServicesKit';
import { CommonToast } from '@easystart/app-component';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, Logger } from '@quizzyjoy/foundation';
import { MarketHelper } from '@quizzyjoy/platform';

const DOMAIN: string = '0x0001';
const TAG: string = 'HostedPrivacyDialog';

/**
 * 应用内「托管版隐私政策」弹窗（移植自 EasyMath `HostedPrivacyDialog`，v3.85）。
 *
 * 为什么不再把用户甩到浏览器：AGC 托管协议页本身是标准 H5，用 `Web` 组件在应用内加载，
 * 用户读完关掉就回到原地，链路不断。系统浏览器只作为加载失败时的**第二条退路**。
 *
 * 四层收口，保证"点了永远有反馈"（v3.85 在 EasyMath 三层基础上补第 4 层）：
 * 1. 加载中转圈；
 * 2. 主文档加载失败 → 失败态 + 「重试」+「用浏览器打开」（子资源失败不算失败）；
 * 3. **失败同时弹一次 Toast**：失败态是页面内的，用户可能没注意到，Toast 补一层即时提示；
 * 4. 浏览器兜底再失败 → 弹 Toast 说明打不开（不再只记日志）。
 *
 * 实现约束（与 EasyMath 一致）：
 * - 本组件是 `@CustomDialog`，调用侧必须持有 `CustomDialogController`；
 * - 关闭走**显式回调** `onClose`：真机实测 `@CustomDialog` 的 controller 自动注入在该场景拿不到实例。
 */
@CustomDialog
export struct HostedPrivacyDialog {
  /** 由 `CustomDialogController` 注入（兜底用）。 */
  controller?: CustomDialogController;
  /** 关闭回调（调用侧传 `() => controller.close()`）。 */
  onClose?: () => void;
  /** 托管协议地址（空串直接进失败态，不白屏）。 */
  url: string = '';
  title: string = '';
  closeText: string = '';
  loadingText: string = '';
  failText: string = '';
  retryText: string = '';
  browserText: string = '';
  /** 主文档加载失败时的 Toast 文案（空串则不弹）。 */
  loadFailToast: string = '';
  /** 浏览器兜底失败的 Toast 文案（空串则不弹）。 */
  browserFailToast: string = '';

  @State loading: boolean = true;
  @State failed: boolean = false;
  /** 同一次打开只提示一次加载失败，避免重连抖动把 Toast 刷屏。 */
  private failToastShown: boolean = false;

  private webController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    if (this.url.length === 0) {
      this.loading = false;
      this.failed = true;
      this.notifyFail();
    }
  }

  /** 主文档失败：切失败态并弹一次 Toast（只弹一次）。 */
  private notifyFail(): void {
    if (this.failToastShown || this.loadFailToast.length === 0) {
      return;
    }
    this.failToastShown = true;
    CommonToast.warn(this.loadFailToast);
  }

  /** 重试：让 Web 自己重新加载当前地址，避免整棵组件树重建。 */
  private retry(): void {
    this.failed = false;
    this.loading = true;
    this.failToastShown = false;
    try {
      this.webController.loadUrl(this.url);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, `retry loadUrl failed: ${e.code}`);
      this.loading = false;
      this.failed = true;
      this.notifyFail();
    }
  }

  /** 浏览器兜底：显式拉浏览器组件（AppGallery 域名会被应用市场接管）；失败弹 Toast。 */
  private async openInBrowser(): Promise<void> {
    if (this.url.length === 0) {
      return;
    }
    const opened: boolean = await MarketHelper.getInstance().openInBrowser(this.url);
    if (!opened) {
      Logger.warn(DOMAIN, TAG, 'openInBrowser failed');
      if (this.browserFailToast.length > 0) {
        CommonToast.warn(this.browserFailToast);
      }
    }
  }

  private close(): void {
    if (this.onClose !== undefined) {
      this.onClose();
      return;
    }
    if (this.controller !== undefined) {
      this.controller.close();
    }
  }

  build() {
    Column() {
      Row({ space: AppSpacing.SM }) {
        Text(this.title)
          .fontSize(AppFontSize.TITLE_SM)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor($r('app.color.app_text_primary'))
          .layoutWeight(1)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Button(this.closeText)
          .type(ButtonType.Normal)
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.qj_brand'))
          .backgroundColor(Color.Transparent)
          .height(40)
          .padding({ left: AppSpacing.MD, right: AppSpacing.MD })
          .onClick((): void => {
            this.close();
          })
      }
      .width('100%')
      .padding(AppSpacing.MD)

      Divider()
        .color($r('app.color.app_divider'))

      Stack() {
        if (!this.failed) {
          Web({ src: this.url, controller: this.webController })
            .width('100%')
            .height('100%')
            .onPageBegin((): void => {
              this.loading = true;
            })
            .onPageEnd((): void => {
              this.loading = false;
              this.failToastShown = false;
            })
            .onErrorReceive((event: OnErrorReceiveEvent): void => {
              // 只把主文档失败当失败；子资源（图片/样式）失败不整页报错
              if (event.request.isMainFrame()) {
                Logger.warn(DOMAIN, TAG, `web load failed: ${event.error.getErrorCode()}`);
                this.loading = false;
                this.failed = true;
                this.notifyFail();
              }
            })
        }

        if (this.loading && !this.failed) {
          Column({ space: AppSpacing.SM }) {
            LoadingProgress()
              .width(36)
              .height(40)
              .color($r('app.color.qj_brand'))
            Text(this.loadingText)
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_secondary'))
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.app_bg_page'))
        }

        if (this.failed) {
          Column({ space: AppSpacing.MD }) {
            SymbolGlyph($r('sys.symbol.exclamationmark_circle'))
              .fontSize(40)
              .fontColor([$r('app.color.app_text_tertiary')])
            Text(this.failText)
              .fontSize(AppFontSize.BODY_SM)
              .fontColor($r('app.color.app_text_secondary'))
              .textAlign(TextAlign.Center)
            Row({ space: AppSpacing.SM }) {
              Button(this.retryText)
                .fontSize(AppFontSize.BODY_SM)
                .height(40)
                .layoutWeight(1)
                .backgroundColor($r('app.color.app_bg_card'))
                .fontColor($r('app.color.app_text_primary'))
                .borderRadius(AppRadius.FULL)
                .onClick((): void => {
                  this.retry();
                })
              Button(this.browserText)
                .fontSize(AppFontSize.BODY_SM)
                .height(40)
                .layoutWeight(1)
                .backgroundColor($r('app.color.qj_brand'))
                .fontColor($r('app.color.app_text_on_brand'))
                .borderRadius(AppRadius.FULL)
                .onClick((): void => {
                  this.openInBrowser();
                })
            }
            .width('100%')
            .padding({ left: AppSpacing.LG, right: AppSpacing.LG })
          }
          .width('100%')
          .height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor($r('app.color.app_bg_page'))
        }
      }
      .width('100%')
      .layoutWeight(1)
    }
    .width('92%')
    .height('82%')
    // 平板/折叠展开时限宽、短窗口下限高，避免正文行宽过长或按钮被系统栏压住（B04-UI-004）
    .constraintSize({ maxWidth: 720, maxHeight: '86%' })
    .backgroundColor($r('app.color.app_bg_page'))
    .borderRadius(AppRadius.XL)
    .clip(true)
  }
}
