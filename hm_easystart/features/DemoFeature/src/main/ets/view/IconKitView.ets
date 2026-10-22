import { UiThemeManager } from '@quizzyjoy/vitalui';
import { LayeredDrawableDescriptor } from '@kit.ArkUI';
import { image } from '@kit.ImageKit';
import { hdsDrawable } from '@kit.UIDesignKit';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken, Logger } from '@quizzyjoy/foundation';
import { BreakpointManager, UiMetrics, WindowAdapter } from '@quizzyjoy/platform';

const DOMAIN: string = '0xD001';
const TAG: string = 'IconKitView';

/** 一次合成结果（size 与是否描边固定，像素结果由官方 API 产出）。 */
class IconRenderItem {
  id: string = '';
  size: number = 48;
  bordered: boolean = false;
  pixel: image.PixelMap;

  constructor(id: string, size: number, bordered: boolean, pixel: image.PixelMap) {
    this.id = id;
    this.size = size;
    this.bordered = bordered;
    this.pixel = pixel;
  }
}

/**
 * UI Design Kit 图标处理（v3.42，开发工具第二项从「待实现」转真实现）。
 *
 * 官方能力（`@kit.UIDesignKit` 的 `hdsDrawable`，syscap `SystemCapability.UIDesign.Core`）：
 * - `getHdsLayeredIcon(bundleName, layeredDrawableDescriptor, size, hasBorder)`：
 *   把**分层图标**（本工程 `AppScope/resources/base/media/layered_image.json` + background / foreground）
 *   合成为一张圆角图标位图，`size` 控制尺寸、`hasBorder` 加外描边；
 * - `getHdsIcon(bundleName, pixelMap, size, maskPixelMap, hasBorder)`：单层图 + 蒙版裁剪。
 *
 * 本页只演示分层合成（不需要额外蒙版素材），并保留**回退**：设备不支持该 syscap 或调用抛错时，
 * 退回 ArkUI 等效画法（前景图 + 底 + 圆角 + 描边），并显式告知原因，而不是给一张白图。
 */
@ComponentV2
export struct IconKitView {
  @Local theme: UiThemeManager = UiThemeManager.getInstance();

  @Param onOpenTransitions: () => void = (): void => {
  };
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  @Local supported: boolean = canIUse('SystemCapability.UIDesign.Core');
  @Local plains: IconRenderItem[] = [];
  @Local bordereds: IconRenderItem[] = [];
  @Local failure: string = '';
  @Local bundleName: string = '';
  /**
   * 批量合成结果（`getHdsLayeredIcons` + `Options.parallelNumber`）。
   *
   * 与上面逐张合成的 `plains` / `bordereds` 是同一能力的两种调用方式：
   * 单张用同步的 `getHdsLayeredIcon`，成批用 Promise 版 `getHdsLayeredIcons` 并给并发上限，
   * 图标数量一多（应用列表、最近任务）就必须走批量版，否则每张一次同步调用会卡主线程。
   */
  @Local batch: IconRenderItem[] = [];
  @Local batchMs: number = -1;
  @Local parallel: number = 4;
  /**
   * 异步单张结果（`getHdsLayeredIconAsync`）。
   *
   * 与同步的 `getHdsLayeredIcon` 产物相同，区别只在调度：异步版返回 Promise，
   * 不阻塞调用线程、能放进 async 流程里 await；同步版适合「一次就一两张」的即时场景。
   */
  @Local asyncItem: IconRenderItem[] = [];
  @Local asyncMs: number = -1;

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  aboutToAppear(): void {
    this.buildIcons();
    this.buildBatch();
    this.buildAsync();
  }

  /** 取分层图标描述符 → 按三种尺寸 × 描边开关各合成一张。 */
  private buildIcons(): void {
    if (!this.supported) {
      this.failure = '当前设备不支持 SystemCapability.UIDesign.Core，以下为 ArkUI 等效画法';
      return;
    }
    const host = this.getUIContext().getHostContext();
    if (host === undefined) {
      this.failure = '取不到宿主上下文，无法读取资源';
      return;
    }
    this.bundleName = host.applicationInfo?.name ?? '';
    const plains: IconRenderItem[] = [];
    const bordereds: IconRenderItem[] = [];
    try {
      // 分层图标：layered_image.json 描述（foreground + background），运行期拿到 LayeredDrawableDescriptor
      const descriptor = host.resourceManager.getDrawableDescriptor($r('app.media.layered_image').id);
      const layered = descriptor as LayeredDrawableDescriptor;
      const sizes: number[] = [48, 72, 96];
      for (let i = 0; i < sizes.length; i++) {
        const size: number = sizes[i];
        const plain: image.PixelMap = hdsDrawable.getHdsLayeredIcon(this.bundleName, layered, size, false);
        plains.push(new IconRenderItem(`p-${size}`, size, false, plain));
        const bordered: image.PixelMap = hdsDrawable.getHdsLayeredIcon(this.bundleName, layered, size, true);
        bordereds.push(new IconRenderItem(`b-${size}`, size, true, bordered));
      }
      this.plains = plains;
      this.bordereds = bordereds;
      this.failure = '';
      Logger.info(DOMAIN, TAG, `layered icon composed: ${plains.length + bordereds.length}`);
    } catch (err) {
      const e = err as BusinessError;
      this.failure = `官方接口调用失败（code=${e.code ?? -1}），以下为 ArkUI 等效画法`;
      Logger.warn(DOMAIN, TAG, `getHdsLayeredIcon failed: ${e.code} ${e.message}`);
      this.plains = [];
      this.bordereds = [];
    }
  }

