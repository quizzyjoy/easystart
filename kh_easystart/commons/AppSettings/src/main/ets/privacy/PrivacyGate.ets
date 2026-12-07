import { common } from '@kit.AbilityKit';
import { AppFontSize, AppFontWeight, AppRadius, AppSpacing } from '@quizzyjoy/foundation';
import { PrivacyLedger, SELF_PRIVACY_URL } from './PrivacyLedger';

/**
 * 首启隐私同意门（开鸿必做，审核常查）。
 *
 * ### 为什么必须有
 * 应用原来依赖 AGC 隐私托管（用户在设置页点「授权」→ 系统弹 AGC 弹窗）。
 * 开鸿（KaihongOS）没有 AGC，用户永远看不到告知、也无法授权。审核要求
 * **首次启动就明确告知并取得同意**，所以做成压在引导页之上的全屏门。
 *
 * ### 交互口径（对齐《开鸿上架流程》§2.2）
 * - 点遮罩**不关闭**：必须显式选择「同意」或「不同意」
 * - 「不同意」→ 二次确认 → `terminateSelf()` 退出应用
 * - 卡片高度 `constraintSize({ maxHeight: '86%' })`，大屏不自适应会大片空白
 * - 已同意后再启动不再弹（`PrivacyLedger.hasAgreed()`）
 *
 * ### 要点文案原则
 * 按**应用真实行为**写：本应用无账号、无登录、不收集用户标识符、不联网上传数据。
 * 不能照抄 AGC 自动生成的模板（模板会写"用户登录 / 收集用户标识符 / 境内服务器"，
 * 与实际不符，属于虚假声明）。
 */
@ComponentV2
export struct PrivacyGate {
  /** 同意后回调（父组件负责收起此门）。 */
  @Event onAgreed: () => void = (): void => {
  };

  /** 「查看完整隐私政策」回调（父组件打开 PolicyView）。 */
  @Event onOpenPolicy: () => void = (): void => {
  };

  /** 二次确认弹窗是否可见。 */
  @Local confirmExit: boolean = false;

  /** 退出前的二次确认：同意是明示行为，退出也要用户再点一次。 */
  private async exitApp(): Promise<void> {
    try {
      const ctx: common.UIAbilityContext =
        this.getUIContext().getHostContext() as common.UIAbilityContext;
      ctx.terminateSelf();
    } catch (err) {
      // terminateSelf 失败时保持界面不崩（极少见，权限或生命周期问题）
    }
  }

  /** 单条要点行。 */
  @Builder
  pointRow(index: number, text: string) {
    Row({ space: AppSpacing.SM }) {
      Text(`${index}`)
        .fontSize(AppFontSize.CAPTION)
        .fontWeight(AppFontWeight.MEDIUM)
        .fontColor(Color.White)
        .width(20)
        .height(20)
        .textAlign(TextAlign.Center)
        .borderRadius(AppRadius.FULL)
        .backgroundColor($r('app.color.app_link'))
      Text(text)
        .fontSize(AppFontSize.BODY_SM)
        .fontColor($r('app.color.app_text_primary'))
        .layoutWeight(1)
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  /** 主按钮（同意）。 */
  @Builder
  primaryAction() {
    Button('同意并继续')
      .fontSize(AppFontSize.BODY)
      .fontColor(Color.White)
      .backgroundColor($r('app.color.app_link'))
      .borderRadius(AppRadius.FULL)
      .width('100%')
      .height(44)
      .onClick((): void => {
        PrivacyLedger.agree();
        this.onAgreed();
      })
  }

  /** 次按钮（不同意，退出应用）。 */
  @Builder
  secondaryAction() {
    Button('不同意，退出应用')
      .fontSize(AppFontSize.BODY)
      .fontColor($r('app.color.app_text_secondary'))
      .backgroundColor(Color.Transparent)
      .borderRadius(AppRadius.FULL)
      .width('100%')
      .height(44)
      .onClick((): void => {
        this.confirmExit = true;
      })
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      // 全屏遮罩：点它不关闭（必须显式选择）
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')

      // 卡片
      Column({ space: AppSpacing.MD }) {
        Row({ space: AppSpacing.SM }) {
          Text('隐私与权限说明')
            .fontSize(AppFontSize.TITLE_SM)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_primary'))
          Blank()
        }
        .width('100%')

        Text('欢迎使用趣开发。在您开始使用前，请阅读以下说明：本应用不会收集您的个人身份信息，所有设置仅保存在本机。')
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_secondary'))
          .width('100%')

        // 5 条要点：按应用真实行为写（无账号 / 本地存储 / 不上传 / 权限用途 / 可撤回）
        Column({ space: AppSpacing.SM }) {
          this.pointRow(1, '本应用不需要注册或登录，不收集您的姓名、手机号、邮箱等身份信息。')
          this.pointRow(2, '您的主题、偏好等设置仅保存在本机，卸载应用即随之删除。')
          this.pointRow(3, '学习内容随安装包内置，本应用不联网上传您的任何数据。')
          this.pointRow(4, '部分示例会请求设备能力（如传感器、位置），仅用于本机演示，不上传。')
          this.pointRow(5, '您可以在「设置 → 隐私与合规」随时查看或撤回本同意。')
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)

        // 完整政策入口
        Row({ space: AppSpacing.XS }) {
          Text('查看完整隐私政策')
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_link'))
          SymbolGlyph($r('sys.symbol.arrow_up_right'))
            .fontSize(AppFontSize.CAPTION)
            .fontColor([$r('app.color.app_link')])
        }
        .onClick((): void => {
          this.onOpenPolicy();
        })

        Blank()

        this.primaryAction()
        this.secondaryAction()

        Text(SELF_PRIVACY_URL)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .textAlign(TextAlign.Center)
      }
      .width('92%')
      .constraintSize({ maxWidth: 520, maxHeight: '86%' })
      .padding(AppSpacing.LG)
      .borderRadius(AppRadius.XL)
      .backgroundColor($r('app.color.app_bg_card'))

      // 二次确认
      if (this.confirmExit) {
        Column({ space: AppSpacing.MD }) {
          Text('确认退出？')
            .fontSize(AppFontSize.TITLE_SM)
            .fontWeight(AppFontWeight.MEDIUM)
            .fontColor($r('app.color.app_text_primary'))
          Text('不同意隐私说明将无法使用本应用。您可以随时重新打开并再次选择。')
            .fontSize(AppFontSize.BODY_SM)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
          Row({ space: AppSpacing.SM }) {
            Button('再想想')
              .fontSize(AppFontSize.BODY_SM)
              .fontColor($r('app.color.app_text_primary'))
              .backgroundColor($r('app.color.app_fill_subtle'))
              .borderRadius(AppRadius.FULL)
              .layoutWeight(1)
              .height(40)
              .onClick((): void => {
                this.confirmExit = false;
              })
            Button('退出应用')
              .fontSize(AppFontSize.BODY_SM)
              .fontColor(Color.White)
              .backgroundColor($r('app.color.app_link'))
              .borderRadius(AppRadius.FULL)
              .layoutWeight(1)
              .height(40)
              .onClick((): void => {
                this.confirmExit = false;
                this.exitApp();
              })
          }
          .width('100%')
        }
        .width('86%')
        .constraintSize({ maxWidth: 420 })
        .padding(AppSpacing.LG)
        .borderRadius(AppRadius.XL)
        .backgroundColor($r('app.color.app_bg_card'))
      }
    }
    .width('100%')
    .height('100%')
  }
}
