import { promptAction } from '@kit.ArkUI';
import { Logger } from '@quizzyjoy/foundation';
import { WearScreenUtil } from '../utils/WearScreenUtil';
import { WearHomeSwiper } from '../wear/WearHomeSwiper';
import { WearPrivacyAgreeView } from '../wear/WearPrivacyPage';
import { wearPrivacyState, WearPrivacyState } from '../wear/WearPrivacyState';

const DOMAIN: string = 'wear';
const TAG: string = 'WearableIndex';

/**
 * 手表独立入口首页（v1.0.2 · 无二级页结构）。
 *
 * 用户 2026-11-30 裁定：**取消二级页面**，所有内容都在首页 Swiper 里横滑切换。
 * 页序：`设置 · 设备信息 · 传感器 · 一多适配 · 性能快照 · 触感测试 · 二维码`（初始落在设备信息）。
 * 不再有 Navigation / NavDestination / 宫格 —— 少一层跳转，手表上一滑即达。
 *
 * 唯一的两级结构只剩隐私：首装先出同意页，同意后进首页（合规必需）。
 *
 * 【依赖瘦身】本模块只依赖 Foundation / Platform，不依赖 VitalUI / AppComponent / feature。
 */
@Entry
@ComponentV2
struct WearableIndex {
  @Local screenWidthVp: number = 466;
  @Local privacy: WearPrivacyState = wearPrivacyState;

  aboutToAppear(): void {
    this.screenWidthVp = Math.round(WearScreenUtil.screenWidthVp());
    this.privacy.load();
    Logger.info(DOMAIN, TAG, 'init w=' + this.screenWidthVp + ' agreed=' + this.privacy.agreed);
  }

  build() {
    Column() {
      if (!this.privacy.agreed) {
        WearPrivacyAgreeView({
          onAgree: (): void => {
            Logger.info(DOMAIN, TAG, 'privacy agreed, unlock home');
          },
          onOpenFull: (): void => {
            promptAction.showToast({ message: '完整版请扫描首页末页的隐私政策二维码', duration: 1800 });
          },
          onOpenQr: (): void => {
            promptAction.showToast({ message: '同意后可在末页查看在线版二维码', duration: 1800 });
          }
        })
      } else {
        WearHomeSwiper({
          screenWidthVp: this.screenWidthVp,
          onOpenPolicy: (): void => {
            promptAction.showToast({ message: '隐私政策二维码在首页最后一页', duration: 1800 });
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }
}
