import { ArcList, ArcListItem, LengthMetrics } from '@kit.ArkUI';
import { util } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';
import { WearMetrics, WEAR_PRIVACY_URL } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';
import { WearArcAction } from './WearArcAction';
import { wearPrivacyState, WearPrivacyState } from './WearPrivacyState';

const DOMAIN: string = 'wear';
const TAG: string = 'WearPrivacyPage';
const RAWFILE_PRIVACY: string = 'policy_privacy.txt';

/**
 * 手表端隐私页（两部分，同文件两个 struct）。
 *
 * 1. `WearPrivacyAgreeView` —— **首装同意页**：一句摘要 + 要点 + 「查看全文」+ 「在线版二维码」+
 *    底部弧钮「同意」。未同意不放开宫格（见 `WearableIndex`）。
 * 2. `WearPrivacyPolicyPage` —— **离线全文**：读 rawfile `policy_privacy.txt`（内容取自 AGC 托管
 *    在线版的完整正文），ArcList 分段渲染。
 *
 * 合规依据：AGC 审核要求应用在首次使用前向用户展示隐私说明并取得同意；
 * 手表屏小，不能照搬手机的整页长文，所以拆成「同意页（摘要）」+「全文页（滚动）」两级。
 */
@ComponentV2
export struct WearPrivacyAgreeView {
  /** 同意后回调（入口页放开宫格）。 */
  @Param onAgree: () => void = (): void => {
  };
  /** 查看全文。 */
  @Param onOpenFull: () => void = (): void => {
  };
  /** 查看在线版二维码。 */
  @Param onOpenQr: () => void = (): void => {
  };

  /** 不同意：直接退出应用（与设置页退出同一条路径）。 */
  private decline(): void {
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      return;
    }
    WearableHaptics.fire(WearHapticSemantic.WARN);
    context.terminateSelf().catch((err: BusinessError): void => {
      Logger.warn(DOMAIN, TAG, 'decline terminate failed: ' + err.code);
    });
  }

  private accept(): void {
    wearPrivacyState.accept();
    WearableHaptics.fire(WearHapticSemantic.ACHIEVE);
    this.onAgree();
  }

  build() {
    // 用 Column 三段式而不是 Stack：ArcButton（TOP/BOTTOM_EDGE）在 Column 里按流式布局贴边，
    // 放 Stack 里会浮在容器中间盖住正文（EasyTools 同款布局）。
    Column() {
      // 顶部：拒绝
      WearArcAction({
        label: '不同意',
        edge: 0,
        emphasized: false,
        onTap: (): void => {
          this.decline();
        }
      })

      // 中部：摘要 + 入口（独占剩余高度）
      Column({ space: 10 }) {
        Text('隐私说明')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.app_text_primary'))

        Text('本应用不收集、不上传你的个人信息，仅在本机保存主题、语言等偏好设置。')
          .fontSize(WearMetrics.LABEL_SIZE)
          .fontColor($r('app.color.app_text_secondary'))
          .textAlign(TextAlign.Center)
          .maxLines(5)

        Row({ space: 12 }) {
          Text('查看全文')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontColor($r('app.color.qj_brand'))
            .onClick((): void => {
              WearableHaptics.fire(WearHapticSemantic.BEAT);
              this.onOpenFull();
            })
          Text('在线版')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontColor($r('app.color.qj_brand'))
            .onClick((): void => {
              WearableHaptics.fire(WearHapticSemantic.BEAT);
              this.onOpenQr();
            })
        }
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 24, right: 24 })
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      // 底部：同意
      WearArcAction({
        label: '同意并继续',
        edge: 1,
        emphasized: true,
        onTap: (): void => {
          this.accept();
        }
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }
}

@ComponentV2
export struct WearPrivacyPolicyPage {
  /** 返回（由页壳统一处理时可不传）。 */
  @Param onBack: () => void = (): void => {
  };

  @Local lines: string[] = [];
  @Local loadFailed: boolean = false;

  aboutToAppear(): void {
    this.load();
  }

  private async load(): Promise<void> {
    try {
      const context: common.UIAbilityContext =
        this.getUIContext().getHostContext() as common.UIAbilityContext;
      const bytes: Uint8Array = await context.resourceManager.getRawFileContent(RAWFILE_PRIVACY);
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
      const text: string = decoder.decodeToString(bytes);
      const parts: string[] = text.split(/\r?\n/);
      this.lines = parts.filter((line: string): boolean => line.trim().length > 0);
      Logger.info(DOMAIN, TAG, 'policy loaded lines=' + this.lines.length);
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'load policy failed: ' + error.code);
      this.loadFailed = true;
    }
  }

  /** 标题行（数字开头或章名）用粗一号字，正文用脚注级。 */
  private isHeading(line: string): boolean {
    return /^\d+(\.\d+)?\s/.test(line) || line.startsWith('关于') || line.startsWith('隐私政策') ||
      line.startsWith('----');
  }

  build() {
    Column() {
      Row({ space: 8 }) {
        Text('隐私政策')
          .fontSize(WearMetrics.TITLE_SIZE)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.app_text_primary'))
          .layoutWeight(1)
        Text('在线版为准')
          .fontSize(WearMetrics.FOOTNOTE_SIZE)
          .fontColor($r('app.color.app_text_tertiary'))
      }
      .width('100%')
      .padding({ left: WearMetrics.PAGE_PAD_H, right: WearMetrics.PAGE_PAD_H, top: 6 })

      ArcList() {
        ForEach(this.lines, (line: string, index: number) => {
          ArcListItem() {
            Text(this.loadFailed ? '离线副本缺失，请查看在线版：' + WEAR_PRIVACY_URL : line)
              .fontSize(this.isHeading(line) ? WearMetrics.LABEL_SIZE : WearMetrics.FOOTNOTE_SIZE)
              .fontWeight(this.isHeading(line) ? FontWeight.Medium : FontWeight.Normal)
              .fontColor(this.isHeading(line) ? $r('app.color.app_text_primary') :
                $r('app.color.app_text_secondary'))
              .width('100%')
              .padding({ left: 14, right: 14, top: 3, bottom: 3 })
          }
        }, (line: string, index: number): string => index.toString() + '-' + line.slice(0, 8))
      }
      .width('100%')
      .layoutWeight(1)
      .borderRadius('100%')
    .padding({ left: 26, right: 26 })
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      .scrollBar(BarState.Off)
      .space(LengthMetrics.vp(2))
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
