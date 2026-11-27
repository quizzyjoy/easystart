import { Markdown, MarkdownController } from '@luvi/lv-markdown-in';
import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, Logger } from '@quizzyjoy/foundation';
import { DocTheme } from './DocTheme';

/**
 * 文档预览层（v1.0.2 · S4 重构）。
 *
 * 设计原则（针对实测暴露的三个问题）：
 * 1. **容器与内容同时放大** —— 旧实现只把容器拉到 720~1400vp，字号仍是正文 BODY，
 *    结果"弹层开了但字一样大"；本层把字号/行高/内边距统一乘 `docPreviewScale(bp)`，
 *    容器再吃满弹层可用区域，两者一起放大才有预览意义。
 * 2. **表格必须用 Markdown 渲染** —— 旧实现表格走了 `Markdown(mode:'text')` 但宽度被
 *    `previewWidth()` 卡住，大屏上反而比正文窄；本层宽 = `弹层可用宽 − padding`（不设 720 下限、
 *    不设 1400 上限），配合放大字号让列自然撑开，仍可横向滚动。
 * 3. **大屏不能比原文小** —— 图片按"舞台可用区域 + 初始 zoom=1（Contain 铺满）"呈现，
 *    并提供 −/+/适应 工具条（触摸与鼠标都能用；PC 上滚轮事件在 ArkUI 里不可靠，工具条更稳）。
 *
 * 链接预览不在本层：走库内置 `WebDialogController.openBindSheet(url, title)`（内置 WebView 弹层）。
 */
export const DOC_PREVIEW_NONE: string = '';
export const DOC_PREVIEW_IMAGE: string = 'image';
export const DOC_PREVIEW_TABLE: string = 'table';
export const DOC_PREVIEW_CODE: string = 'code';
/** 链接网页预览（拦截超链接后用内置 Web 组件全屏展示）。 */
export const DOC_PREVIEW_WEB: string = 'web';

/** 内容放大倍数：手机 1.35、折叠/平板 1.25、PC 1.15（屏幕越大越接近 1，避免字大到溢出）。 */
export function docPreviewScale(bp: string): number {
  if (bp === 'sm') {
    return 1.4;
  }
  if (bp === 'md') {
    return 1.45;
  }
  if (bp === 'lg') {
    return 1.5;
  }
  return 1.5;
}

/** 预览层内边距：小屏紧凑，大屏留白（内容靠 maxWidth 居中，不铺满到 2000vp 造成"字更小"的错觉）。 */
export function docPreviewPadding(bp: string): number {
  if (bp === 'sm') {
    return AppSpacing.MD;
  }
  if (bp === 'md') {
    return AppSpacing.LG;
  }
  return AppSpacing.XXL;
}

/**
 * 预览区底部安全留白：contentCover 盖住整个屏幕，
 * 需要自己避让手势条/任务栏，否则最后一行压在系统条下面。
 */
export const DOC_PREVIEW_BOTTOM_SAFE: number = AppSpacing.XL;

@ComponentV2
export struct DocPreviewLayer {
  /** 预览类型（image / table / code）。 */
  @Param kind: string = DOC_PREVIEW_NONE;
  /** 图片位图（已由页面从 rawfile 解码）。 */
  @Param pixel: PixelMap | undefined = undefined;
  /** 图片说明：优先用 md 里的 alt。 */
  @Param caption: string = '';
  /** 表格：原始表格 Markdown（交给 Markdown 渲染，不是纯文本）。 */
  @Param tableMd: string = '';
  /** 代码：完整文本 + 语言名（用于标题栏）。 */
  @Param codeText: string = '';
  @Param codeLang: string = '';
  /** 当前断点（sm/md/lg/xl），决定放大倍数与留白。 */
  @Param bp: string = 'sm';
  /** 关闭回调。 */
  @Event onClose: () => void = (): void => {
  };

  /** 图片舞台实际尺寸（onAreaChange 回填），用于显式给 Image 尺寸而不是靠 100% 推断。 */
  @Local stageW: number = 0;
  @Local stageH: number = 0;
  @Local zoomValue: number = 1;
  /**
   * 预览专用 Markdown 控制器：由父组件按断点创建后传入。
   * 不能在本组件 aboutToAppear 里重建——三方 Markdown 在首帧就把 controller 绑定进内部状态，
   * 之后替换 controller 不会重新绑定，实测表现为「弹层标题正常、内容空白」。
   */
  @Param previewCtl: MarkdownController = DocTheme.styleForPreview(UiThemeManager.getInstance(), 1.25);

