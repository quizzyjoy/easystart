import { AppFontSize, AppRadius, AppSpacing, Logger } from '@quizzyjoy/foundation';

/**
 * 全屏图片预览（[kh] 开鸿移植版：剥离三方图片预览库，改用原生 ArkUI 手势 + 变换）。
 *
 * ### 为什么重写
 * 主线 `hm_easystart` 用一个三方图片预览模块（`@ohos.` 前缀的独立 har）承载缩放/平移/旋转。
 * OpenHarmony 6.1.0(23) 的 `ets/api` 下没有该模块（多媒体侧只有「动态照片」相关的视图模块），
 * 其 import 直接报 `Cannot find module`，连带其组件的构造调用报
 * `does not meet UI component syntax`。
 * 本版用 `Image` + `PinchGesture` / `PanGesture` / `TapGesture(count: 2)` 自绘，对外零改动。
 *
 * ### 交互映射（手势 → 状态 → 视觉）
 * | 输入 | 回调 | 状态 | 视觉 |
 * |---|---|---|---|
 * | 双指捏合 | `PinchGesture.onActionStart/Update/End` | `pinchBase × event.scale` → `zoomScale`（0.5~5 钳制） | `Image.scale({x,y})` |
 * | 单指拖拽（放大后） | `PanGesture.onActionStart/Update/End` | `panBase + event.offset` → `panOffsetX/Y`（按 `(scale-1)×视口/2` 钳制） | 外层容器 `.translate({x,y})` |
 * | 双击 | `TapGesture({ count: 2 })`（`priorityGesture`，优先于拖拽） | `zoomScale !== 1` → 回 100%；已在 100% → 2.5x | 同上 `scale`，200ms 补间 |
 * | 底部 `−` / `+` | `zoomByStep` | 在 `ZOOM_STEPS` 档位里跳相邻档 | 200ms `animateTo` 补间 |
 * | 底部 `⤢` | `resetZoom` | `zoomScale=1`、平移归零、旋转归零 | 补间 |
 * | 底部 `⟳` | `rotateBy90` | `rotationAngle += 90`（mod 360），平移归零 | `Image.rotate({angle})` |
 *
 * ### 相比主线降级 / 不复刻的能力
 * - **[kh] 触控板捏合轴事件在 OpenHarmony 23 无对应能力，已降级为触屏捏合。**
 *   主线在原库的 `onAxisEvent` 里读 `AxisEvent.getPinchAxisScaleValue()`（触控板双指捏合）
 *   与 `getVerticalAxisValue()`（鼠标滚轮，按 `WHEEL_FACTOR` 指数缩放）——本版整块删除。
 *   OH 23 的 `onAxisEvent` / `AxisEvent` 只覆盖「轴事件分发」而无捏合比例语义，
 *   复刻会得到与手指不同步的假交互，故按《kh 移植剥离规则》降级为触屏双指捏合 + 底部档位按钮
 *   （PC 上仍可用按钮与双击缩放）。
 * - `loadAllImages`、矩阵同步（`updateMatrix` / `contentWidth` / `screenWidth`）、
 *   `setOnScaleChangeListener`、`setZoomTransitionDuration` 等原库专有特性不再复刻：
 *   缩放百分比改由 `zoomScale` 直接推导，矩阵由 ArkUI 变换链管，无需手工同步。
 * - 主线注释里「必须放在 bindSheet 里 / 图源必须是 file:// URI」两条约束源于原库的
 *   `Image.onComplete` 不触发问题；原生 `Image` 没有该限制（现网调用点在 NavDestination 里）。
 *
 * ### 布局（铺满窗口，控件悬浮）
 * ```
 * ┌──────────────────────────────────┐
 * │            图片区域               │  铺满，纯黑底（可缩放/拖拽/旋转）
 * │      ┌────────────────────┐      │
 * │      │ −  100%  +  │  ⟳  ⤢ │      │  底部：胶囊（毛玻璃 → 半透明黑）
 * │      └────────────────────┘      │
 * │         图注（caption）           │
 * └──────────────────────────────────┘
 * ```
 * 退出由宿主 NavDestination 的返回键负责（`onClose` 与主线一致：仅声明，不在此组件内部触发）。
 */
