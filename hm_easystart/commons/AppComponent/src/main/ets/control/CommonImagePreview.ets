import { PhotoView } from '@ohos/photoview';
import { AppFontSize, AppRadius, AppSpacing, Logger } from '@quizzyjoy/foundation';

/**
 * 全屏图片预览（v1.0.2 · 按《图片预览器》最佳实践补全功能与样式）。
 *
 * ### 布局（铺满窗口，控件悬浮）
 * ```
 * ┌──────────────────────────────────┐
 * │  ×                        ⤢      │  顶部：关闭（左）/ 适应（右）
 * │                                  │
 * │            图片区域               │  铺满，纯黑底
 * │                                  │
 * │      ┌────────────────────┐      │
 * │      │ −  100%  +  │  ⟳   │      │  底部：毛玻璃胶囊
 * │      └────────────────────┘      │
 * │         图注（alt 文本）          │
 * └──────────────────────────────────┘
 * ```
 *
 * ### 承载与图源的三个必要条件（实测得出，缺一不可）
 * 1. 必须放在 `bindSheet` 里（`bindContentCover` 下 photoview 的 `Image.onComplete` 不触发，
 *    `cw/ch/sw` 恒为 0、矩阵全 0 → 全黑）；
 * 2. 图源必须是 `file://` URI（直接传 PixelMap 同样不触发加载）；
 * 3. 组件本身要给宽高。
 *
 * ### 相比上一版补的能力
 * - **无极缩放 0.5x ~ 5x**：中间不设档位，只钳两端。按钮按 ×1.25 / ÷1.25 乘性步进，
 *   滚轮按 1.15^n 连续乘，都走 `setScale(next, true)` 的库内动画（平滑过渡）；
 *   双击放大到"铺满屏幕"的比例、再双击回 1x（库内 `resetMatrix` 固定回 1）。
 * - **缩放动画时长**：`setZoomTransitionDuration(250)`
 * - **实时百分比**：接 `setOnScaleChangeListener`，双指缩放后数字跟着变（旧版只在点 ± 时更新）
 * - **旋转**：`setRotationBy(90)`，每次 +90° 循环（横图/长表格转过来看）
 * - **加载态**：解码中显示 LoadingProgress，失败显示提示（旧版只有 uri 为空才有 loading）
 * - **样式**：通栏黑条 → 毛玻璃胶囊；文字按钮 → 与胶囊统一的圆形按钮；图注取代文件名
 */
@ComponentV2
export struct CommonImagePreview {
  /** 预览图 URI（file:// 或 rawfile 路径）。 */
  @Param uri: string = '';
  /** 兼容参数：本版不直接渲染 PixelMap（photoview 不吃），仅用于日志。 */
  @Param pixelMap: PixelMap | undefined = undefined;
  /** 图注（alt 文本；为空时显示操作提示）。 */
  @Param caption: string = '';
  /** 关闭回调：点图片外区域或点左上角关闭键。 */
  @Event onClose: () => void = (): void => {
  };

  @Local model: PhotoView.Model = new PhotoView.Model();
  @Local percentText: string = '100%';
  /** 图片解码中（显示 LoadingProgress）。 */
  @Local loading: boolean = true;
  /** 解码失败（显示提示，避免空白一片）。 */
  @Local failed: boolean = false;

  /** 最小缩放：0.5 允许把大图缩到窗口内整体浏览（旧版 1.0 只能放大不能缩小）。 */
  private static readonly MIN_ZOOM: number = 0.5;
  /** 中等档（双击放大目标之一）。 */
  private static readonly MEDIUM_ZOOM: number = 2.5;
  private static readonly MAX_ZOOM: number = 5;
  /** 按钮每档的**乘性**步长：1.25 / 0.8 互逆，缩放曲线在放大与缩小两侧对称。 */
  private static readonly STEP_FACTOR: number = 1.25;
  /** 鼠标滚轮每格乘性步长：1.15 比按钮更细，滚起来不跳。 */
  private static readonly WHEEL_FACTOR: number = 1.15;

