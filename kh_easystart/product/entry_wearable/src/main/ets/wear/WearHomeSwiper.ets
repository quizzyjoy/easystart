import { ArcDirection, ArcDotIndicator, ArcSwiper, ArcSwiperController } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';
import { WearExitConfig } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';
import { WearQrPage } from './WearQrPage';
import { WearSettingsPage } from './WearSettingsPage';
import { WearDevicePage } from './WearDevicePage';
import { WearSensorPage } from './WearSensorPage';
import { WearAdaptivePage } from './WearAdaptivePage';
import { WearPerfPage } from './WearPerfPage';
import { WearHapticPage } from './WearHapticPage';

const DOMAIN: string = 'wear';
const TAG: string = 'WearHomeSwiper';

/**
 * 页序（绝对索引）。`-1 设置页` 只能靠页序表达 —— ArcSwiper 的 index 传负值会被当成 0。
 */
const PAGE_SETTINGS: number = 0;
const PAGE_DEVICE: number = 1;
const PAGE_SENSOR: number = 2;
const PAGE_ADAPTIVE: number = 3;
const PAGE_PERF: number = 4;
const PAGE_HAPTIC: number = 5;
const PAGE_QR: number = 6;
/** 初始落点：首页第一页（设备信息）。 */
const INITIAL_PAGE: number = PAGE_DEVICE;
/** 指示器自动隐藏延时（ms）。 */
const INDICATOR_HIDE_MS: number = 1500;
const INDICATOR_SELECTED: number = 0xFF0A59F7;
const INDICATOR_NORMAL: number = 0x66FFFFFF;

/**
 * 手表端首页壳（对齐 EasyTools `WearableHomeSwiper` / EasyRandom 圆屏骨架）。
 *
 * 页序：`设置页 · 环境与能力 · 一多与关于 · 二维码`
 * —— 设置页排第 0 子页、首页后移、初始 `index(1)`，于是"首页往右滑 = 进设置页"自然成立。
 *
 * **仅圆屏**（用户 2026-11-30 裁定：真机只有圆屏，方屏分支已移除）。
 * 圆屏三件套：ArcSwiper + 每页 `borderRadius(w/2).clip(true)` + ArcDotIndicator
 * （6 点钟方向、遮罩透明、1.5s 自动隐藏）。
 *
 * 右滑退出：挂在**最左页（设置页）**上 —— 与"最左页再往右滑 = 退出"同构，
 * 且不与"首页右滑进设置页"冲突。阈值 45vp / 速度 800 / 缩放除数 333，
 * 三态反馈：未达阈值橙底 + 旋转箭头，达阈值红底 + 圆圈，松手超阈值 terminateSelf()。
 */
@ComponentV2
export struct WearHomeSwiper {
  /** 屏宽（vp），用于圆裁切半径与宫格内边距。 */
  @Param screenWidthVp: number = 466;
  /** 打开隐私政策页（入口页负责路由）。 */
  @Param onOpenPolicy: () => void = (): void => {
  };

  @Local currentIndex: number = INITIAL_PAGE;
  @Local showIndicator: boolean = true;
  /** 右滑退出的当前位移（0 = 没有在右滑）。 */
  @Local exitOffset: number = 0;
  private hideTimer: number = 0;
  private arcController: ArcSwiperController = new ArcSwiperController();

  /**
   * 圆屏指示器：6 点钟方向 + 透明遮罩。
   * 遮罩这行是关键：ArcDotIndicator 默认用**黑色遮罩**做弧边渐隐，
   * 在浅色背景上会显示成一圈黑色阴影（EasyTools 用同款 maskColor 解决）。
   */
  private arcIndicator: ArcDotIndicator = new ArcDotIndicator()
    .arcDirection(ArcDirection.SIX_CLOCK_DIRECTION)
    .itemColor(INDICATOR_NORMAL)
    .selectedItemColor(INDICATOR_SELECTED)
    .maskColor(new LinearGradient([
      { color: '#00000000', offset: 0 },
      { color: '#00000000', offset: 1 }
    ]));

  aboutToAppear(): void {
    this.scheduleHide(INDICATOR_HIDE_MS);
  }

  aboutToDisappear(): void {
    if (this.hideTimer > 0) {
      clearTimeout(this.hideTimer);
    }
  }

  private scheduleHide(delay: number = INDICATOR_HIDE_MS): void {
    if (this.hideTimer > 0) {
      clearTimeout(this.hideTimer);
    }
    this.showIndicator = true;
    this.hideTimer = setTimeout((): void => {
      this.showIndicator = false;
    }, delay) as number;
  }

  /** 圆裁切半径：ArcSwiper 子页按屏宽一半裁成圆形。 */
  private circleRadius(): number {
    return Math.round(this.screenWidthVp / 2);
  }

  /** 翻页回调：记录索引 + 轻震 + 重新计时隐藏。 */
  private onPageChanged(index: number): void {
    if (index === this.currentIndex) {
      return;
    }
    this.currentIndex = index;
    this.exitOffset = 0;
    WearableHaptics.fire(WearHapticSemantic.BEAT);
    this.scheduleHide(1450);
  }