@ComponentV2
export struct CommonImagePreview {
  /** 预览图 URI（file:// 或 rawfile 路径）。 */
  @Param uri: string = '';
  /** 兼容参数：主线里原库不吃 PixelMap 故仅用于日志；原生 `Image` 支持，
   *  本版在 `uri` 为空时用它兜底渲染。 */
  @Param pixelMap: PixelMap | undefined = undefined;
  /** 图注（alt 文本；为空时显示操作提示）。 */
  @Param caption: string = '';
  /** 关闭回调：保留主线签名（调用点零改动）。宿主用 NavDestination 返回键退出。 */
  @Event onClose: () => void = (): void => {
  };

  /** 当前缩放倍数（视觉真值；`scale` 属性名与 ArkUI 通用属性冲突，故加 zoom 前缀）。 */
  @Local zoomScale: number = 1;
  /** 当前平移量（vp）。加在**外层容器**的 `translate` 上：容器未被 scale 影响，
   *  所以拖拽是 1:1 跟手的，不会出现「放大后拖一下飞很远」。 */
  @Local panOffsetX: number = 0;
  @Local panOffsetY: number = 0;
  /** 旋转角度（度，顺时针）。方法内叫 rotateBy90 —— 成员名不能叫 `rotate`。 */
  @Local rotationAngle: number = 0;
  /** 当前缩放百分比（数字）：`zoomScale × 100`，缩放后实时跟随。 */
  @Local displayPercent: number = 100;
  /** 图片解码中（显示 LoadingProgress）。 */
  @Local loading: boolean = true;
  /** 解码失败（显示提示，避免空白一片）。 */
  @Local failed: boolean = false;

  /** 视口尺寸（vp），由 `onAreaChange` 采集，用于平移边界钳制。 */
  private viewWidth: number = 0;
  private viewHeight: number = 0;
  /** 捏合起点的缩放倍数（pinch 的 event.scale 是相对手势起点的累计比例，必须乘基准）。 */
  private pinchBase: number = 1;
  /** 拖拽起点的平移量（event.offsetX/Y 同样相对手势起点）。 */
  private panBaseX: number = 0;
  private panBaseY: number = 0;

  /** 最小缩放：0.5 允许把大图缩到窗口内整体浏览（主线同值）。 */
  private static readonly MIN_ZOOM: number = 0.5;
  /** 中等档（双击放大目标）。 */
  private static readonly MEDIUM_ZOOM: number = 2.5;
  private static readonly MAX_ZOOM: number = 5;

  /**
   * 按钮缩放的**档位序列**（点 ± 跳到相邻档，不是连续乘）。
   *
   * 档位按 100% 附近的观感排布：低倍细（0.5/0.75/1）、中倍疏（1.25→2）、高倍粗（3/4/5）。
   * 主线按钮是离散档位、滚轮是连续乘性；本版滚轮（轴事件）已降级，档位序列原样保留。
   */
  private static readonly ZOOM_STEPS: number[] = [0.5, 0.75, 1, 1.25, 1.5, 2, 2.5, 3, 4, 5];

  aboutToAppear(): void {
    Logger.error('0x1001', 'ImagePreview',
      'bind uri=[' + this.uri + '] pixelMap=' + (this.pixelMap !== undefined ? 'yes' : 'no'));
    // 无图源时不挂遮罩，直接走空态（主线等价逻辑）
    if (!this.hasSource()) {
      this.loading = false;
      return;
    }
    // 只有 PixelMap 时它已解码完成，没有异步加载过程，不必等 onComplete 收遮罩
    if (this.uri.length === 0) {
      this.loading = false;
    }
  }

  /** 是否有可渲染的图源：uri 优先，pixelMap 兜底。 */
  private hasSource(): boolean {
    return this.uri.length > 0 || this.pixelMap !== undefined;
  }