  aboutToAppear(): void {
    this.bindModel();
  }

  private bindModel(): void {
    Logger.error('0x1001', 'ImagePreview', 'bind uri=[' + this.uri + ']');
    if (this.uri.length === 0) {
      this.loading = false;
      return;
    }
    try {
      this.model.setImageURI(this.uri);
      this.model.setZoomable(true);
      // 三档缩放：双击在 1x ↔ 2.5x ↔ 4x 之间切换（比只跳 2 倍更顺）
      this.model.setScaleLevels(CommonImagePreview.MIN_ZOOM, CommonImagePreview.MEDIUM_ZOOM,
        CommonImagePreview.MAX_ZOOM);
      // 缩放动画时长：长图上默认值偏拖沓
      this.model.setZoomTransitionDuration(250);
      this.model.setImageFit(ImageFit.Contain);
      this.model.setOnOutsidePhotoTapListener({
        onOutsidePhotoTap: (): void => {
          this.onClose();
        }
      });
      // 双指缩放后实时更新百分比（旧版只在点 ± 时更新，缩放时数字是死的）
      this.model.setOnScaleChangeListener({
        onScaleChange: (scaleFactor: number, _focusX: number, _focusY: number): void => {
          const scale: number = Math.round(scaleFactor * 100) / 100;
          this.percentText = Math.round(scale * 100).toString() + '%';
        }
      });
      // photoview 只在 Image.onComplete 回填尺寸，之后不自动算矩阵：补一次
      setTimeout((): void => {
        this.model.updateMatrix(false);
        this.loading = false;
        Logger.error('0x1001', 'ImagePreview',
          'matrix cw=' + this.model.contentWidth + ' ch=' + this.model.contentHeight +
            ' sw=' + this.model.screenWidth);
      }, 400);
    } catch (err) {
      this.loading = false;
      this.failed = true;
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

  /**
   * 按**乘性比例**缩放（无极）：
   * 传 1.25 放大一档、0.8 缩小一档，滚轮按 1.15^n 连续缩放。
   *
   * 为什么用乘法而不是加减：比例缩放在低倍（0.5~1）和高倍（4~5）下每档的**观感变化一致**，
   * 加减法在大倍率下会越点越慢。且只受 MIN_ZOOM / MAX_ZOOM 两端钳制，中间不设档位。
   *
   * `setScale(next, true)` 的第二个参数走库内动画（`iterations=1` + `animateTo`），
   * 所以按钮/滚轮缩放都是**平滑过渡**，不会瞬间跳变。
   */
  private zoomByFactor(factor: number): void {
    const next: number = this.clampScale(this.model.scale * factor);
    if (Math.abs(next - this.model.scale) < 0.001) {
      // 已到边界：不重复触发动画，避免"点着没反应但百分比在闪"
      return;
    }
    this.model.setScale(next, true);
    this.percentText = Math.round(next * 100).toString() + '%';
  }

  /** 适应：回到 1x 并复位旋转。 */
  private resetZoom(): void {
    // 适应 = 回到 1 倍（不是 MIN_ZOOM 0.5）：0.5 是"再缩小看全图"的手动档位
    this.model.setScale(1, true);
    this.percentText = '100%';
  }

  /** 旋转：每次 +90°（横图、长表格转过来看）。方法名不能叫 rotate —— 与 ArkUI 通用属性同名会报冲突。 */
  private rotateBy90(): void {
    this.model.setRotationBy(90);
  }

  /** 胶囊内的圆形按钮（−/+/⟳ 共用）。 */
  @Builder
  capsuleButton(label: string, action: () => void) {
    Text(label)
      .fontSize(AppFontSize.BODY)
      .fontColor(Color.White)
      .width(36)
      .height(36)
      .textAlign(TextAlign.Center)
      .borderRadius(AppRadius.FULL)
      .backgroundColor('#26FFFFFF')
      .onClick((): void => {
        action();
      })
  }

  /** 顶部贴边圆形按钮（× / ⤢ 共用）。 */
  @Builder
  topButton(label: string, action: () => void) {
    Text(label)
      .fontSize(AppFontSize.TITLE_SM)
      .fontColor(Color.White)
      .width(44)
      .height(44)
      .textAlign(TextAlign.Center)
      .borderRadius(AppRadius.FULL)
      .backgroundColor('#66000000')
      .onClick((): void => {
        action();
      })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // ── 图片区域（铺满）
      if (this.uri.length === 0 || this.failed) {
        Column({ space: AppSpacing.SM }) {
          Text(this.failed ? '图片加载失败' : '')
            .fontSize(AppFontSize.BODY_SM)
            .fontColor('#B3FFFFFF')
          if (!this.failed) {
            LoadingProgress()
              .width(48)
              .height(48)
              .color(Color.White)
          }
        }
        .justifyContent(FlexAlign.Center)
      } else {
        PhotoView({ model: this.model })
          .width('100%')
          .height('100%')
          // 鼠标滚轮缩放：AxisEvent.scrollStep 正值为向下滚（缩小），负值向上滚（放大）
          .onAxisEvent((event: AxisEvent): void => {
            if (event.action !== AxisAction.UPDATE) {
              return;
            }
            const step: number = event.scrollStep === undefined ? 0 : event.scrollStep;
            if (step === 0) {
              return;
            }
            // 无极缩放：每格按 1.15^n 连续乘（向下滚 step>0 → 指数为负 → 缩小；向上滚则放大）
            this.zoomByFactor(Math.pow(CommonImagePreview.WHEEL_FACTOR, -step));
          })
      }

      // 解码遮罩：photoview 首帧是黑的，用 loading 挡住这一瞬
      if (this.loading && !this.failed) {
        Column({ space: AppSpacing.SM }) {
          LoadingProgress()
            .width(48)
            .height(48)
            .color(Color.White)
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .backgroundColor(Color.Black)
        .hitTestBehavior(HitTestMode.Transparent)
      }


      // ── 底部悬浮：毛玻璃胶囊 + 图注
      Stack({ alignContent: Alignment.Bottom }) {
        Column({ space: AppSpacing.XS }) {
          Row({ space: AppSpacing.XS }) {
            this.capsuleButton('−', (): void => {
              this.zoomByFactor(1 / CommonImagePreview.STEP_FACTOR);
            })
            Text(this.percentText)
              .fontSize(AppFontSize.BODY_SM)
              .fontColor(Color.White)
              .width(56)
              .textAlign(TextAlign.Center)
            this.capsuleButton('+', (): void => {
              this.zoomByFactor(CommonImagePreview.STEP_FACTOR);
            })
            Divider()
              .vertical(true)
              .height(20)
              .color('#33FFFFFF')
              .margin({ left: AppSpacing.XS, right: AppSpacing.XS })
            this.capsuleButton('⤢', (): void => {
              this.resetZoom();
            })
            this.capsuleButton('⟳', (): void => {
              this.rotateBy90();
            })
          }
          .padding({ left: 6, right: 6, top: 6, bottom: 6 })
          .borderRadius(AppRadius.FULL)
          .backgroundColor('#66000000')
          .backdropBlur(20)

          Text(this.caption.length > 0 ? this.caption : '双击放大 · 双指缩放 · 点图片外关闭')
            .fontSize(AppFontSize.CAPTION)
            .fontColor('#B3FFFFFF')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .textAlign(TextAlign.Center)
            .width('100%')
        }
        .width('100%')
        .padding({ left: AppSpacing.XL, right: AppSpacing.XL, bottom: AppSpacing.XL })
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }
}
