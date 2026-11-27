import { Markdown, MarkdownController } from '@luvi/lv-markdown-in';
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { webview } from '@kit.ArkWeb';
import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken, Logger } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { CommonImagePreview, CommonToast } from '@easystart/app-component';
import { DocMeta } from '../doc/DocTypes';
import { DocRepository } from '../doc/DocRepository';
import { DocTheme } from '../doc/DocTheme';
import {
  DOC_PREVIEW_CODE, DOC_PREVIEW_IMAGE, DOC_PREVIEW_NONE, DOC_PREVIEW_TABLE, DOC_PREVIEW_WEB,
  docPreviewPadding, docPreviewScale
} from '../doc/DocPreview';

/**
 * 学习 Tab · 文档详情（v1.0.2 · S4：预览层重构）。
 *
 * 针对实测三问题的修正：
 * 1. **容器与内容同时放大** —— 容器吃满弹层可用宽（`previewContentW()`，无 720 下限/1400 上限），
 *    同时字号乘 `docPreviewScale(bp)`（手机 1.35 / 折叠 1.3 / 大屏 1.25 / PC 1.15），
 *    由父组件的 `previewCtl` 一次性按断点创建（**不能**在弹层里重建：三方 Markdown 首帧就绑定 controller，
 *    替换后不重新绑定，实测表现为「弹层标题正常、内容空白」）；
 * 2. **表格用 Markdown 渲染**（`mode:'text'`），不是纯文本源码；
 * 3. **复制恢复为复制**（旧版重复注册 `setCodeCopyListener` 把复制劫持成打开预览，要两次点击才复制）。
 *
 * 结构上表格/代码视图必须写在本组件的 `@Builder` 里（与正文同一个渲染上下文），
 * 放进子组件的 `@Builder` 会渲染空白。
 */
@ComponentV2
export struct LearnChapterView {
  @Local theme: UiThemeManager = UiThemeManager.getInstance();
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();
  /** 章节 id（路由参数）。 */
  @Param chapterId: string = '';
  @Local doc: DocMeta | undefined = undefined;
  /** 正文渲染控制器。 */
  @Local controller: MarkdownController = DocTheme.style(UiThemeManager.getInstance());
  /** 预览层控制器：按当前断点一次性算好放大倍数。 */
  @Local previewCtl: MarkdownController = DocTheme.styleForPreview(
    UiThemeManager.getInstance(), docPreviewScale(`${BreakpointManager.getInstance().breakpoint}`));