  /** 原生 `Image` 的图源：uri 优先，其次 pixelMap（主线该参数仅用于日志，本版让它真正生效）。 */
  private resolveSource(): PixelMap | string {
    // 先落到局部常量再判空：避免对 `this.pixelMap` 的可选属性做窄化推断（ArkTS 对成员
    // 属性的类型收窄不如局部变量可靠）
    const pixel: PixelMap | undefined = this.pixelMap;
    if (this.uri.length === 0 && pixel !== undefined) {
      return pixel;
    }
    return this.uri;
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

  /** 平移边界：放大后可拖动的最大距离 = 溢出屏幕部分的一半（图居中缩放，两边各溢出 (scale-1)/2）。 */
  private clampPan(): void {
    if (this.zoomScale <= 1.0001) {
      this.panOffsetX = 0;
      this.panOffsetY = 0;
      return;
    }
    // 视口尺寸尚未采集到时不钳制（否则会把图钉死在中间）
    if (this.viewWidth <= 0 || this.viewHeight <= 0) {
      return;
    }
    const maxX: number = (this.zoomScale - 1) * this.viewWidth / 2;
    const maxY: number = (this.zoomScale - 1) * this.viewHeight / 2;
    this.panOffsetX = Math.max(-maxX, Math.min(maxX, this.panOffsetX));
    this.panOffsetY = Math.max(-maxY, Math.min(maxY, this.panOffsetY));
  }

  /**
   * 统一的缩放落点（按钮 / 双击 / 复位共用）。
   *
   * 变换由 ArkUI 属性链承担，这里只改状态；`animate=true` 时用外层 `animateTo` 给 200ms 补间
   * （主线用库内 `setScale(next, true)`，实测在 0.5x 处会卡死库状态机，故改外层补间——本版沿用外层补间的思路）。
   */
  private applyScale(next: number, animate: boolean): void {
    const target: number = this.clampScale(next);
    const write = (): void => {
      this.zoomScale = target;
      if (target <= 1.0001) {
        this.panOffsetX = 0;
        this.panOffsetY = 0;
      }
      this.clampPan();
    };
    if (animate) {
      animateTo({ duration: 200, curve: Curve.EaseOut }, write);
    } else {
      write();
    }
    // 百分比不做补间：200ms 内每帧 setter 会触发整组件 rebuild，实测缩放明显卡顿，直接赋值。
    this.displayPercent = Math.round(target * 100);
  }

  /**
   * 按钮缩放：在 `ZOOM_STEPS` 里跳相邻档（direction = +1 放大 / -1 缩小）。
   * 到两端就没有更远的档，直接返回（不重复触发动画，避免「点着没反应但百分比在闪」）。
   */
  private zoomByStep(direction: number): void {
    const cur: number = this.zoomScale;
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
   * 双击复位到 100%：不在 100% 就回 100%；已经在 100% 时放大到中等档（2.5x）。
   *
   * 主线用 `priorityGesture` 抢在原库内部 `TapGesture(count:2)` 之前，把「双击缩放」
   * 覆盖成这组两态；本版没有库内双击，`priorityGesture` 保留在拖拽/捏合之上，语义不变。
   */
  private toggleDoubleTapZoom(): void {
    if (Math.abs(this.zoomScale - 1) > 0.001) {
      this.applyScale(1, true);
      return;
    }
    this.applyScale(CommonImagePreview.MEDIUM_ZOOM, true);
  }

  /** 适应：回到 1x 并复位旋转（主线 resetZoom 的注释语义；主线只复位缩放，这里补齐旋转复位）。 */
  private resetZoom(): void {
    this.zoomScale = 1;
    this.panOffsetX = 0;
    this.panOffsetY = 0;
    this.rotationAngle = 0;
    this.displayPercent = 100;
  }

  /** 旋转：每次 +90°（横图、长表格转过来看）。方法名不能叫 rotate —— 与 ArkUI 通用属性同名会冲突。 */
  private rotateBy90(): void {
    this.rotationAngle = (this.rotationAngle + 90) % 360;
    // 旋转后有效可视范围变了，平移归零避免图被旋到屏幕外
    this.panOffsetX = 0;
    this.panOffsetY = 0;
  }

  /** 捏合开始：记录基准倍数。 */
  private onPinchStart(): void {
    this.pinchBase = this.zoomScale;
  }

  /** 捏合过程：跟手（不加补间），逐个 update 重算并钳制。 */
  private onPinchUpdate(event: GestureEvent): void {
    const next: number = this.clampScale(this.pinchBase * event.scale);
    this.zoomScale = next;
    this.displayPercent = Math.round(next * 100);
    this.clampPan();
  }

  /** 捏合结束：把当前倍数落成新基准。 */
  private onPinchEnd(): void {
    this.pinchBase = this.zoomScale;
    this.clampPan();
  }

  /** 拖拽开始：记录起点平移量。 */
  private onPanStart(): void {
    this.panBaseX = this.panOffsetX;
    this.panBaseY = this.panOffsetY;
  }

  /** 拖拽过程：只在放大后生效（100% 及以下不跟手移动）。 */
  private onPanUpdate(event: GestureEvent): void {
    if (this.zoomScale <= 1.0001) {
      return;
    }
    this.panOffsetX = this.panBaseX + event.offsetX;
    this.panOffsetY = this.panBaseY + event.offsetY;
    this.clampPan();
  }

  /** 拖拽结束：落成新基准。 */
  private onPanEnd(): void {
    this.panBaseX = this.panOffsetX;
    this.panBaseY = this.panOffsetY;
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

  /** 顶部贴边圆形按钮（× / ⤢ 共用；主线遗留的构建器，当前布局未挂载，保留以免丢失后续复用点）。 */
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

  /** 图片舞台：铺满 + Contain；内层管变换，外层管手势与视口测量。 */
  @Builder
  imageStage() {
    Stack({ alignContent: Alignment.Center }) {
      Stack({ alignContent: Alignment.Center }) {
        Image(this.resolveSource())
          .width('100%')
          .height('100%')
          .objectFit(ImageFit.Contain)
          // 缩放围绕组件中心（默认 50%/50%），与 pinchCenter 无关，保持「居中放大」的稳定观感
          .scale({ x: this.zoomScale, y: this.zoomScale })
          .rotate({ angle: this.rotationAngle })
          .onComplete((): void => {
            this.loading = false;
          })
          .onError((): void => {
            this.loading = false;
            this.failed = true;
            Logger.error('0x1001', 'ImagePreview', 'decode failed uri=[' + this.uri + ']');
          })
      }
      .width('100%')
      .height('100%')
      .translate({ x: this.panOffsetX, y: this.panOffsetY })
    }
    .width('100%')
    .height('100%')
    .onAreaChange((_old: Area, area: Area): void => {
      // Length 在运行时是 number(vp)；与 kh 仓既有写法保持一致
      this.viewWidth = Number(area.width);
      this.viewHeight = Number(area.height);
    })
    // 捏合（2 指）与拖拽（1 指）并行：手指数互斥，不会互相抢；双击走 priorityGesture 抢优先
    .gesture(
      GestureGroup(GestureMode.Parallel,
        PinchGesture({ fingers: 2, distance: 5 })
          .onActionStart((): void => {
            this.onPinchStart();
          })
          .onActionUpdate((event: GestureEvent): void => {
            this.onPinchUpdate(event);
          })
          .onActionEnd((): void => {
            this.onPinchEnd();
          }),
        PanGesture({ fingers: 1, direction: PanDirection.All, distance: 5 })
          .onActionStart((): void => {
            this.onPanStart();
          })
          .onActionUpdate((event: GestureEvent): void => {
            this.onPanUpdate(event);
          })
          .onActionEnd((): void => {
            this.onPanEnd();
          })
      )
    )
    .priorityGesture(
      TapGesture({ count: 2, fingers: 1 })
        .onAction((): void => {
          this.toggleDoubleTapZoom();
        })
    )
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // ── 图片区域（铺满）
      if (!this.hasSource() || this.failed) {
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
        this.imageStage()
      }

      // 解码遮罩：首帧未出时挡住黑边闪动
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

      // ── 底部悬浮：半透明胶囊 + 图注
      // [kh] 材质降级：`.backdropBlur(20)` 在 OH 23 可用但不保证有真实毛玻璃底图，胶囊本体底色已足够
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
