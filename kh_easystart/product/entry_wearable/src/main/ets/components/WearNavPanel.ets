import { ArcList, ArcListItem, ArcScrollBar, LengthMetrics } from '@kit.ArkUI';
import { AppFontWeight, Logger } from '@quizzyjoy/foundation';
import { HapticManager } from '@quizzyjoy/platform';
import { WearScreenUtil } from '../utils/WearScreenUtil';

const TAG: string = 'WearNavPanel';
const DOMAIN: string = '0xD0E1';

// 配色：**浅色主题**（与 WearableIndex 其余四页一致）。
// 注意 EasyRandom 原版是深色底 + 浅色字，直接照搬会变成白字白底——
// 迁移时配色必须跟着目标工程的主题走，不能连色值一起搬。
const CARD_BG: number = 0x0F000000;
const SUB_BG: number = 0x14000000;
const TEXT_PRIMARY: number = 0xFF1A1A1A;
const TEXT_SECONDARY: number = 0xFF5C5C5C;
const TEXT_LABEL: number = 0xFF8C8C8C;
const BRAND: number = 0xFF0A59F7;
const OVERLAY: number = 0xCC000000;

/** 圆屏卡片高度 / 方屏卡片高度（v3.94 取自 EasyRandom 骨架的两套值） */
const CARD_H_ROUND: number = 42;
const CARD_H_SQUARE: number = 48;

/** 快捷跳转项：直达某一页。 */
class NavShortcut {
  readonly symbol: string;
  readonly label: string;
  readonly target: number;

  constructor(symbol: string, label: string, target: number) {
    this.symbol = symbol;
    this.label = label;
    this.target = target;
  }
}

const SHORTCUTS: NavShortcut[] = [
  new NavShortcut('⊙', '面板', 0),
  new NavShortcut('≡', '列表', 1),
  new NavShortcut('%', '进度', 2),
  new NavShortcut('ⓘ', '边界', 3)
];

/**
 * 手表端导航面板（v3.94，骨架迁移自 EasyRandom `WearNavPanelRound` / `WearNavPanelSquare`）。
 *
 * **为什么用 ArcList 而不是 ArcSwiper**：圆屏上「设置 + 导航」这类纵向列表，沿圆弧滚动比左右翻页
 * 更贴合表盘形态——手指沿边缘滑一圈，内容跟着走。这是 EasyRandom 那套骨架最值得借的一点：
 * 圆屏 ≠ 把方屏列表裁成圆的，容器本身要换成弧形列表。
 *
 * **两套容器、一套内容**：
 * - 圆屏：`ArcList` + `ArcScrollBar` + `borderRadius(screenWidth)`（整屏圆裁）+ `fadingEdge(true)`（边缘渐隐）
 * - 方屏：普通 `List` + `borderRadius(14)`
 *
 * **状态管理 V2**：EasyRandom 原版用 `@Component` + `@State` + `@StorageProp`，
 * 迁移后统一为 `@ComponentV2` + `@Local` + `@Param`（`@StorageProp` 在 V2 不可用，
 * 震动开关改由 `AppStorage` 读取初值 + `@Local` 持有）。
 *
 * **触感**：原版用自有 `VibratorManager`，这里换成 EasyStart 的 `HapticManager`（Platform 收口）。
 */
@ComponentV2
export struct WearNavPanel {
  /** 跳转到指定页（0 面板 / 1 列表 / 2 进度 / 3 边界）。 */
  @Param onNavigate: (index: number) => void = (index: number): void => {
    Logger.info(DOMAIN, TAG, `navigate -> ${index}`);
  };