  /** 手势中：指示器即时显示 + 只在设置页采集右滑位移。 */
  private onGesture(index: number, offset: number): void {
    this.showIndicator = true;
    if (this.hideTimer > 0) {
      clearTimeout(this.hideTimer);
      this.hideTimer = 0;
    }
    if (index === PAGE_SETTINGS && offset > 0) {
      this.exitOffset = offset;
    } else {
      this.exitOffset = 0;
    }
  }

  /** 松手后判定是否退出应用。 */
  private maybeExit(index: number, targetIndex: number, offset: number, velocity: number): void {
    if (index !== PAGE_SETTINGS || targetIndex !== PAGE_SETTINGS) {
      return;
    }
    const overOffset: boolean = offset > WearExitConfig.OFFSET_THRESHOLD;
    const overVelocity: boolean = velocity > WearExitConfig.VELOCITY_THRESHOLD;
    if (!overOffset && !overVelocity) {
      return;
    }
    WearableHaptics.fire(WearHapticSemantic.WARN);
    const context: common.UIAbilityContext | undefined =
      this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (context === undefined) {
      Logger.warn(DOMAIN, TAG, 'no context to terminate');
      return;
    }
    Logger.info(DOMAIN, TAG, 'exit by right swipe');
    context.terminateSelf().catch((err: BusinessError): void => {
      Logger.warn(DOMAIN, TAG, 'terminateSelf failed: ' + err.code);
    });
  }

  /** 未退出：回弹位移。 */
  private resetExitOffset(): void {
    if (this.exitOffset > 0) {
      animateTo({ duration: 200, curve: Curve.EaseOut }, (): void => {
        this.exitOffset = 0;
      });
    }
    this.scheduleHide(1450);
  }

  /** 设置页「手机端」→ 末页二维码（从设置页起算三次 showNext）。 */
  private jumpToQr(): void {
    // ArcSwiperController 只有 showNext/showPrevious（无 changeIndex），从设置页连翻 6 次到二维码
    for (let i = 0; i < PAGE_QR; i++) {
      this.arcController.showNext();
    }
  }

  /** 右滑退出提示（只在设置页右滑时出现）。 */
  @Builder
  exitHint() {
    Row() {
      if (this.exitOffset >= WearExitConfig.OFFSET_THRESHOLD) {
        SymbolGlyph($r('sys.symbol.record_circle'))
          .fontSize(18 + this.exitOffset * 0.2)
          .fontColor([Color.White])
          .animation({ duration: 150, curve: Curve.EaseOut })
      } else {
        SymbolGlyph($r('sys.symbol.order_play'))
          .fontSize(18 + this.exitOffset * 0.2)
          .fontColor([Color.White])
          .rotate({ angle: Math.min(this.exitOffset / WearExitConfig.OFFSET_THRESHOLD * 180, 180) })
          .animation({ duration: 150, curve: Curve.EaseOut })
      }
      Column() {
        Text('继续右滑').fontSize(10).fontColor(Color.White)
        Text('退出应用').fontSize(10).fontColor(Color.White)
      }
      .margin({ left: 4 })
      .alignItems(HorizontalAlign.Start)
    }
    .width(this.exitOffset + 'vp')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .opacity(Math.min(Math.max((this.exitOffset - 10) / 30, 0), 1))
    .hitTestBehavior(HitTestMode.None)
  }

  /** 子页统一圆裁切容器。 */
  @Builder
  pages() {
    Stack() {
      WearSettingsPage({
        onOpenQr: (): void => {
          this.jumpToQr();
        },
        onOpenPolicy: (): void => {
          this.onOpenPolicy();
        }
      })
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))

    // 设备信息
    Stack() {
      WearDevicePage()
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))

    // 传感器
    Stack() {
      WearSensorPage()
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))

    // 一多适配
    Stack() {
      WearAdaptivePage()
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))

    // 性能快照
    Stack() {
      WearPerfPage()
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))

    // 触感测试
    Stack() {
      WearHapticPage()
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))

    // 二维码
    Stack() {
      WearQrPage()
    }
    .width('100%')
    .height('100%')
    .borderRadius(this.circleRadius())
    .clip(true)
    .backgroundColor($r('app.color.app_bg_page'))
  }

  build() {
    Stack() {
      if (this.exitOffset > 0) {
        this.exitHint()
      }

      ArcSwiper(this.arcController) {
        this.pages()
      }
      .width('100%')
      .height('100%')
      .index(this.currentIndex)
      .vertical(false)
      .duration(300)
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      .effectMode(EdgeEffect.Spring)
      .disableSwipe(false)
      .indicator(this.showIndicator ? this.arcIndicator : false)
      .scale({
        x: Math.max(1 - this.exitOffset / WearExitConfig.SCALE_DIVISOR, 0.85),
        y: Math.max(1 - this.exitOffset / WearExitConfig.SCALE_DIVISOR, 0.85),
        centerX: '100%',
        centerY: '45%'
      })
      .onGestureSwipe((index: number, extraInfo: SwiperAnimationEvent): void => {
        this.onGesture(index, extraInfo.currentOffset);
      })
      .onAnimationStart((index: number, targetIndex: number, extraInfo: SwiperAnimationEvent): void => {
        this.maybeExit(index, targetIndex, extraInfo.currentOffset, extraInfo.velocity);
      })
      .onAnimationEnd((): void => {
        this.resetExitOffset();
      })
      .onChange((index: number): void => {
        this.onPageChanged(index);
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
