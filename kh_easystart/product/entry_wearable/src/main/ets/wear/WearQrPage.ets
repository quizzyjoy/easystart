import { WearMetrics, WEAR_PRIVACY_URL, WEAR_REPO_URL, WEAR_SITE_URL } from './WearConstants';

/** 指示器配色（照抄 EasyTools / EasyRandom 的 AppLinkQR）。 */
const INDICATOR_SELECTED: number = 0xFF0A59F7;
const INDICATOR_NORMAL: number = 0x66FFFFFF;
/** 指示器自动隐藏延时（ms）。 */
const INDICATOR_HIDE_MS: number = 1500;

/**
 * 手表端二维码页（首页壳的末页，对齐 EasyTools `WearQrWearView`）。
 *
 * 关键实现选择（EasyTools 已验证、此处照搬）：
 * - 用**普通 `Swiper`（vertical: true）+ 普通 `DotIndicator`**，不是 ArcSwiper/ArcDotIndicator ——
 *   此前用 ArcSwiper 的版本在"外层横向 ArcSwiper 容器内再纵向滑动"时不响应；
 * - 页内不做圆裁切，圆裁切由首页壳的子页容器统一负责；
 * - 二维码固定"黑码白底"：深色模式下若跟随文本色会反色成白码黑底，影响扫码兼容；
 *   码外再补 6vp 纯白静区（QR 规范要求静区 ≥4 模块宽）。
 *
 * 纵向三页：产品官网 / 项目仓库 / 隐私政策在线版。
 */
@ComponentV2
export struct WearQrPage {
  @Local currentIndex: number = 0;
  @Local showIndicator: boolean = true;
  private hideTimer: number = 0;
  private swiperController: SwiperController = new SwiperController();

  private indicator: DotIndicator = new DotIndicator()
    .color(INDICATOR_NORMAL)
    .selectedColor(INDICATOR_SELECTED);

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

  @Builder
  qrPage(title: string, hint: string, url: string) {
    Column({ space: 6 }) {
      Text(title)
        .fontSize(WearMetrics.LABEL_SIZE)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.app_text_primary'))
      // 白底容器负责静区，避免深色页面吃掉 QR 的留白
      Column() {
        QRCode(url)
          .width(90)
          .height(90)
          .color('#000000')
          .backgroundColor('#FFFFFF')
      }
      .padding(6)
      .borderRadius(6)
      .backgroundColor('#FFFFFF')
      Text(hint)
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontColor($r('app.color.app_text_secondary'))
        .maxLines(2)
        .textAlign(TextAlign.Center)
        .padding({ left: 10, right: 10 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .padding({ left: 12, right: 12, top: 26, bottom: 26 })
  }

  build() {
    Swiper(this.swiperController) {
      this.qrPage('产品官网', '扫码在手机打开 quizzyjoy.com', WEAR_SITE_URL)

      this.qrPage('项目仓库', '扫码在手机打开 GitCode 镜像', WEAR_REPO_URL)

      this.qrPage('隐私政策', '扫码查看在线版', WEAR_PRIVACY_URL)
    }
    .width('100%')
    .height('100%')
    .index(this.currentIndex)
    .vertical(true)
    .duration(260)
    .indicator(this.showIndicator ? this.indicator : false)
    .onGestureSwipe((_index: number): void => {
      this.showIndicator = true;
      if (this.hideTimer > 0) {
        clearTimeout(this.hideTimer);
      }
    })
    .onAnimationEnd((): void => {
      this.scheduleHide(INDICATOR_HIDE_MS);
    })
    .onChange((index: number): void => {
      this.currentIndex = index;
    })
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
