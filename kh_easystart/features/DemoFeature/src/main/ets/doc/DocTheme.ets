import { MarkdownController } from '@luvi/lv-markdown-in';
import { pasteboard } from '@kit.BasicServicesKit';
import { UiThemeManager } from '@quizzyjoy/vitalui';
import { AppFontSize, AppRadius, AppSpacing } from '@quizzyjoy/foundation';

/**
 * 把 Markdown 组件的样式接到工程主题上，并注册「代码复制 / 图片点击预览」两个交互回调。
 *
 * 三方库自带一套默认配色与排版，若不管它，切主题时正文不会跟着变——这正是"三方 UI 必须做主题隔离"
 * 的典型场景：库的样式 API 是入口，我们的 `UiThemeManager` 是唯一取色来源。
 *
 * v1.0.2（S3）改了三件事：
 * 1. **正文尺寸排版**：补 `setTextLineHeight`（此前没设，正文行距贴得过紧）、标题六级字号/行高、
 *    图片宽度上限与圆角、列表点大小、引用块内边距——长文（最长 35KB）在手机上一屏信息密度更可读；
 * 2. **代码块复制**：库从 v3.1.0 起因隐私政策移除了内置剪贴板写入，必须
 *    `setCodeBlockActionAreaVisible(true)` 打开操作区 + `setCodeCopyListener` 由应用自己写剪贴板；
 * 3. **图片点击预览**：`setImageClickListener` 返回 true 拦截库默认行为，交给页面用
 *    `CommonImagePreview` 全屏展示（双指缩放）。
 */
export class DocTheme {
  /** 正文基准字号（vp/fp 由库按 fontsize 处理，这里跟随工程 BODY 令牌）。 */
  private static readonly BODY_SIZE: string | number = AppFontSize.BODY;
  /** 正文行高：BODY(约 15~16) 的 1.7 倍，长文可读性优先。 */
  private static readonly BODY_LINE_HEIGHT: number = 27;
  /** 标题六级字号（H1~H6），逐级收窄，避免正文里 H3 与正文同号。 */
  private static readonly TITLE_SIZES: [string | number, string | number, string | number,
    string | number, string | number, string | number] = [30, 25, 21, 19, 17, 16];
  private static readonly TITLE_LINE_HEIGHTS: [string | number, string | number, string | number,
    string | number, string | number, string | number] = [42, 36, 31, 29, 27, 25];

  /** 依据当前主题生成控制器样式。切主题后需重新调用一次。 */
  static style(theme: UiThemeManager): MarkdownController {
    const controller: MarkdownController = new MarkdownController();
    controller
      // —— 颜色（跟随主题） ——
      .setTitleColor($r('app.color.app_text_primary'))
      .setTextColor($r('app.color.app_text_primary'))
      .setInlineCodeColor(theme.brandColor())
      .setInlineCodeBackgroundColor(theme.brandSoftColor())
      .setInlineCodeBackgroundRadius(AppRadius.SM)
      .setQuoteTextColor($r('app.color.app_text_secondary'))
      .setQuoteBorderColor(theme.brandColor())
      .setQuoteBackgroundColor(theme.brandSoftColor())
      .setQuoteBorderRadius(AppRadius.MD)
      .setCodeBlockBorderRadius(AppRadius.MD)
      .setImageBorderRadius(AppRadius.MD)
      .setHyperlinkTextColor(theme.brandColor())
      .setTableOuterBorderColor($r('app.color.app_divider'))
      .setTableInnerBorderColor($r('app.color.app_divider'))
      .setTableTitleBackgroundColor($r('app.color.app_bg_page_deep'))
      .setTableBackgroundColor($r('app.color.app_bg_card'))
      .setTableInterleaveBackgroundColor($r('app.color.app_bg_page_deep'))
      // 表头文字色必须显式设：库默认色在深色主题下与表头底色同色系，实测几乎看不见
      .setTableTitleTextColor($r('app.color.app_text_primary'))
      .setTableBorderRadius(AppRadius.MD)
      .setTableAlign(FlexAlign.Start)
      // —— 正文尺寸与行距（S3 布局优化） ——
      .setTextSize(DocTheme.BODY_SIZE)
      .setTextLineHeight(DocTheme.BODY_LINE_HEIGHT)
      .setTitleSize(DocTheme.TITLE_SIZES)
      .setTitleLineHeight(DocTheme.TITLE_LINE_HEIGHTS)
      .setUlPointSize(4)
      .setQuotePadding({
        left: AppSpacing.MD,
        right: AppSpacing.MD,
        top: AppSpacing.SM,
        bottom: AppSpacing.SM
      })
      // —— 图片：铺满正文宽度，纵向自适应 ——
      .setImageWidth('100%')
      .setImageMaxWidth('100%')
      // —— 代码块：打开操作区（复制按钮），点击由 listener 接管 ——
      .setCodeBlockActionAreaVisible(true);
    // 表格文字色：setTableNormalTextColor / setTableInterleaveTextColor 返回 void，不能进链式调用，链尾单独补
    controller.setTableNormalTextColor($r('app.color.app_text_primary'));
    controller.setTableInterleaveTextColor($r('app.color.app_text_primary'));
    return controller;
  }

