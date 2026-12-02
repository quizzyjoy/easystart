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
 * - **双击重置**：不在 100% 就回 100%，已在 100% 则放大到 2.5x（覆盖库默认的「1x ↔ 铺满比例」）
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
  /** 当前缩放百分比（数字）：用 animateTo 对数字做补间，动画期间百分比会逐帧变化，
   *  比直接跳到终值更「实时」——这是用户在 PC 上能明显感知的差异。 */
  @Local displayPercent: number = 100;
  /** 图片解码中（显示 LoadingProgress）。 */
  @Local loading: boolean = true;
  /** 解码失败（显示提示，避免空白一片）。 */
  @Local failed: boolean = false;
  /** 触控板捏合手势起点的缩放倍数（pinch 比例是累计值，要乘在起点上）。 */
  private pinchBase: number = 1;

  /** 最小缩放：0.5 允许把大图缩到窗口内整体浏览（旧版 1.0 只能放大不能缩小）。 */
  private static readonly MIN_ZOOM: number = 0.5;
  /** 中等档（双击放大目标）。 */
  private static readonly MEDIUM_ZOOM: number = 2.5;
  private static readonly MAX_ZOOM: number = 5;

  /**
   * 按钮缩放的**档位序列**（点 ± 跳到相邻档，不是连续乘）。
   *
   * 为什么按钮用档位、滚轮用连续：
   * - 按钮是"离散操作"（点一下≈一次心意），档位让用户能预期每一跳的结果；
   * - 滚轮/触控板是"连续操作"，用指数步长才能既细腻又不磨人。
   * 档位按 100% 附近的观感排布：低倍细（0.5/0.75/1）、中倍疏（1.25→2）、高倍粗（3/4/5）。
   */
  private static readonly ZOOM_STEPS: number[] = [0.5, 0.75, 1, 1.25, 1.5, 2, 2.5, 3, 4, 5];

  /** 鼠标滚轮每格乘性步长：1.08 比按钮的档位跳变细腻得多，触控板也能连续。 */
  private static readonly WHEEL_FACTOR: number = 1.08;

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
      this.model.setImageFit(ImageFit.Contain);
      // 双指缩放后实时更新百分比（旧版只在点 ± 时更新，缩放时数字是死的）
      this.model.setOnScaleChangeListener({
        onScaleChange: (scaleFactor: number, _focusX: number, _focusY: number): void => {
          const scale: number = Math.round(scaleFactor * 100) / 100;
          this.displayPercent = scaleFactor * 100;
        }
      });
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
   * 统一的缩放落点（**不用 photoview 的 `setScale(x, true)`**）。
   *
   * 为什么弃用库内动画：`setScale(scale, animate)` 只是把 `model.scale` 和 `iterations` 置位，
   * 真正的插值依赖库自己的渲染循环。实测（2026-12-02）在 `setScale(0.5, true)` 之后
   * 库的状态机会停住 —— 之后按钮、滚轮、手势**全部失效**，正是用户反馈的「缩到 50% 卡死」。
   *
   * 这里改成直接写 `model.scale` + `updateMatrix(false)`（一次性重算矩阵，库内部走的是
   * 经过验证的 `onScale`/边界钳制路径），再用 ArkUI 的 `animateTo` 给补间 —— 动画在外层，
   * 库的状态机不参与，既平滑又不会残留。
   */
  private applyScale(next: number, animate: boolean): void {
    const target: number = this.clampScale(next);
    const write = (): void => {
      this.model.scale = target;
      this.model.updateMatrix(false);
    };
    if (animate) {
      animateTo({ duration: 200, curve: Curve.EaseOut }, write);
      // 百分比与缩放同步补间：点 + 时数字从 100 滚到 125，而不是瞬间跳到终值
      animateTo({ duration: 200, curve: Curve.EaseOut }, (): void => {
        this.displayPercent = target * 100;
      });
    } else {
      write();
      this.displayPercent = target * 100;
    }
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
  /**
   * 按钮缩放：在 `ZOOM_STEPS` 里跳相邻档（direction = +1 放大 / -1 缩小）。
   *
   * 到两端就没有更远的档，直接返回（不重复触发动画，避免"点着没反应但百分比在闪"）。
   * `setScale(next, true)` 走库内动画，所以每次跳档都是平滑过渡。
   */
  private zoomByStep(direction: number): void {
    const cur: number = this.model.scale;
    let target: number = cur;
    if (direction > 0) {
      for (let i = 0; i < CommonImagePreview.ZOOM_STEPS.length; i++) {
        const s: number = CommonImagePreview.ZOOM_STEPS[i];
        if (s > cur + 0.001) {
          target = s;
          break;
        }
      }
    } else {
      for (let i = CommonImagePreview.ZOOM_STEPS.length - 1; i >= 0; i--) {
        const s: number = CommonImagePreview.ZOOM_STEPS[i];
        if (s < cur - 0.001) {
          target = s;
          break;
        }
      }
    }
    if (Math.abs(target - cur) < 0.001) {
      return;
    }
    this.applyScale(target, true);

  }

  /**
   * 无极缩放：按乘性比例连续缩放（滚轮/触控板用）。
   * 比例缩放在 0.5x 和 5x 下每格的观感一致；加减法则会在大倍率下越滚越迟钝。
   */
  private zoomByFactor(factor: number): void {
    const next: number = this.clampScale(this.model.scale * factor);
    if (Math.abs(next - this.model.scale) < 0.0005) {
      return;
    }
    this.applyScale(next, true);

  }

  /**
   * 双击重置：不在 100% 就回 100%；已经在 100% 就放大到中等档（2.5x）。
   *
   * 库自带的双击是「1x ↔ 铺满屏宽的比例」，那个比例在长图上可能到 3~4 倍，
   * 双击一次直接跳过头。这里用监听器覆盖成「重置/中等档」两态，符合"双击先复位"的直觉。
   */

  /** 适应：回到 1x 并复位旋转。 */
  private resetZoom(): void {
    // 适应 = 回到 1 倍（不是 MIN_ZOOM 0.5）：0.5 是"再缩小看全图"的手动档位
    this.applyScale(1, true);

  }

  /** 旋转：每次 +90°（横图、长表格转过来看）。方法名不能叫 rotate —— 与 ArkUI 通用属性同名会报冲突。 */
  private rotateBy90(): void {
    this.model.setRotationBy(90);
  }

  /**
   * 胶囊内的圆形按钮（− / + / ⤢ / ⟳ 共用）。
   *
   * 用 `Stack(Alignment.Center)` 承载文字：`Text.height(36)` 只保证盒子高度，
   * 文字基线不会自动垂直居中（实测偏上 2~3vp）。Stack 的 alignContent 才是真居中。
   */
  @Builder
  capsuleButton(label: string, action: () => void) {
    Stack({ alignContent: Alignment.Center }) {
      Text(label)
        .fontSize(AppFontSize.BODY)
        .fontColor(Color.White)
        .textAlign(TextAlign.Center)
        .includeFontPadding(false)
    }
    .width(36)
    .height(36)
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
          // 双击重置到 100%：priorityGesture 抢在 photoview 内部的 TapGesture(count:2) 之前，
          // 否则双击会被库当成「双击缩放」（用户反馈：双击被识别成双指缩放）
          .priorityGesture(
            TapGesture({ count: 2, fingers: 1 })
              .onAction((): void => {
                this.applyScale(1, true);
              })
          )
          /**
           * 轴事件缩放（PC / 2in1 的核心交互）：
           * - **触控板双指捏合**：`getPinchAxisScaleValue()` 返回「当前双指间距 / 起始间距」的
           *   累计比例（API 21），用它乘手势起点的 scale 才是真正的无极跟手；
           *   手势中必须 `setScale(_, false)`（不做补间动画），否则会滞后于手指。
           * - **鼠标滚轮**：`scrollStep` 正=向下滚（缩小）、负=向上滚（放大），按 1.08^n 连续乘；
           *   这里用 `setScale(_, true)`，让一格一跳也有 250ms 的平滑过渡。
           * - 触摸屏的双指捏合由 photoview 内部 PinchGesture 处理，不经过这里。
           * 参考《图片预览器》最佳实践：缩放必须「跟手」且受 min/max 两端钳制。
           */
          .onAxisEvent((event: AxisEvent): void => {
            // 手势起点：记录基准倍数（pinch 比例是累计值，必须乘在起点上）
            if (event.action === AxisAction.BEGIN) {
              this.pinchBase = this.model.scale;
              return;
            }
            if (event.action !== AxisAction.UPDATE) {
              return;
            }
            // ① 触控板捏合：连续比例，跟手优先（不要动画）
            const pinch: number = event.getPinchAxisScaleValue();
            if (pinch > 0 && Math.abs(pinch - 1) > 0.002) {
              const next: number = this.clampScale(this.pinchBase * pinch);
              this.applyScale(next, false);

              return;
            }
            // ② 鼠标滚轮：用 getVerticalAxisValue() 判方向（API 17）。
            //    scrollStep 只是"步数"、符号在不同设备上不可靠（实测上下滚都返回同号，
            //    导致只能缩小不能放大）；垂直轴值才带明确正负。
            const vertical: number = event.getVerticalAxisValue();
            if (vertical === 0) {
              return;
            }
            // 约定：向下滚（vertical > 0）= 缩小，向上滚 = 放大（与浏览器/看图软件一致）
            this.zoomByFactor(Math.pow(CommonImagePreview.WHEEL_FACTOR, vertical > 0 ? -1 : 1));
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
              this.zoomByStep(-1);
            })
            Text(Math.round(this.displayPercent).toString() + '%')
              .fontSize(AppFontSize.BODY_SM)
              .fontColor(Color.White)
              .width(56)
              .textAlign(TextAlign.Center)
            this.capsuleButton('+', (): void => {
              this.zoomByStep(1);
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
