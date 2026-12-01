import { bundleManager, common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { LengthMetrics, window } from '@kit.ArkUI';
import { ArcList, ArcListItem, ArcScrollBar } from '@kit.ArkUI';
import { Logger } from '@quizzyjoy/foundation';
import { AppColorMode, ColorModeManager, PreferencesStore } from '@quizzyjoy/platform';
import { WearMetrics } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';

const DOMAIN: string = 'wear';
const TAG: string = 'WearSettingsPage';
/** 退出卡片：warning 10% 底 + 24% 描边（红系半透明在深浅色下都可读，不走资源令牌）。 */
const DANGER_BG: string = '#1AFF3B30';
const DANGER_BORDER: string = '#3DFF3B30';
/** 手表端独立偏好键（避免与手机端设置互相干扰）。 */
const KEY_HAPTIC: string = 'wear_haptic_enabled';
const KEY_KEEP_ON: string = 'wear_keep_screen_on';
/** 与 PreferenceKeys.DISPLAY_COLOR_MODE 同值（手表端不引 app-preferences 模块以保持依赖瘦身）。 */
const KEY_COLOR_MODE: string = 'settings.display_color_mode';
/** 卡片固定宽度（对齐 EasyTools 的 414px：466 屏两侧各留 ~26vp）。 */
const CARD_W: string = '414px';

/**
 * 手表端设置页（首页壳的第 0 子页）—— 逐项对齐 EasyTools `WearSettingsWearView`。
 *
 * 对齐清单（左边 EasyTools 原值 → 右边本页）：
 * - 标题三行：`设置`(17 Bold) / `app_logo`(28² r7) / `趣开发`(11 secondary)，Column space 2；
 * - 节标题 `sectionItem`：Row space 8 + Divider(strokeWidth 1, width 26) + Text(11 Medium)，
 *   整行高 22；
 * - 卡片 `cardSurface`：**width 414px**、高 44、圆角 22、1px `app_fill_subtle` 描边、左右 padding 12；
 * - 触感行：waveform(16) + 标签(LABEL) + 「试震」胶囊(11, 高 24, r12, 左右 9, 右 margin 8) + Toggle；
 * - 常亮行：sun_max(16) + 标签 + Toggle；
 * - 外观行：moon(16, 右 margin 2) + 两等分 chips（11 字号 / 高 26 / r13 / layoutWeight 1，
 *   未选中填充 `app_fill_subtle`、选中填充品牌色）；
 * - 关于：隐私政策用 `info_circle`(BRAND_HIGHLIGHT) + 文本 + `›`(16)；版本单独一行居中；
 * - 退出应用：414px 宽 + warning 底/描边 + `xmark_circle` + warning 文字，**居中**；
 * - ArcList：`borderRadius('100%')` + `space(8)` + 表冠 + focus + `scrollBar Off`，
 *   头尾各留缓冲 item、`initialIndex: 2`。
 *
 * 深浅色默认 **浅色**（用户 2026-11-30 裁定）；切换写 `PreferenceKeys.DISPLAY_COLOR_MODE` 落盘。
 */
@ComponentV2
export struct WearSettingsPage {
  /** 跳到末页二维码（壳注入）。 */
  @Param onOpenQr: () => void = (): void => {
  };
  /** 打开隐私政策页（壳注入）。 */
  @Param onOpenPolicy: () => void = (): void => {
  };

  @Local hapticOn: boolean = true;
  @Local keepOn: boolean = false;
  @Local colorMode: number = AppColorMode.LIGHT;
  @Local versionName: string = '';
  private arcScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.versionName = WearSettingsPage.readVersion();
    this.hapticOn = WearableHaptics.isEnabled();
    this.keepOn = PreferencesStore.getBoolSync(KEY_KEEP_ON, false);
    // 默认浅色：只有用户显式选过深色时才恢复深色（旧值 SYSTEM 也归到浅色）
    const restored: AppColorMode = ColorModeManager.getInstance().appMode;
    this.colorMode = restored === AppColorMode.DARK ? AppColorMode.DARK : AppColorMode.LIGHT;
  }

  private static readVersion(): string {
    try {
      const info: bundleManager.BundleInfo = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      return info.versionName;
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'read version failed: ' + error.code);
      return '';
    }
  }

  private toggleHaptic(on: boolean): void {
    this.hapticOn = on;
    WearableHaptics.setEnabled(on);
    PreferencesStore.putSync(KEY_HAPTIC, on);
    if (on) {
      WearableHaptics.fire(WearHapticSemantic.BEAT);
    }
  }

  private toggleKeepScreenOn(on: boolean): void {
    this.keepOn = on;
    PreferencesStore.putSync(KEY_KEEP_ON, on);
    WearableHaptics.fire(WearHapticSemantic.BEAT);
    const context = this.getUIContext().getHostContext();
    if (context === undefined) {
      return;
    }
    window.getLastWindow(context).then((win: window.Window): void => {
      win.setWindowKeepScreenOn(on).catch((err: BusinessError): void => {
        Logger.warn(DOMAIN, TAG, 'keep screen on failed: ' + err.code);
      });
    }).catch((err: BusinessError): void => {
      Logger.warn(DOMAIN, TAG, 'getLastWindow failed: ' + err.code);
    });
  }

  /** 切深浅色：立刻生效 + 写应用级偏好键（下次启动即恢复）。 */
  private setColorMode(mode: AppColorMode): void {
    this.colorMode = mode;
    ColorModeManager.getInstance().setMode(mode);
    PreferencesStore.putSync(KEY_COLOR_MODE, mode);
    WearableHaptics.fire(WearHapticSemantic.BEAT);
  }

  private exitApp(): void {
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      Logger.warn(DOMAIN, TAG, 'no context to terminate');
      return;
    }
    WearableHaptics.fire(WearHapticSemantic.WARN);
    context.terminateSelf().catch((err: BusinessError): void => {
      Logger.warn(DOMAIN, TAG, 'terminateSelf failed: ' + err.code);
    });
  }

  /** 卡片统一外观（对齐 EasyTools 的 cardSurface）。 */
  @Styles
  cardSurface() {
    .width(CARD_W)
    .height(WearMetrics.CARD_H)
    .borderRadius(WearMetrics.CARD_RADIUS)
    .backgroundColor($r('app.color.app_bg_card'))
    .border({ width: 1, color: $r('app.color.app_fill_subtle') })
    .padding({ left: 12, right: 12 })
  }

  /** 节标题：两侧细分隔线 + 居中灰字。 */
  @Builder
  sectionItem(text: string) {
    ArcListItem() {
      Row({ space: 8 }) {
        Divider().strokeWidth(1).color($r('app.color.app_fill_subtle')).width(26)
        Text(text)
          .fontSize(WearMetrics.FOOTNOTE_SIZE)
          .fontColor($r('app.color.app_text_tertiary'))
          .fontWeight(FontWeight.Medium)
        Divider().strokeWidth(1).color($r('app.color.app_fill_subtle')).width(26)
      }
      .justifyContent(FlexAlign.Center)
      .width('100%')
    }
    .height(22)
  }

  /** 深浅色两态胶囊：两等分、选中填充品牌色。 */
  @Builder
  modeChip(mode: number, label: string) {
    Text(label)
      .fontSize(WearMetrics.FOOTNOTE_SIZE)
      .fontColor(this.colorMode === mode ? $r('app.color.app_text_on_brand') : $r('app.color.app_text_secondary'))
      .backgroundColor(this.colorMode === mode ? $r('app.color.qj_brand') : $r('app.color.app_fill_subtle'))
      .height(26)
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .borderRadius(13)
      .onClick((): void => {
        this.setColorMode(mode as AppColorMode);
      })
  }

  build() {
    Stack() {
      ArcList({ scroller: this.arcScroller, initialIndex: 2 }) {
        // 顶部缓冲：让标题能滚到弧顶
        ArcListItem() {
          Column().height(10)
        }

        // ── 标题：三行纵向（设置 / logo / 趣开发）
        ArcListItem() {
          Column({ space: 2 }) {
            Text('设置')
              .fontSize(17)
              .fontColor($r('app.color.app_text_primary'))
              .fontWeight(FontWeight.Bold)
            Image($r('app.media.app_logo'))
              .width(28)
              .height(28)
              .borderRadius(7)
            Text('趣开发')
              .fontSize(WearMetrics.FOOTNOTE_SIZE)
              .fontColor($r('app.color.app_text_secondary'))
          }
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .width('100%')
        }

        // ── 通用（触感 / 常亮）
        this.sectionItem('通用')

        ArcListItem() {
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.waveform'))
              .fontSize(16)
              .fontColor([$r('app.color.app_text_secondary')])
            Text('触感反馈')
              .fontSize(WearMetrics.LABEL_SIZE)
              .fontColor($r('app.color.app_text_primary'))
              .layoutWeight(1)
            Text('试震')
              .fontSize(WearMetrics.FOOTNOTE_SIZE)
              .fontColor($r('app.color.qj_brand'))
              .height(24)
              .padding({ left: 9, right: 9 })
              .borderRadius(12)
              .backgroundColor($r('app.color.app_fill_subtle'))
              .textAlign(TextAlign.Center)
              .margin({ right: 8 })
              .onClick((): void => {
                WearableHaptics.playDemo();
              })
            Toggle({ type: ToggleType.Switch, isOn: this.hapticOn })
              .selectedColor($r('app.color.qj_brand'))
              .onChange((isOn: boolean): void => {
                this.toggleHaptic(isOn);
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .cardSurface()

        ArcListItem() {
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.sun_max'))
              .fontSize(16)
              .fontColor([$r('app.color.app_text_secondary')])
            Text('屏幕常亮')
              .fontSize(WearMetrics.LABEL_SIZE)
              .fontColor($r('app.color.app_text_primary'))
              .layoutWeight(1)
            Toggle({ type: ToggleType.Switch, isOn: this.keepOn })
              .selectedColor($r('app.color.qj_brand'))
              .onChange((isOn: boolean): void => {
                this.toggleKeepScreenOn(isOn);
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .cardSurface()

        // ── 外观：深浅色两态
        this.sectionItem('外观')

        ArcListItem() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.moon'))
              .fontSize(16)
              .fontColor([$r('app.color.app_text_secondary')])
              .margin({ right: 2 })
            this.modeChip(AppColorMode.LIGHT, '浅色')
            this.modeChip(AppColorMode.DARK, '深色')
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .cardSurface()

        // ── 关于（手机端 / 隐私政策 / 版本）
        this.sectionItem('关于')

        ArcListItem() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.square_grid_2x2'))
              .fontSize(16)
              .fontColor([$r('app.color.qj_brand')])
              .margin({ right: 2 })
            Text('手机端')
              .fontSize(WearMetrics.LABEL_SIZE)
              .fontColor($r('app.color.app_text_primary'))
            Blank()
            Text('›')
              .fontSize(16)
              .fontColor($r('app.color.app_text_secondary'))
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .onClick((): void => {
            WearableHaptics.fire(WearHapticSemantic.BEAT);
            this.onOpenQr();
          })
        }
        .cardSurface()

        ArcListItem() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.doc_text'))
              .fontSize(16)
              .fontColor([$r('app.color.qj_brand')])
              .margin({ right: 2 })
            Text('隐私政策')
              .fontSize(WearMetrics.LABEL_SIZE)
              .fontColor($r('app.color.app_text_primary'))
            Blank()
            Text('›')
              .fontSize(16)
              .fontColor($r('app.color.app_text_secondary'))
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .onClick((): void => {
            WearableHaptics.fire(WearHapticSemantic.BEAT);
            this.onOpenPolicy();
          })
        }
        .cardSurface()

        ArcListItem() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.info_circle'))
              .fontSize(16)
              .fontColor([$r('app.color.app_text_secondary')])
            Text('版本')
              .fontSize(WearMetrics.FOOTNOTE_SIZE)
              .fontColor($r('app.color.app_text_secondary'))
            Text(this.versionName)
              .fontSize(WearMetrics.FOOTNOTE_SIZE)
              .fontColor($r('app.color.app_text_primary'))
          }
          .justifyContent(FlexAlign.Center)
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
        .cardSurface()

        // ── 退出应用（危险动作：warning 底 + warning 文字）
        ArcListItem() {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.xmark_circle'))
              .fontSize(16)
              .fontColor([$r('app.color.app_warning')])
            Text('退出应用')
              .fontSize(WearMetrics.LABEL_SIZE)
              .fontColor($r('app.color.app_warning'))
          }
          .justifyContent(FlexAlign.Center)
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .onClick((): void => {
            this.exitApp();
          })
        }
        .width(CARD_W)
        .height(WearMetrics.CARD_H)
        .borderRadius(WearMetrics.CARD_RADIUS)
        .backgroundColor(DANGER_BG)
        .border({ width: 1, color: DANGER_BORDER })
        .padding({ left: 12, right: 12 })

        // 底部缓冲
        ArcListItem() {
          Column().height(12)
        }
      }
      .width('100%')
      .height('100%')
      // 对齐 EasyTools：整条列表裁成圆形 + 项间距 8 + 表冠滚动 + 可视焦点
      .borderRadius('100%')
      .backgroundColor($r('app.color.app_bg_page'))
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      .space(LengthMetrics.vp(8))
      .focusable(true)
      .focusOnTouch(true)
      .scrollBar(BarState.Off)

      ArcScrollBar({ scroller: this.arcScroller, state: BarState.Auto })
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Start)
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