  private static readonly MIN_ZOOM: number = 1;
  private static readonly MAX_ZOOM: number = 4;


  private scaleValue(): number {
    return docPreviewScale(this.bp);
  }

  private padValue(): number {
    return docPreviewPadding(this.bp);
  }

  /** 表格/代码的内容宽：吃满弹层可用宽；大屏封顶 1080 避免一行过长难以扫视。 */
  private contentWidth(): number {
    const stage: number = this.stageW > 0 ? this.stageW : 360;
    const avail: number = stage - this.padValue() * 2;
    const cap: number = this.bp === 'lg' || this.bp === 'xl' ? 1080 : 760;
    const w: number = Math.min(cap, avail);
    return w > 240 ? w : 240;
  }

  /** 顶部标题栏：类型名 + 放大倍数提示 + 关闭。 */
  @Builder
  headerBar() {
    Row({ space: AppSpacing.SM }) {
      Column({ space: AppSpacing.XXS }) {
        Text(this.titleOf())
          .fontSize(AppFontSize.TITLE_SM)
          .fontWeight(AppFontWeight.MEDIUM)
          .fontColor($r('app.color.app_text_primary'))
        Text(this.hintOf())
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Button({ type: ButtonType.Circle }) {
        SymbolGlyph($r('sys.symbol.xmark'))
          .fontSize(AppFontSize.BODY)
          .fontColor([$r('app.color.app_text_secondary')])
      }
      .width(44)
      .height(44)
      .backgroundColor($r('app.color.app_bg_card'))
      .onClick((): void => {
        this.onClose();
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: this.padValue(), right: this.padValue(), top: AppSpacing.MD })
  }

  private titleOf(): string {
    if (this.kind === DOC_PREVIEW_IMAGE) {
      return '图片预览';
    }
    if (this.kind === DOC_PREVIEW_TABLE) {
      return '表格预览';
    }
    return this.codeLang.length > 0 ? ('代码预览 · ' + this.codeLang) : '代码预览';
  }

  private hintOf(): string {
    const pct: string = Math.round(this.scaleValue() * 100).toString() + '%';
    if (this.kind === DOC_PREVIEW_IMAGE) {
      return '双指缩放 / 工具栏调节 · 当前 ' + Math.round(this.zoomValue * 100).toString() + '%';
    }
    return '正文放大 ' + pct + ' · 可横向滚动查看完整内容';
  }

  /** 图片舞台：显式尺寸 + Contain，初始即铺满可用区域（不会小于正文）。 */
  @Builder
  imageStage() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.pixel === undefined) {
        LoadingProgress()
          .width(48)
          .height(48)
          .color($r('app.color.app_text_secondary'))
      } else {
        Image(this.pixel)
          .width(this.stageW > 0 ? this.stageW : '100%')
          .height(this.stageH > 0 ? this.stageH : '100%')
          .objectFit(ImageFit.Contain)
          .scale({ x: this.zoomValue, y: this.zoomValue })
          .gesture(
            PinchGesture()
              .onActionUpdate((event: GestureEvent): void => {
                const raw: number = this.zoomValue * event.scale;
                let clamped: number = raw;
                if (clamped < DocPreviewLayer.MIN_ZOOM) {
                  clamped = DocPreviewLayer.MIN_ZOOM;
                }
                if (clamped > DocPreviewLayer.MAX_ZOOM) {
                  clamped = DocPreviewLayer.MAX_ZOOM;
                }
                this.zoomValue = clamped;
              })
          )
      }
    }
    .width('100%')
    .layoutWeight(1)
    .backgroundColor(Color.Black)
    .onAreaChange((_old: Area, area: Area): void => {
      this.stageW = Number(area.width);
      this.stageH = Number(area.height);
    })
  }

  /** 图片缩放工具条：触摸与鼠标都能用（PC 无 pinch）。 */
  @Builder
  zoomBar() {
    Row({ space: AppSpacing.MD }) {
      this.zoomButton($r('sys.symbol.minus'), (): void => {
        this.zoomValue = this.zoomValue > 1.2 ? this.zoomValue - 0.5 : 1;
      })
      Text(Math.round(this.zoomValue * 100).toString() + '%')
        .fontSize(AppFontSize.BODY_SM)
        .fontColor(Color.White)
        .width(56)
        .textAlign(TextAlign.Center)
      this.zoomButton($r('sys.symbol.plus'), (): void => {
        this.zoomValue = this.zoomValue < DocPreviewLayer.MAX_ZOOM - 0.5 ? this.zoomValue + 0.5 : DocPreviewLayer.MAX_ZOOM;
      })
      Button('适应屏幕')
        .fontSize(AppFontSize.CAPTION)
        .height(34)
        .backgroundColor('#33FFFFFF')
        .fontColor(Color.White)
        .borderRadius(AppRadius.FULL)
        .onClick((): void => {
          this.zoomValue = 1;
        })
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ top: AppSpacing.SM, bottom: AppSpacing.SM })
    .backgroundColor('#66000000')
  }

  @Builder
  zoomButton(icon: Resource, action: () => void) {
    Button({ type: ButtonType.Circle }) {
      SymbolGlyph(icon)
        .fontSize(AppFontSize.BODY)
        .fontColor([Color.White])
    }
    .width(40)
    .height(40)
    .backgroundColor('#33FFFFFF')
    .onClick((): void => {
      action();
    })
  }

  /** 表格舞台：Markdown 渲染（不是源码）+ 放大字号 + 可用宽 + 横向滚动。 */
  @Builder
  tableStage() {
    Scroll() {
      Scroll() {
        Column() {
          Markdown({
            controller: this.previewCtl,
            text: this.tableMd,
            mode: 'text'
          })
            .width(this.contentWidth())
        }
        .width(this.contentWidth())
        .alignItems(HorizontalAlign.Start)
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.TopStart)
      // 横向内层必须显式撑满：仅给 width 时高度会塌成 0，弹层里看到的就是"标题正常、内容空白"
      .width('100%')
      .height('100%')
    }
    .scrollable(ScrollDirection.Vertical)
    .scrollBar(BarState.Auto)
    .align(Alignment.TopStart)
    .layoutWeight(1)
    .width('100%')
    .padding({ left: this.padValue(), right: this.padValue() })
    .onAreaChange((_old: Area, area: Area): void => {
      this.stageW = Number(area.width);
      this.stageH = Number(area.height);
    })
  }

  /** 代码舞台：等宽 + 行号 + 放大字号 + 横向滚动。 */
  @Builder
  codeStage() {
    Scroll() {
      Scroll() {
        Text(this.numberedCode())
          .width(this.contentWidth())
          .fontSize(AppFontSize.BODY * this.scaleValue())
          .lineHeight(AppFontSize.BODY * this.scaleValue() * 1.55)
          .fontFamily('HarmonyOS Sans Mono')
          .copyOption(CopyOptions.LocalDevice)
          .padding({ right: AppSpacing.MD })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Auto)
      .edgeEffect(EdgeEffect.Spring)
      .align(Alignment.TopStart)
    }
    .scrollable(ScrollDirection.Vertical)
    .scrollBar(BarState.Auto)
    .align(Alignment.TopStart)
    .layoutWeight(1)
    .width('100%')
    .padding({ left: this.padValue(), right: this.padValue() })
  }

  /** 给代码加行号（等宽对齐），空行也占位。 */
  private numberedCode(): string {
    const lines: string[] = this.codeText.split('\n');
    const digits: number = (lines.length.toString()).length;
    const out: string[] = [];
    for (let i = 0; i < lines.length; i++) {
      let no: string = (i + 1).toString();
      while (no.length < digits) {
        no = ' ' + no;
      }
      out.push(no + '  ' + lines[i]);
    }
    return out.join('\n');
  }

  build() {
    Column() {
      this.headerBar()
      if (this.kind === DOC_PREVIEW_IMAGE) {
        Column() {
          this.imageStage()
          this.zoomBar()
        }
        .width('100%')
        .layoutWeight(1)
      } else if (this.kind === DOC_PREVIEW_TABLE) {
        this.tableStage()
      } else {
        this.codeStage()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .padding({ bottom: DOC_PREVIEW_BOTTOM_SAFE })
  }
}
