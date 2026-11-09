import { UIContext } from '@kit.ArkUI';
import { CommonToast } from './CommonToast';

/**
 * AppSnackBar —— 应用级轻反馈条（v3.4；kh 移植线改为 Toast 实现）。
 *
 * 【为什么在 AppComponent 而不是 VitalUI？】
 * 本类的「四档语义时长」（成功 1.5s / 警示 3s / 错误 4.5s / 信息 2s）与语义分档是
 * **本应用的反馈规范**——换一个 app 这些决策就变（VitalUI 判据：纯结构原语才进组织级库），
 * 故归 AppComponent（应用级组件公共包，§17.4 AppUI 档）。
 *
 * 【kh 移植线实现（OpenHarmony SDK 23）】
 * 原实现基于华为独占的轻反馈组件（UIDesign Kit 的 SnackBar），OpenHarmony SDK 的
 * `ets/kits/` 下无该 Kit，故改为 `promptAction.showToast`（经 UIContext 取作用域内
 * PromptAction，不用全局弃用接口）。
 *
 * **对外导出名与函数签名保持不变**，调用点零改动：
 *     AppSnackBar.success(uiContext, content, title?)
 *     AppSnackBar.warning(uiContext, content, title?)
 *     AppSnackBar.error(uiContext, content, title?)
 *     AppSnackBar.info(uiContext, content, title?)
 *
 * 能力差异（视觉降级，非业务降级）：Toast 只有一行文本，无图标、无容器配色、
 * 无关闭按钮；`title` 以「标题：内容」并入正文，四档语义时长原样保留
 * （showToast 的合法区间是 1500~10000ms，四档均落在区间内）。
 */
export class AppSnackBar {
  /** 四档语义驻留时长（ms）——本应用反馈规范：成功短驻 1.5s，错误长驻 4.5s。 */
  private static readonly DURATION_SUCCESS: number = 1500;
  private static readonly DURATION_WARNING: number = 3000;
  private static readonly DURATION_ERROR: number = 4500;
  private static readonly DURATION_INFO: number = 2000;

  /** 成功反馈（短驻留 1.5s）。 */
  static success(uiContext: UIContext, content: string, title?: string): void {
    AppSnackBar.show(uiContext, content, title, AppSnackBar.DURATION_SUCCESS);
  }

  /** 警示反馈（3s）。 */
  static warning(uiContext: UIContext, content: string, title?: string): void {
    AppSnackBar.show(uiContext, content, title, AppSnackBar.DURATION_WARNING);
  }

  /** 错误反馈（长驻留 4.5s）。 */
  static error(uiContext: UIContext, content: string, title?: string): void {
    AppSnackBar.show(uiContext, content, title, AppSnackBar.DURATION_ERROR);
  }

  /** 中性信息反馈（2s）。 */
  static info(uiContext: UIContext, content: string, title?: string): void {
    AppSnackBar.show(uiContext, content, title, AppSnackBar.DURATION_INFO);
  }

  /** 统一出口：拉起 Toast；面板服务异常时降级 CommonToast。 */
  private static show(uiContext: UIContext, content: string, title: string | undefined,
    durationMs: number): void {
    const message: string = AppSnackBar.compose(content, title);
    try {
      uiContext.getPromptAction().showToast({
        message: message,
        duration: durationMs
      });
    } catch (err) {
      // Toast 服务异常时降级文本提示（入口 Ability 已 attach），不中断业务
      CommonToast.info(message);
    }
  }

  /** 标题与正文合并为单行（Toast 无二级文本位）。 */
  private static compose(content: string, title: string | undefined): string {
    const head: string = title === undefined ? '' : title;
    return head.length > 0 ? `${head}：${content}` : content;
  }
}
