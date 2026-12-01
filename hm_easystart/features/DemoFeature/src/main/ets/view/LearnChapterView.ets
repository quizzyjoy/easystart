import { Markdown, MarkdownController } from '@luvi/lv-markdown-in';
import { common } from '@kit.AbilityKit';
import componentUtils from '@ohos.arkui.componentUtils';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken, Logger } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { CommonToast } from '@easystart/app-component';
import { DocMeta } from '../doc/DocTypes';
import { DocRepository } from '../doc/DocRepository';
import { DocTheme } from '../doc/DocTheme';
import {
  DOC_PREVIEW_CODE, DOC_PREVIEW_NONE, DOC_PREVIEW_TABLE,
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
  /**
   * 打开图片预览（图片走入口层的 HdsNavDestination，不再用 bindSheet）。
   * 由宿主传入：`(uri, caption) => pathStack.pushPath({ name: 'docImage', param })`。
   */
  @Param onOpenImage: (uri: string, caption: string) => void =
    (_uri: string, _caption: string): void => {
    };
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
  /** 弹层可用尺寸（onAreaChange 回填），决定内容宽与图片舞台。 */
  @Local stageW: number = 0;
  @Local stageH: number = 0;
  /** 正文 Scroll 控制器：目录内链跳转用。 */
  private contentScroller: Scroller = new Scroller();
  /** Scroll 容器顶部的屏幕 Y（onAreaChange 回填），把锚点的屏幕坐标换算成内容坐标。 */
  @Local scrollTopY: number = 0;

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
    // 超链接：内链（`#锚点`）滚到对应标题；外链交给系统浏览器（用户 2026-12-01 裁定）
    this.controller.setHyperlinkClickListener((title: string, src: string,
      anchorInfo?: componentUtils.ComponentInfo): boolean => {
      Logger.error('0x1001', 'LearnChapter', 'link click src=[' + src + '] title=[' + title + ']');
      // 目录内链：库已经解析出目标标题的组件信息（anchorInfo），据此把外层 Scroll 滚过去。
      // 注意 src 可能形如 `#背景：播控断在应用切走那一刻`，也可能只有 anchorInfo 无 src。
      if (src.startsWith('#') || anchorInfo !== undefined) {
        this.scrollToAnchor(anchorInfo);
        return true;
      }
      this.openExternally(src);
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
      // 图片预览交给入口层：push 一个 docImage 的 HdsNavDestination（自带返回箭头与转场）
      this.onOpenImage(uri, this.previewCaption);
    } catch (err) {
      Logger.error('0x1001', 'LearnChapter', 'image decode failed: ' + rawPath);
      this.toast('图片加载失败');
    }
  }

  /** 用系统浏览器打开链接（替代原来的应用内网页预览）。 */
  private openExternally(url: string): void {
    if (url.length === 0) {
      return;
    }
    this.hostContext().openLink(url, { appLinkingOnly: false }).catch((): void => {
      this.toast('无法打开链接');
    });
  }

  /**
   * 目录内链跳转（真实滚动定位）。
   *
   * 库的 `setHyperlinkClickListener` 第三参 `anchorInfo` 是**目标标题组件**的 `ComponentInfo`：
   * `screenOffset` 是它在屏幕坐标系里的 Y（库已经替我们解析完 `#锚点` → 对应标题）。
   * 换算成外层 Scroll 的内容坐标：
   *   targetY = 当前滚动偏移 + (锚点屏幕Y − Scroll 容器顶部屏幕Y)
   * 然后用 `scrollTo` 带 300ms 动画平滑滚过去。
   */
  private scrollToAnchor(anchorInfo?: componentUtils.ComponentInfo): void {
    if (anchorInfo === undefined) {
      this.toast('该章节暂不支持跳转');
      return;
    }
    try {
      const cur: number = this.contentScroller.currentOffset().yOffset;
      // scrollTopY 由 Scroll 的 onAreaChange 回填（Scroll 容器自身在屏幕上的 Y）
      const delta: number = anchorInfo.screenOffset.y - this.scrollTopY;
      // 校准结论（实测三步定死）：
      //   scrollTo(1431.63) 的实际落点 = 1431.63（diff≈0，没有系统偏移），
      //   但视口顶部显示的是章节**第一段正文**，不是章节标题 —— 说明库给的 `anchorInfo`
      //   指向"标题后第一个文本块"，标题本身还在它上方约 40vp。
      //   退 80vp = 40（标题高度）+ 40（呼吸），标题正好落到视口顶部。
      const target: number = Math.max(0, cur + delta - 80);
      this.contentScroller.scrollTo({ xOffset: 0, yOffset: target, animation: { duration: 300, curve: Curve.EaseOut } });
      Logger.error('0x1001', 'LearnChapter',
        'anchor jump cur=' + cur + ' screenY=' + anchorInfo.screenOffset.y + ' top=' + this.scrollTopY +
          ' target=' + target);
      // 动画结束后回读实际偏移：用来校准 target 与实际落点的偏差（调试期保留）
      setTimeout((): void => {
        const actual: number = this.contentScroller.currentOffset().yOffset;
        Logger.error('0x1001', 'LearnChapter', 'anchor actual=' + actual + ' target=' + target +
          ' diff=' + (actual - target));
      }, 600);
    } catch (err) {
      Logger.error('0x1001', 'LearnChapter', 'scrollToAnchor failed: ' + err);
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

  /** 统一弹层：表格 / 代码（图片走入口层的 HdsNavDestination，链接走系统浏览器）。 */
  @Builder
  docSheet() {
    if (this.sheetKind === DOC_PREVIEW_TABLE) {
      this.tableSheet()
    } else {
      this.codeSheet()
    }
  }

  build() {
    Scroll(this.contentScroller) {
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
    // 记录 Scroll 容器顶部在屏幕上的 Y：目录内链的 anchorInfo.screenOffset 是屏幕坐标，
    // 要减掉这个基准才能换算成「内容坐标系里的偏移」。
    .onAreaChange((_old: Area, now: Area): void => {
      // globalPosition.y 是 Length（number | string），统一转成 number
      this.scrollTopY = Number(now.globalPosition.y);
    })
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
