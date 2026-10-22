import { webview } from '@kit.ArkWeb';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, Logger } from '@quizzyjoy/foundation';
import { MarketHelper } from '@quizzyjoy/platform';

const DOMAIN: string = '0x0001';
const TAG: string = 'HostedPrivacyDialog';

/**
 * 应用内「托管版隐私政策」弹窗（移植自 EasyMath `HostedPrivacyDialog`，v3.84）。
 *
 * 为什么不再把用户甩到浏览器：AGC 托管协议页本身是标准 H5，用 `Web` 组件在应用内加载，
 * 用户读完关掉就回到原地，链路不断。系统浏览器只作为加载失败时的**第二条退路**。
 *
 * 三层收口，保证"点了永远有反馈"：
 * 1. 加载中转圈；
 * 2. 主文档加载失败 → 失败态 + 「重试」+「用浏览器打开」（子资源失败不算失败）；
 * 3. 浏览器兜底再失败，只记日志，不崩。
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

  @State loading: boolean = true;
  @State failed: boolean = false;

  private webController: webview.WebviewController = new webview.WebviewController();

  aboutToAppear(): void {
    if (this.url.length === 0) {
      this.loading = false;
      this.failed = true;
    }
  }

  /** 重试：让 Web 自己重新加载当前地址，避免整棵组件树重建。 */
  private retry(): void {
    this.failed = false;
    this.loading = true;
    try {
      this.webController.loadUrl(this.url);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, `retry loadUrl failed: ${e.code}`);
      this.loading = false;
      this.failed = true;
    }
  }

  /** 浏览器兜底：显式拉浏览器组件（AppGallery 域名会被应用市场接管）。 */
  private async openInBrowser(): Promise<void> {
    if (this.url.length === 0) {
      return;
    }
    const opened: boolean = await MarketHelper.getInstance().openInBrowser(this.url);
    if (!opened) {
      Logger.warn(DOMAIN, TAG, 'openInBrowser failed');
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
          .height(36)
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
            })
            .onErrorReceive((event: OnErrorReceiveEvent): void => {
              // 只把主文档失败当失败；子资源（图片/样式）失败不整页报错
              if (event.request.isMainFrame()) {
                Logger.warn(DOMAIN, TAG, `web load failed: ${event.error.getErrorCode()}`);
                this.loading = false;
                this.failed = true;
              }
            })
        }

        if (this.loading && !this.failed) {
          Column({ space: AppSpacing.SM }) {
            LoadingProgress()
              .width(36)
              .height(36)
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
                .height(36)
                .layoutWeight(1)
                .backgroundColor($r('app.color.app_bg_card'))
                .fontColor($r('app.color.app_text_primary'))
                .borderRadius(AppRadius.FULL)
                .onClick((): void => {
                  this.retry();
                })
              Button(this.browserText)
                .fontSize(AppFontSize.BODY_SM)
                .height(36)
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
    .backgroundColor($r('app.color.app_bg_page'))
    .borderRadius(AppRadius.XL)
    .clip(true)
  }
}
