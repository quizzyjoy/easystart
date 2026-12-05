import { ArcList, ArcListItem, LengthMetrics } from '@kit.ArkUI';
import { WearMetrics } from './WearConstants';
import { WearScreenUtil } from '../utils/WearScreenUtil';

/** 说明行。 */
class InfoRow {
  label: string = '';
  value: string = '';

  constructor(label: string, value: string) {
    this.label = label;
    this.value = value;
  }
}

/**
 * 一多适配页（`wear.adaptive`）—— 把"同一套代码怎么落到手表"讲给开发者看。
 *
 * 三段：
 * 1. 当前形态卡：device / bp / 圆方屏 / 安全边距 —— 用实测值说明"这套值从哪来"；
 * 2. 圆裁原理：文字说明"圆屏内容要落进内接正方形（直径/√2）"，并给出当前屏的换算结果；
 * 3. 容器选择：ArcList vs List 的差异（弧形容器会把 item 收进圆弧可视区）。
 *
 * 不画调试框（`WearDebugFrame` 属 debug 控件，用户未要求暴露入口），只把数值与结论写明。
 */
@ComponentV2
export struct WearAdaptivePage {
  @Local formRows: InfoRow[] = [];
  @Local circleText: string = '';

  aboutToAppear(): void {
    const w: number = Math.round(WearScreenUtil.screenWidthVp());
    const inner: number = Math.round(w / 1.414);
    const pad: number = WearScreenUtil.safePadding();
    this.formRows = [
      new InfoRow('设备形态', 'watch'),
      new InfoRow('断点', `bp=${w < 280 ? 'xs' : (w < 400 ? 'sm' : 'md')}`),
      new InfoRow('屏幕形状', WearScreenUtil.isRound() ? '圆形' : '方形'),
      new InfoRow('尺寸分级', WearScreenUtil.sizeBucket()),
      new InfoRow('安全边距', `${pad}vp`),
      new InfoRow('内容区宽', WearScreenUtil.contentWidthRatio())
    ];
    this.circleText = `直径 ${w}vp → 内接正方形 ${inner}vp\n上下各让 ${pad}vp，内容才不会压到弧线`;
  }

  /** 卡片行。 */
  @Builder
  card(label: string, value: string) {
    Row({ space: 8 }) {
      Text(label)
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontColor($r('app.color.app_text_tertiary'))
      Blank()
      Text(value)
        .fontSize(WearMetrics.LABEL_SIZE)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.app_text_primary'))
    }
    .width('100%')
    .padding({ left: 12, right: 12 })
    .height(30)
  }

  build() {
    ArcList() {
      // ① 当前形态
      ArcListItem() {
        Row({ space: 8 }) {
          Divider().strokeWidth(1).color($r('app.color.app_fill_subtle')).width(24)
          Text('当前形态')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.app_text_tertiary'))
          Divider().strokeWidth(1).color($r('app.color.app_fill_subtle')).width(24)
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
      .height(22)

      ForEach(this.formRows, (row: InfoRow) => {
        ArcListItem() {
          this.card(row.label, row.value)
        }
        .height(30)
        .borderRadius(15)
        .backgroundColor($r('app.color.app_bg_card'))
      }, (row: InfoRow): string => 'adaptive-' + row.label)

      // ② 圆裁原理
      ArcListItem() {
        Column({ space: 3 }) {
          Text('圆屏为什么要收边距')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
          Text(this.circleText)
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .borderRadius(12)
        .backgroundColor($r('app.color.qj_brand_light'))
      }

      // ③ 容器选择
      ArcListItem() {
        Column({ space: 3 }) {
          Text('列表为什么不给 Scroll')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontWeight(FontWeight.Medium)
            .fontColor($r('app.color.app_text_primary'))
            .width('100%')
          Text('圆屏用 ArcList：item 沿圆弧排布、四角自动收进可视区；普通 List / Scroll 是矩形，边缘会被表壳切掉。')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontColor($r('app.color.app_text_secondary'))
            .width('100%')
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 6, bottom: 6 })
        .borderRadius(12)
        .backgroundColor($r('app.color.app_bg_card'))
      }

      ArcListItem() {
        Column().height(12)
      }
    }
    .width('100%')
    .height('100%')
    .borderRadius('100%')
    .padding({ left: 26, right: 26 })
    .backgroundColor($r('app.color.app_bg_page'))
    .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
    .space(LengthMetrics.vp(4))
    .scrollBar(BarState.Off)
  }
}