  /**
   * 注册两个交互回调（必须在 Markdown 绑定 controller 之后调用）。
   *
   * @param onImageClick 图片被点击时回调原始 src（由页面决定是否预览、怎么加载）
   * @param onCopied 代码复制结果回调（true = 已写入剪贴板）
   */
  static bind(controller: MarkdownController, onImageClick: (src: string) => void,
    onCopied: (ok: boolean) => void): void {
    controller.setCodeCopyListener((text: string): void => {
      DocTheme.copyToClipboard(text).then((ok: boolean): void => {
        onCopied(ok);
      });
    });
    controller.setImageClickListener((src: string): boolean => {
      onImageClick(src);
      // 返回 true：拦截库默认行为，由我们自己的预览组件接管
      return true;
    });
  }

  /**
   * 预览层专用样式：在正文样式基础上把**字号/行高/列表点/标题六级**整体乘 `scale`。
   *
   * 为什么必须放大字号而不是只放大容器：实测（Pura X Max bp=lg）旧实现把容器拉到 1400vp，
   * 但字号仍是正文 16vp，表格按内容自适应、宽度不随容器增长 → 打开预览观感与正文一致，
   * 大屏上反而因为周围留白更多而"视觉变小"。放大字号才能让表格列真正变宽、代码真正变大。
   */
  static styleForPreview(theme: UiThemeManager, scale: number): MarkdownController {
    const k: number = scale > 0.8 ? scale : 1;
    const body: number = Math.round(AppFontSize.BODY * k);
    const line: number = Math.round(DocTheme.BODY_LINE_HEIGHT * k);
    const titles: [number, number, number, number, number, number] = [
      Math.round(30 * k), Math.round(25 * k), Math.round(21 * k),
      Math.round(19 * k), Math.round(17 * k), Math.round(16 * k)
    ];
    const titleLines: [number, number, number, number, number, number] = [
      Math.round(42 * k), Math.round(36 * k), Math.round(31 * k),
      Math.round(29 * k), Math.round(27 * k), Math.round(25 * k)
    ];
    const controller: MarkdownController = DocTheme.style(theme);
    controller
      .setTextSize(body)
      .setTextLineHeight(line)
      .setTitleSize(titles)
      .setTitleLineHeight(titleLines)
      .setUlPointSize(Math.round(4 * k))
      // 预览只读：不需要复制/放大操作区
      .setCodeBlockActionAreaVisible(false)
      .setTableOuterBorderWidth(1)
      .setTableInnerBorderWidth(1)
      .setTableBackgroundColor($r('app.color.app_bg_card'))
      .setTableInterleaveBackgroundColor($r('app.color.app_bg_page_deep'));
    controller.setTableNormalTextColor($r('app.color.app_text_primary'));
    controller.setTableInterleaveTextColor($r('app.color.app_text_primary'));
    controller.setTableTitleTextColor($r('app.color.app_text_primary'));
    return controller;
  }

  /** 写入系统剪贴板（库已移除内置实现，需应用自行调用 pasteboard）。 */
  static async copyToClipboard(text: string): Promise<boolean> {
    try {
      const data: pasteboard.PasteData =
        pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await pasteboard.getSystemPasteboard().setData(data);
      return true;
    } catch (err) {
      return false;
    }
  }

  /** 正文两侧留白（与页面 padding 一致，避免表格贴边）。 */
  static padding(): Padding {
    return { left: AppSpacing.XS, right: AppSpacing.XS };
  }
}
