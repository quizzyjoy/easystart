import { image } from '@kit.ImageKit';

/**
 * 二维码生成封装（v3.34）。
 *
 * 用途：手表端屏小、无法内嵌网页，把外链（公司官网 / 个人主页 / 开源仓）
 * 渲染成二维码，供手机扫码打开。
 *
 * 【kh 开鸿线降级】原实现依赖 HMS ScanKit（`@kit.ScanKit` 的 `generateBarcode.createBarcode`），
 * OpenHarmony 6.1.0(23) SDK 的 `ets/kits/` 下无 `@kit.ScanKit` 的 d.ts，属华为独有能力，
 * 编译期必须剥离。降级口径与主线「能力缺失」分支完全一致：`create` 恒返回 `undefined`，
 * 由调用方降级为「复制链接」提示，不抛异常、不改变对外签名。
 */
export class QrCodeUtil {
  /** 生成尺寸（px）：320 在手表上可扫且不至于溢出。 */
  private static readonly SIZE: number = 320;

  /** 生成二维码位图；当前平台不支持能力，恒返回 undefined（调用方走复制链接降级）。 */
  static async create(text: string): Promise<image.PixelMap | undefined> {
    if (text.length === 0) {
      return undefined;
    }
    // kh 线：无 ScanKit 能力（canIUse 探测目标 syscap 也不存在），保持降级语义
    return undefined;
  }
}