  /** 预览层状态（三视图共用 contentCover）。 */
  @Local sheetKind: string = DOC_PREVIEW_NONE;
  @Local previewPixel: PixelMap | undefined = undefined;
  @Local previewCaption: string = '';
  /** 预览用图片文件 URI：photoview 的 Image 不吃 PixelMap，落盘后用 file:// 最稳。 */
  @Local previewUri: string = '';
  @Local tableMd: string = '';
  @Local codeText: string = '';
  @Local codeLang: string = '';
  /** 链接预览：URL + 标题 + 内置 Web 控制器。 */
  @Local webUrl: string = '';
  @Local webTitle: string = '';
  private webCtl: webview.WebviewController = new webview.WebviewController();
  /** 弹层可用尺寸（onAreaChange 回填），决定内容宽与图片舞台。 */
  @Local stageW: number = 0;
  @Local stageH: number = 0;

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  private hostContext(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  /** 预览放大倍数：用于提示文案与代码字号。 */
  private scaleValue(): number {
    return docPreviewScale(this.bp());
  }

  private padValue(): number {
    return docPreviewPadding(this.bp());
  }

  /**
   * 预览内容宽：吃满弹层可用宽；大屏封顶 1080（一行过长反而难读）。
   * 关键：**不设 720 下限**——旧实现的下限让大屏弹层只比正文宽一点点，观感等于没放大。
   */
  private previewContentW(): number {
    const stage: number = this.stageW > 0 ? this.stageW : 360;
    const avail: number = stage - this.padValue() * 2;
    const cap: number = this.bp() === 'lg' || this.bp() === 'xl' ? 1080 : 760;
    const w: number = Math.min(cap, avail);
    return w > 240 ? w : 240;
  }

  aboutToAppear(): void {
    this.resolveDoc();
    DocTheme.bind(this.controller,
      (src: string): void => {
        this.openImage(src);
      },
      (ok: boolean): void => {
        this.toast(ok ? '代码已复制' : '复制失败');
      });
    // 超链接：拦截后用内置 Web 组件在 sheet 内全屏打开（库自带的 WebDialog 只给半屏，大屏上太小）
    this.controller.setHyperlinkClickListener((title: string, src: string): boolean => {
      Logger.error('0x1001', 'LearnChapter', 'link click src=[' + src + '] title=[' + title + ']');
      this.webUrl = src;
      this.webTitle = title.length > 0 ? title : src;
      this.sheetKind = DOC_PREVIEW_WEB;
      return true;
    });
    this.controller.setTableExpandClickListener((rawTable: string): void => {
      Logger.error('0x1001', 'LearnChapter', 'table expand len=' + rawTable.length);
      this.tableMd = rawTable;
      this.sheetKind = DOC_PREVIEW_TABLE;
    });
  }

  private async resolveDoc(): Promise<void> {
    const docs: DocMeta[] = await DocRepository.loadIndex(this.hostContext());
    this.doc = DocRepository.find(docs, this.chapterId);
    const hit: boolean = this.doc !== undefined;
    const path: string = this.doc === undefined ? '<none>' : this.doc.path;
    Logger.error('0x1001', 'LearnChapter',
      'chapterId=[' + this.chapterId + '] hit=' + hit + ' docs=' + docs.length + ' path=[' + path + ']');
  }

  private toast(message: string): void {
    try {
      CommonToast.info(message);
    } catch (err) {
      Logger.error('0x1001', 'LearnChapter', 'toast failed');
    }
  }

  private rawPathOf(src: string): string {
    const trimmed: string = src.trim();
    const quoted: RegExpMatchArray | null = trimmed.match(/\$rawfile\("([^"]+)"\)/);
    if (quoted !== null && quoted.length > 1) {
      return quoted[1].trim();
    }
    if (trimmed.startsWith('docs/')) {
      return trimmed;
    }
    return '';
  }

  private captionOf(rawPath: string): string {
    const parts: string[] = rawPath.split('/');
    if (parts.length === 0) {
      return '图片';
    }
    return parts[parts.length - 1];
  }

  private async openImage(src: string): Promise<void> {
    const rawPath: string = this.rawPathOf(src);
    Logger.error('0x1001', 'LearnChapter', 'imageClick src=[' + src + '] raw=[' + rawPath + ']');
    if (rawPath.length === 0) {
      this.toast('该图片暂不支持预览');
      return;
    }
    try {
      const bytes: Uint8Array = await this.hostContext().resourceManager.getRawFileContent(rawPath);
      const source: image.ImageSource = image.createImageSource(bytes.buffer as ArrayBuffer);
      const pixel: image.PixelMap = await source.createPixelMap();
      this.previewPixel = pixel;
      this.previewCaption = this.captionOf(rawPath);
      // photoview 内部 Image 不认 PixelMap（onComplete 不触发），落成缓存文件后用 file:// URI
      const uri: string = await this.writePreviewFile(pixel);
      this.previewUri = uri;
      this.sheetKind = DOC_PREVIEW_IMAGE;
    } catch (err) {
      Logger.error('0x1001', 'LearnChapter', 'image decode failed: ' + rawPath);
      this.toast('图片加载失败');
    }
  }

  /** 把预览图写到缓存目录，返回 file:// URI（photoview 只稳定支持 URI/Resource）。 */
  private async writePreviewFile(pixel: image.PixelMap): Promise<string> {
    const ctx: common.UIAbilityContext = this.hostContext();
    let uri: string = '';
    try {
      const packer: image.ImagePacker = image.createImagePacker();
      const opts: image.PackingOption = { format: 'image/webp', quality: 90 };
      const buf: ArrayBuffer = await packer.packing(pixel, opts);
      const path: string = ctx.cacheDir + '/doc-preview.webp';
      const file: fileIo.File = fileIo.openSync(path,
        fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      fileIo.writeSync(file.fd, buf);
      fileIo.closeSync(file);
      uri = 'file://' + path;
      Logger.error('0x1001', 'LearnChapter', 'preview file=' + uri + ' bytes=' + buf.byteLength);
    } catch (err) {
      Logger.error('0x1001', 'LearnChapter', 'writePreviewFile failed: ' + err);
    }
    return uri;
  }

  private closePreview(): void {
    this.sheetKind = DOC_PREVIEW_NONE;
    this.previewPixel = undefined;
    this.previewUri = '';
    this.tableMd = '';
    this.codeText = '';
    this.codeLang = '';
    this.webUrl = '';
    this.webTitle = '';
  }

  /**
   * 弹层公共头部：类型 + 放大倍数提示。
   * 关闭不在这里画 —— `bindSheet` 已配 `showClose: true`，自绘 X 会与系统按钮重叠打架。
   */
  @Builder
  sheetHeader(title: string, hint: string) {
    Column({ space: AppSpacing.XXS }) {
      Text(title)
        .fontSize(AppFontSize.TITLE_SM)
        .fontWeight(AppFontWeight.MEDIUM)
        .fontColor($r('app.color.app_text_primary'))
      Text(hint)
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_tertiary'))
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding({ left: this.padValue(), right: this.padValue(), top: AppSpacing.MD })
  }

  /** 表格预览：Markdown 渲染 + 放大字号 + 弹层可用宽 + 双向滚动。 */
  @Builder
  tableSheet() {
    Column({ space: AppSpacing.SM }) {
      this.sheetHeader('表格预览',
        '正文放大 ' + Math.round(this.scaleValue() * 100).toString() + '% · 可横向滚动查看完整列')
      Scroll() {
        Scroll() {
          Column() {
            Markdown({
              controller: this.previewCtl,
              text: this.tableMd,
              mode: 'text'
            })
              .width(this.previewContentW())
          }
          .width(this.previewContentW())
          .alignItems(HorizontalAlign.Start)
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Auto)
        .edgeEffect(EdgeEffect.Spring)
        .align(Alignment.TopStart)
        .width('100%')
        .height('100%')
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Auto)
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
      .padding({ left: this.padValue(), right: this.padValue() })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .onAreaChange((_old: Area, area: Area): void => {
      this.stageW = Number(area.width);
      this.stageH = Number(area.height);
    })
  }

  /** 代码预览：等宽 + 行号 + 放大字号 + 横向滚动 + 复制。 */
  @Builder
  codeSheet() {
    Column({ space: AppSpacing.SM }) {
      this.sheetHeader(this.codeLang.length > 0 ? ('代码预览 · ' + this.codeLang) : '代码预览',
        '正文放大 ' + Math.round(this.scaleValue() * 100).toString() + '% · 长行自动换行')
      Scroll() {
        Text(this.numberedCode())
          .width(this.previewContentW())
          .fontSize(AppFontSize.BODY * this.scaleValue())
          .lineHeight(AppFontSize.BODY * this.scaleValue() * 1.55)
          .fontFamily('HarmonyOS Sans Mono')
          // 长行自动换行（不再靠横向滚动）：预览的意义是"看清整段"，不是左右拖
          .wordBreak(WordBreak.BREAK_ALL)
          .copyOption(CopyOptions.LocalDevice)
          .padding({ right: AppSpacing.MD })
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Auto)
      .align(Alignment.TopStart)
      .layoutWeight(1)
      .width('100%')
      .padding({ left: this.padValue(), right: this.padValue() })

      Button('复制这段代码')
        .fontSize(AppFontSize.BODY_SM)
        .height(40)
        .width('100%')
        .margin({ left: this.padValue(), right: this.padValue(), bottom: AppSpacing.MD })
        .backgroundColor($r('app.color.qj_brand'))
        .fontColor($r('app.color.app_text_on_brand'))
        .borderRadius(AppRadius.FULL)
        .onClick((): void => {
          DocTheme.copyToClipboard(this.codeText).then((ok: boolean): void => {
            this.toast(ok ? '代码已复制' : '复制失败');
          });
        })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .onAreaChange((_old: Area, area: Area): void => {
      this.stageW = Number(area.width);
      this.stageH = Number(area.height);
    })
  }

  /** 给代码加行号（等宽对齐）。 */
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

  /** 链接预览：内置 Web 组件全屏，sheet 宽度吃满（库自带 WebDialog 只给半屏，大屏上太小）。 */
  @Builder
  webSheet() {
    Column({ space: AppSpacing.SM }) {
      this.sheetHeader('网页预览', this.webTitle)
      Web({ src: this.webUrl, controller: this.webCtl })
        .width('100%')
        .layoutWeight(1)
        .javaScriptAccess(false)
        .domStorageAccess(false)
        .backgroundColor($r('app.color.app_bg_page'))
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
  }

  /** 统一弹层：图片 / 表格 / 代码 / 网页。 */
  @Builder
  docSheet() {
    if (this.sheetKind === DOC_PREVIEW_IMAGE) {
      CommonImagePreview({
        pixelMap: this.previewPixel,
        uri: this.previewUri,
        caption: this.previewCaption,
        onClose: (): void => {
          this.closePreview();
        }
      })
    } else if (this.sheetKind === DOC_PREVIEW_TABLE) {
      this.tableSheet()
    } else if (this.sheetKind === DOC_PREVIEW_WEB) {
      this.webSheet()
    } else {
      this.codeSheet()
    }
  }

  build() {
    Scroll() {
      Column({ space: DesignToken.sectionSpacing() }) {
        if (this.doc === undefined) {
          Text('未找到该文档，请返回学习 Tab 重新选择。')
            .fontSize(AppFontSize.BODY)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
        } else {
          Markdown({
            controller: this.controller,
            mode: 'rawfile',
            rawfilePath: this.doc.path,
            context: this.hostContext()
          })
            .width('100%')
            .padding(DocTheme.padding())
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: 720 })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.LG,
        bottom: Math.max(this.windowAdapter.bottomAvoidVp, 0) + AppSpacing.LG
      })
    }
    .width('100%')
    .height('100%')
    .align(Alignment.Top)
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
    .bindSheet(this.sheetKind !== DOC_PREVIEW_NONE, this.docSheet(), {
      height: '100%',
      width: '100%',
      dragBar: false,
      showClose: true,
      backgroundColor: $r('app.color.app_bg_page'),
      onDisappear: (): void => {
        this.closePreview();
      }
    })
  }
}
