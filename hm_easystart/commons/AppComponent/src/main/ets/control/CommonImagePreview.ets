import { PhotoView } from '@ohos/photoview';
import { AppFontSize, AppRadius, AppSpacing, Logger } from '@quizzyjoy/foundation';

/**
 * CommonImagePreview —— 全屏图片预览（v1.0.2 · @ohos/photoview）。
 *
 * ### 承载与图源的三个必要条件（实测得出，缺一不可）
 * 1. 必须放在 `bindSheet` 里（`bindContentCover` 下 photoview 的 `Image.onComplete` 不触发，
 *    `cw/ch/sw` 恒为 0、矩阵全 0 → 全黑）；
 * 2. 图源必须是 `file://` URI（直接传 PixelMap 同样不触发加载）；
 * 3. 组件本身要给宽高。
 *
 * ### 本版布局
 * `Column`：`PhotoView` 用 `layoutWeight(1)` 吃满剩余高度（图片尽量铺满），
 * 底部工具条是**真实占位**（半透明黑条），不覆盖图片 —— 覆盖式实测会被图片压掉。
 * 关闭按钮只用 sheet 自带的那个（`showClose: true`），不再自绘，避免两个 X 打架。
 */
@ComponentV2
export struct CommonImagePreview {
  /** 预览图 URI（file:// 或 rawfile 路径）。 */
  @Param uri: string = '';
  /** 兼容参数：本版不直接渲染 PixelMap（photoview 不吃），仅用于日志。 */
  @Param pixelMap: PixelMap | undefined = undefined;
  /** 底部说明（文件名/alt）。 */
  @Param caption: string = '';
  /** 关闭回调：仅"点图片外区域"（photoview 的 onOutsidePhotoTap）触发。 */
  @Event onClose: () => void = (): void => {
  };

  @Local model: PhotoView.Model = new PhotoView.Model();
  @Local percentText: string = '100%';

  private static readonly MIN_ZOOM: number = 1;
  private static readonly MAX_ZOOM: number = 4;
  private static readonly STEP: number = 0.5;

  aboutToAppear(): void {
    this.bindModel();
  }

  private bindModel(): void {
    Logger.error('0x1001', 'ImagePreview', 'bind uri=[' + this.uri + ']');
    if (this.uri.length === 0) {
      return;
    }
    try {
      this.model.setImageURI(this.uri);
      this.model.setZoomable(true);
      this.model.setMinimumScale(CommonImagePreview.MIN_ZOOM);
      this.model.setMaximumScale(CommonImagePreview.MAX_ZOOM);
      this.model.setImageFit(ImageFit.Contain);
      this.model.setOnOutsidePhotoTapListener({
        onOutsidePhotoTap: (): void => {
          this.onClose();
        }
      });
      // photoview 只在 Image.onComplete 回填尺寸，之后不自动算矩阵：补一次
      setTimeout((): void => {
        this.model.updateMatrix(false);
        Logger.error('0x1001', 'ImagePreview',
          'matrix cw=' + this.model.contentWidth + ' ch=' + this.model.contentHeight +
            ' sw=' + this.model.screenWidth);
      }, 400);
    } catch (err) {
      Logger.error('0x1001', 'ImagePreview', 'bindModel failed: ' + err);
    }
  }

  private clampScale(value: number): number {
    let v: number = value;
    if (v < CommonImagePreview.MIN_ZOOM) {
      v = CommonImagePreview.MIN_ZOOM;
    }
    if (v > CommonImagePreview.MAX_ZOOM) {
      v = CommonImagePreview.MAX_ZOOM;
    }
    return v;
  }

  private zoomBy(delta: number): void {
    this.model.scale = this.clampScale(this.model.scale + delta);
    this.model.updateMatrix(false);
    this.percentText = Math.round(this.model.scale * 100).toString() + '%';
  }

  private resetZoom(): void {
    this.model.scale = CommonImagePreview.MIN_ZOOM;
    this.model.updateMatrix(false);
    this.percentText = '100%';
  }

  @Builder
  toolButton(label: string, action: () => void) {
    Button(label)
      .fontSize(AppFontSize.CAPTION)
      .height(36)
      .backgroundColor('#40FFFFFF')
      .fontColor(Color.White)
      .borderRadius(AppRadius.FULL)
      .padding({ left: AppSpacing.MD, right: AppSpacing.MD })
      .onClick((): void => {
        action();
      })
  }

  build() {
    Column() {
      // 图片区：吃满除工具条外的全部高度
      if (this.uri.length === 0) {
        Column() {
          LoadingProgress()
            .width(48)
            .height(48)
            .color(Color.White)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Black)
      } else {
        PhotoView({ model: this.model })
          .width('100%')
          .layoutWeight(1)
          .backgroundColor(Color.Black)
      }

      // 底部工具条：真实占位（不覆盖图片），PC 鼠标可用
      Column({ space: AppSpacing.XXS }) {
        Row({ space: AppSpacing.MD }) {
          this.toolButton('−', (): void => {
            this.zoomBy(-CommonImagePreview.STEP);
          })
          Text(this.percentText)
            .fontSize(AppFontSize.BODY_SM)
            .fontColor(Color.White)
            .width(60)
            .textAlign(TextAlign.Center)
          this.toolButton('+', (): void => {
            this.zoomBy(CommonImagePreview.STEP);
          })
          this.toolButton('适应', (): void => {
            this.resetZoom();
          })
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')

        Text(this.caption.length > 0 ? this.caption : '双击放大 · 双指缩放 · 点图片外关闭')
          .fontSize(AppFontSize.CAPTION)
          .fontColor('#B3FFFFFF')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.Center)
          .width('100%')
      }
      .width('100%')
      .padding({ left: AppSpacing.LG, right: AppSpacing.LG, top: AppSpacing.SM, bottom: AppSpacing.MD })
      .backgroundColor('#CC000000')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
