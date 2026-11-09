import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';

const DOMAIN: string = 'platform';
const TAG: string = 'StoreProductView';

/** 详情页展示超时：超过该时长仍未 onAppear/onError 视为失败（走下一级回退）。 */
const APPEAR_TIMEOUT_MS: number = 4000;

/** 应用内详情面板回调（与原生能力的回调形状保持一致，调用点无需感知实现）。 */
interface KhProductViewCallbacks {
  onAppear: () => void;
  onError: (err: BusinessError) => void;
}

/**
 * kh（OpenHarmony）分支：设备不具备「应用内拉起应用市场详情面板」的合成能力。
 *
 * 用**同名本地对象**接管原生 manager，`StoreProductView.loadProductDetail` 的调用路径
 * 一行不改：始终回调 `onError`，由上层按既有回退链落到「跳应用市场 → 介绍弹窗」。
 * 保留独立类而不是直接 `return false`，是为了让这里的降级点只有一处、可被 grep 命中。
 */
class KhProductViewManager {
  loadProduct(context: object, want: object, cbs: KhProductViewCallbacks): void {
    cbs.onError({ code: -1, message: 'productView unsupported on OpenHarmony' } as BusinessError);
  }
}

const productViewManager: KhProductViewManager = new KhProductViewManager();

/**
 * 应用详情页（应用内半模态，v3.54；kh 分支降级 v0.1）。
 *
 * 与「跳应用市场」不同：原生能力是让应用市场在**当前应用内**拉起一个详情面板，
 * 用户可当场下载安装，不用离开当前应用——这是应用矩阵里「未安装 → 去下载」最顺的路径。
 *
 * Want 的**入参位置很反直觉**：目标包名放在 `want.parameters.bundleName`，
 * 不是 `want.bundleName`（`want.bundleName` 是"由谁响应"，这里是交给应用市场处理）。
 * kh 分支保留了这套入参构造，以便将来设备恢复能力时无需改调用点。
 *
 * 能力约束：OpenHarmony 无 `SystemCapability.AppGalleryService.Distribution.Recommendations`
 * 对应的实现，`usable()` 恒为 false，`loadProductDetail` 经本地降级类恒 resolve false，
 * 调用方（`AppsView`）据此走「跳市场 → 介绍弹窗」兜底 —— 回退链语义与原实现一致。
 */
export class StoreProductView {
  /**
   * 在应用内展示目标应用详情页。
   *
   * @param context UIAbilityContext
   * @param bundleName 目标应用包名（放在 parameters 里传给应用市场）
   * @returns true = 详情页已展示；false = 能力不可用/被拒绝，调用方降级
   */
  static loadProductDetail(context: common.UIAbilityContext, bundleName: string): Promise<boolean> {
    return new Promise<boolean>((resolve: (value: boolean) => void) => {
      let settled: boolean = false;
      const finish = (ok: boolean): void => {
        if (settled) {
          return;
        }
        settled = true;
        resolve(ok);
      };
      // 超时兜底：面板没出现也没报错时不要一直挂着
      const timer: number = setTimeout((): void => {
        Logger.warn(DOMAIN, TAG, `loadProduct timeout for ${bundleName}`);
        finish(false);
      }, APPEAR_TIMEOUT_MS);

      const want: Want = {
        parameters: {
          bundleName: bundleName
        }
      };
      try {
        productViewManager.loadProduct(context, want, {
          onAppear: (): void => {
            clearTimeout(timer);
            finish(true);
          },
          onError: (err: BusinessError): void => {
            clearTimeout(timer);
            Logger.warn(DOMAIN, TAG, `loadProduct onError ${err.code}: ${err.message}`);
            finish(false);
          }
        });
      } catch (err) {
        clearTimeout(timer);
        const e: BusinessError = err as BusinessError;
        Logger.warn(DOMAIN, TAG, `loadProduct threw ${e.code}: ${e.message}`);
        finish(false);
      }
    });
  }

  /** 当前设备是否具备详情页能力（能力开关 + 应用市场已安装的粗判据）。 */
  static usable(): boolean {
    try {
      return canIUse('SystemCapability.AppGalleryService.Distribution.Recommendations');
    } catch (err) {
      return false;
    }
  }
}