  /** 震动开关（V2 不能用 @StorageProp，这里持有本地状态，写入 AppStorage 供他处读取）。 */
  @Local hapticEnabled: boolean = true;
  /** 是否展示「支持开发者」浮层。 */
  @Local showSupportCode: boolean = false;

  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    const saved: boolean | undefined = AppStorage.get<boolean>('hapticEnabled');
    if (saved !== undefined) {
      this.hapticEnabled = saved;
    }
  }

  /** 分组标签（圆屏 11 / 方屏 12）。 */
  @Builder
  sectionLabel(text: string) {
    Text(text)
      .fontSize(this.isRound() ? 11 : 12)
      .fontColor(TEXT_LABEL)
      .fontWeight(AppFontWeight.MEDIUM)
      .textAlign(TextAlign.Center)
      .width('100%')
  }

  private isRound(): boolean {
    return WearScreenUtil.isRound();
  }

  private cardRadius(): number {
    return this.isRound() ? 22 : 14;
  }

  /** 标题项。 */
  @Builder
  titleItem() {
    Text('趣开发手表端')
      .fontSize(this.isRound() ? 18 : 20)
      .fontColor(TEXT_PRIMARY)
      .fontWeight(AppFontWeight.BOLD)
      .textAlign(TextAlign.Center)
      .width('100%')
  }

  /** 公告卡片。 */
  @Builder
  noticeItem() {
    Column() {
      Text('公告：手表端骨架迁移版 —— 弧形列表导航 + 触感反馈')
        .fontSize(12)
        .fontColor(TEXT_PRIMARY)
        .textAlign(TextAlign.Center)
        .maxLines(2)
        .width('100%')
    }
    .width('100%')
    .height(this.isRound() ? CARD_H_ROUND : CARD_H_SQUARE)
    .justifyContent(FlexAlign.Center)
    .padding({ left: WearScreenUtil.safePadding(), right: WearScreenUtil.safePadding() })
    .borderRadius(this.cardRadius())
    .backgroundColor(CARD_BG)
  }

  /** 快捷跳转卡片：四页直达。 */
  @Builder
  shortcutItem() {
    Column() {
      Row({ space: 6 }) {
        ForEach(SHORTCUTS, (item: NavShortcut) => {
          Column() {
            Text(item.symbol)
              .fontSize(16)
              .fontColor(TEXT_PRIMARY)
            Text(item.label)
              .fontSize(9)
              .fontColor(TEXT_SECONDARY)
              .margin({ top: 2 })
          }
          .layoutWeight(1)
          .height(28)
          .backgroundColor(SUB_BG)
          .borderRadius(12)
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .onClick((): void => {
            HapticManager.getInstance().light();
            this.onNavigate(item.target);
          })
        }, (item: NavShortcut): string => `shortcut-${item.target}`)
      }
      .width('100%')
    }
    .width('100%')
    .height(this.isRound() ? CARD_H_ROUND : CARD_H_SQUARE)
    .justifyContent(FlexAlign.Center)
    .padding({ left: WearScreenUtil.safePadding(), right: WearScreenUtil.safePadding() })
    .borderRadius(this.cardRadius())
    .backgroundColor(CARD_BG)
  }

  /** 设置卡片：震动反馈开关。 */
  @Builder
  hapticItem() {
    Column() {
      Row() {
        Text('震动反馈')
          .fontSize(12)
          .fontColor(TEXT_PRIMARY)
        Toggle({ type: ToggleType.Switch, isOn: this.hapticEnabled })
          .selectedColor(BRAND)
          .onChange((isOn: boolean): void => {
            this.hapticEnabled = isOn;
            AppStorage.setOrCreate('hapticEnabled', isOn);
            if (isOn) {
              HapticManager.getInstance().light();
            }
          })
      }
      .justifyContent(FlexAlign.SpaceBetween)
      .width('100%')
    }
    .width('100%')
    .height(this.isRound() ? CARD_H_ROUND : CARD_H_SQUARE)
    .justifyContent(FlexAlign.Center)
    .padding({ left: WearScreenUtil.safePadding(), right: WearScreenUtil.safePadding() })
    .borderRadius(this.cardRadius())
    .backgroundColor(CARD_BG)
  }

  /** 关于卡片：版本 + 作者（点击展开支持浮层）。 */
  @Builder
  aboutItem() {
    Column() {
      Row({ space: 6 }) {
        Image($r('app.media.layered_image'))
          .width(22)
          .height(22)
          .borderRadius(5)
        Column() {
          Text('趣开发')
            .fontSize(11)
            .fontColor(TEXT_PRIMARY)
            .fontWeight(AppFontWeight.MEDIUM)
          Text('EasyStart v3.94')
            .fontSize(9)
            .fontColor(TEXT_SECONDARY)
        }
        .justifyContent(FlexAlign.SpaceBetween)
        .alignItems(HorizontalAlign.Start)
        .height(22)
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height(this.isRound() ? CARD_H_ROUND : CARD_H_SQUARE)
    .justifyContent(FlexAlign.Center)
    .padding({ left: WearScreenUtil.safePadding(), right: WearScreenUtil.safePadding() })
    .borderRadius(this.cardRadius())
    .backgroundColor(CARD_BG)
    .onClick((): void => {
      HapticManager.getInstance().medium();
      this.showSupportCode = !this.showSupportCode;
    })
  }

  /** 圆屏：弧形列表（骨架核心）。 */
  @Builder
  roundList() {
    Stack() {
      Stack() {
        ArcList({ scroller: this.scroller }) {
          ArcListItem() {
            Text()
          }
          .height(20)

          ArcListItem() {
            this.titleItem()
          }

          ArcListItem() {
            this.sectionLabel('公告')
          }

          ArcListItem() {
            this.noticeItem()
          }

          ArcListItem() {
            this.sectionLabel('快捷跳转')
          }

          ArcListItem() {
            this.shortcutItem()
          }

          ArcListItem() {
            this.sectionLabel('设置')
          }

          ArcListItem() {
            this.hapticItem()
          }

          ArcListItem() {
            this.sectionLabel('关于')
          }

          ArcListItem() {
            this.aboutItem()
          }

          ArcListItem() {
            Text()
          }
          .height(20)
        }
        .width(WearScreenUtil.screenWidthVp())
        .height(WearScreenUtil.screenHeightVp())
        // 整屏圆裁：ArcList 会超出圆形边界，必须按屏宽做圆角
        .borderRadius(WearScreenUtil.screenWidthVp())
        .space(LengthMetrics.px(6))
        // 边缘渐隐：圆屏上不渐隐会出现「内容被硬切」的观感
        .fadingEdge(true)
        .focusable(true)
        .focusOnTouch(true)
        .defaultFocus(true)
        .scrollBar(BarState.Off)

        ArcScrollBar({ scroller: this.scroller, state: BarState.Auto })
      }
      .alignContent(Alignment.Start)
    }
    .width('100%')
    .height('100%')
  }

  /** 方屏：普通列表（表冠走 List 默认焦点滚动，方屏无 ArcList）。 */
  @Builder
  squareList() {
    List({ scroller: this.scroller }) {
      ListItem() {
        Text()
      }
      .height(12)

      ListItem() {
        this.titleItem()
      }

      ListItem() {
        this.sectionLabel('公告')
      }

      ListItem() {
        this.noticeItem()
      }

      ListItem() {
        this.sectionLabel('快捷跳转')
      }

      ListItem() {
        this.shortcutItem()
      }

      ListItem() {
        this.sectionLabel('设置')
      }

      ListItem() {
        this.hapticItem()
      }

      ListItem() {
        this.sectionLabel('关于')
      }

      ListItem() {
        this.aboutItem()
      }

      ListItem() {
        Text()
      }
      .height(12)
    }
    .width('100%')
    .height('100%')
    .padding({ left: WearScreenUtil.safePadding(), right: WearScreenUtil.safePadding() })
    .scrollBar(BarState.Off)
    .focusable(true)
    .focusOnTouch(true)
  }

  build() {
    Stack() {
      if (this.isRound()) {
        this.roundList()
      } else {
        this.squareList()
      }

      if (this.showSupportCode) {
        Column() {
          Text('趣开发 · EasyStart')
            .fontSize(13)
            .fontColor(TEXT_PRIMARY)
            .fontWeight(AppFontWeight.MEDIUM)
          Text('基于 API 23 与状态管理 V2 · 已全面开源')
            .fontSize(10)
            .fontColor(TEXT_SECONDARY)
            .margin({ top: 6 })
            .textAlign(TextAlign.Center)
          Text('点击任意处关闭')
            .fontSize(9)
            .fontColor(TEXT_LABEL)
            .margin({ top: 10 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor(OVERLAY)
        .onClick((): void => {
          this.showSupportCode = false;
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