  /**
   * 异步单张：`getHdsLayeredIconAsync(...)` —— 与同步版同样的产物，返回 Promise。
   *
   * 适合放进已有的 async 流程（例如图标要等网络/数据库回来后再合成），
   * 不必像同步版那样担心阻塞调用线程。这里合成一张 96vp 带描边的，并计时对比。
   */
  private buildAsync(): void {
    if (!this.supported) {
      return;
    }
    const host = this.getUIContext().getHostContext();
    if (host === undefined) {
      return;
    }
    try {
      const descriptor = host.resourceManager.getDrawableDescriptor($r('app.media.layered_image').id);
      const layered = descriptor as LayeredDrawableDescriptor;
      const started: number = Date.now();
      hdsDrawable.getHdsLayeredIconAsync(this.bundleName, layered, 96, true)
        .then((pixel: image.PixelMap) => {
          this.asyncItem = [new IconRenderItem('async-96', 96, true, pixel)];
          this.asyncMs = Date.now() - started;
          Logger.info(DOMAIN, TAG, `getHdsLayeredIconAsync: ${this.asyncMs}ms`);
        })
        .catch((err: BusinessError) => {
          Logger.warn(DOMAIN, TAG, `getHdsLayeredIconAsync failed: ${err.code} ${err.message}`);
        });
    } catch (err) {
      const e = err as BusinessError;
      Logger.warn(DOMAIN, TAG, `buildAsync failed: ${e.code} ${e.message}`);
    }
  }

  /**
   * 批量合成：`getHdsLayeredIcons(icons, Options)` —— 官方推荐的多图标用法。
   *
   * `Options.parallelNumber` 是**并发上限**（不传则内部自定），这里给 4 并故意合成 8 张，
   * 用来演示「一次调用处理一批、并发生成」的差异；单张同步版在上面两块。
   */
  private buildBatch(): void {
    if (!this.supported) {
      return;
    }
    const host = this.getUIContext().getHostContext();
    if (host === undefined) {
      return;
    }
    try {
      const descriptor = host.resourceManager.getDrawableDescriptor($r('app.media.layered_image').id);
      const layered = descriptor as LayeredDrawableDescriptor;
      const icons: hdsDrawable.LayeredIcon[] = [];
      for (let i = 0; i < 8; i++) {
        icons.push({ bundleName: `${this.bundleName}-${i}`, layeredDrawableDescriptor: layered });
      }
      const options: hdsDrawable.Options = {
        size: 56,
        hasBorder: true,
        parallelNumber: this.parallel
      };
      const started: number = Date.now();
      hdsDrawable.getHdsLayeredIcons(icons, options)
        .then((list: hdsDrawable.ProcessedIcon[]) => {
          const items: IconRenderItem[] = [];
          for (let i = 0; i < list.length; i++) {
            items.push(new IconRenderItem(`batch-${i}`, 56, true, list[i].pixelMap));
          }
          this.batch = items;
          this.batchMs = Date.now() - started;
          Logger.info(DOMAIN, TAG, `getHdsLayeredIcons: ${items.length} in ${this.batchMs}ms`);
        })
        .catch((err: BusinessError) => {
          Logger.warn(DOMAIN, TAG, `getHdsLayeredIcons failed: ${err.code} ${err.message}`);
        });
    } catch (err) {
      const e = err as BusinessError;
      Logger.warn(DOMAIN, TAG, `buildBatch failed: ${e.code} ${e.message}`);
    }
  }

  build() {
    Scroll() {
      Column({ space: DesignToken.sectionSpacing() }) {
        // —— 能力说明 ——
        Column({ space: AppSpacing.XS }) {
          Text('UI Design Kit · 图标处理')
            .fontSize(AppFontSize.BODY)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
          Text('hdsDrawable.getHdsLayeredIcon：分层图标（前景 + 背景）合成为一张圆角位图，size 控尺寸、hasBorder 加外描边。')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        // ── 批量合成（getHdsLayeredIcons + parallelNumber）──
        if (this.batch.length > 0) {
          Column({ space: AppSpacing.XS }) {
            Text('批量：getHdsLayeredIcons（8 张一次合成，parallelNumber = 4）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .width('100%')
            Text(this.batchMs >= 0 ? `耗时 ${this.batchMs}ms · 返回 ${this.batch.length} 张` : `返回 ${this.batch.length} 张`)
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.qj_brand'))
              .width('100%')
            Flex({ wrap: FlexWrap.Wrap, space: UiMetrics.uniformFlexSpace(AppSpacing.SM) }) {
              ForEach(this.batch, (item: IconRenderItem) => {
                Image(item.pixel)
                  .width(56)
                  .height(56)
                  .borderRadius(AppRadius.MD)
                  .interpolation(ImageInterpolation.High)
              }, (item: IconRenderItem): string => item.id)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(AppSpacing.MD)
          .borderRadius(AppRadius.LG)
          .backgroundColor($r('app.color.app_bg_card'))
        }

        // ── 异步单张（getHdsLayeredIconAsync）──
        if (this.asyncItem.length > 0) {
          Column({ space: AppSpacing.XS }) {
            Text('异步单张：getHdsLayeredIconAsync（96vp 带描边，返回 Promise）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .width('100%')
            Text(this.asyncMs >= 0 ? `耗时 ${this.asyncMs}ms` : '合成中…')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.qj_brand'))
              .width('100%')
            ForEach(this.asyncItem, (item: IconRenderItem) => {
              Image(item.pixel)
                .width(96)
                .height(96)
                .borderRadius(AppRadius.LG)
                .interpolation(ImageInterpolation.High)
            }, (item: IconRenderItem): string => item.id)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(AppSpacing.MD)
          .borderRadius(AppRadius.LG)
          .backgroundColor($r('app.color.app_bg_card'))
        }

        if (this.plains.length > 0) {
          // —— 官方 API 结果：两行（无描边 / 带描边），每行 48 / 72 / 96 ——
          Column({ space: AppSpacing.MD }) {
            Text('hasBorder = false（48 / 72 / 96vp）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              ForEach(this.plains, (item: IconRenderItem) => {
                Column({ space: AppSpacing.XS }) {
                  Image(item.pixel)
                    .width(item.size)
                    .height(item.size)
                  Text(`${item.size}`)
                    .fontSize(AppFontSize.CAPTION)
                    .fontColor($r('app.color.app_text_tertiary'))
                }
                .margin({ right: AppSpacing.LG, bottom: AppSpacing.SM })
              }, (item: IconRenderItem): string => item.id)
            }
            .width('100%')

            Text('hasBorder = true（同一批尺寸，多一圈外描边）')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
              .width('100%')
              .margin({ top: AppSpacing.SM })

            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              ForEach(this.bordereds, (item: IconRenderItem) => {
                Column({ space: AppSpacing.XS }) {
                  Image(item.pixel)
                    .width(item.size)
                    .height(item.size)
                  Text(`${item.size}`)
                    .fontSize(AppFontSize.CAPTION)
                    .fontColor($r('app.color.app_text_tertiary'))
                }
                .margin({ right: AppSpacing.LG, bottom: AppSpacing.SM })
              }, (item: IconRenderItem): string => item.id)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(AppSpacing.LG)
          .borderRadius(AppRadius.XL)
          .backgroundColor($r('app.color.app_bg_card'))
        } else {
          // —— 回退：ArkUI 等效画法 + 原因 ——
          Column({ space: AppSpacing.MD }) {
            Text(this.failure)
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_secondary'))
              .width('100%')

            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              this.fallbackIcon(48)
              this.fallbackIcon(72)
              this.fallbackIcon(96)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(AppSpacing.LG)
          .borderRadius(AppRadius.XL)
          .backgroundColor($r('app.color.app_bg_card'))
        }

        // —— 分层素材说明（为什么本页能合成）——
        Column({ space: AppSpacing.XS }) {
          Text('分层素材来源')
            .fontSize(AppFontSize.BODY_SM)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
          Text('AppScope/resources/base/media/layered_image.json（background.png + foreground.png）。' +
            'fork 时替换这三份素材即可，合成代码不用改。')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
            .width('100%')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.LG,
        bottom: DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp)
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }

  /** 回退画法：前景图叠圆角底 + 描边，尺寸对齐官方 API 的同一组值。 */
  @Builder
  fallbackIcon(size: number) {
    Stack() {
      Image($r('app.media.foreground'))
        .width(size * 0.62)
        .height(size * 0.62)
        .objectFit(ImageFit.Contain)
    }
    .width(size)
    .height(size)
    .borderRadius(size * 0.22)
    .border({ width: 1, color: $r('app.color.app_divider') })
    .backgroundColor(this.theme.brandColor())
    .margin({ right: AppSpacing.LG, bottom: AppSpacing.SM })
  }
}
