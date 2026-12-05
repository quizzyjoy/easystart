import { ArcList, ArcListItem, LengthMetrics } from '@kit.ArkUI';
import { bundleManager } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';
import { WearMetrics } from './WearConstants';

const DOMAIN: string = 'wear';
const TAG: string = 'WearAboutPage';

/** 关于页的一行。 */
class AboutRow {
  icon: Resource = $r('sys.symbol.info_circle');
  label: string = '';
  value: string = '';

  constructor(icon: Resource, label: string, value: string) {
    this.icon = icon;
    this.label = label;
    this.value = value;
  }
}

/**
 * 关于应用页（`wear.about`）。
 *
 * 内容刻意克制（手表一屏只能放下四五条）：应用名 + 版本 + 一句话定位 + 三条事实
 * （技术基线 / 包体规模 / 开源形态），再往下是"项目仓库"入口（跳末页二维码）。
 */
@ComponentV2
export struct WearAboutPage {
  /** 跳到二维码页（壳注入）。 */
  @Param onOpenQr: () => void = (): void => {
  };

  @Local versionName: string = '';
  @Local versionCode: number = 0;
  @Local rows: AboutRow[] = [];

  aboutToAppear(): void {
    this.readVersion();
    this.rows = [
      new AboutRow($r('sys.symbol.square_grid_2x2'), '技术基线', 'API 23 · ArkTS · 状态管理 V2'),
      new AboutRow($r('sys.symbol.arrow_down_circle'), '手表包体', '< 1MB（依赖瘦身：仅 Foundation / Platform）'),
      new AboutRow($r('sys.symbol.doc_text'), '开源许可', 'Apache License 2.0'),
      new AboutRow($r('sys.symbol.heart'), '数据说明', '不收集、不上传，全部本地')
    ];
  }

  private readVersion(): void {
    try {
      const info: bundleManager.BundleInfo = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      this.versionName = info.versionName;
      this.versionCode = info.versionCode;
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'read bundle info failed: ' + error.code);
    }
  }

  build() {
    ArcList() {
      // 头部：logo + 应用名 + 版本
      ArcListItem() {
        Column({ space: 4 }) {
          Image($r('app.media.app_logo'))
            .width(40)
            .height(40)
            .borderRadius(10)
          Text('趣开发')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.app_text_primary'))
          Text('v' + this.versionName + (this.versionCode > 0 ? ` (${this.versionCode})` : ''))
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontColor($r('app.color.app_text_tertiary'))
          Text('一次开发、多端部署的鸿蒙模板')
            .fontSize(WearMetrics.FOOTNOTE_SIZE)
            .fontColor($r('app.color.app_text_secondary'))
            .textAlign(TextAlign.Center)
            .maxLines(2)
            .padding({ left: 8, right: 8 })
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
      }

      // 事实行
      ForEach(this.rows, (item: AboutRow) => {
        ArcListItem() {
          Row({ space: 8 }) {
            SymbolGlyph(item.icon)
              .fontSize(14)
              .fontColor([$r('app.color.app_text_secondary')])
              .width(16)
              .height(16)
            Column({ space: 1 }) {
              Text(item.label)
                .fontSize(WearMetrics.FOOTNOTE_SIZE)
                .fontColor($r('app.color.app_text_tertiary'))
              Text(item.value)
                .fontSize(WearMetrics.FOOTNOTE_SIZE)
                .fontColor($r('app.color.app_text_primary'))
                .maxLines(2)
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
          .padding({ left: 14, right: 14, top: 4, bottom: 4 })
        }
      }, (item: AboutRow): string => 'about-' + item.label)

      // 仓库入口
      ArcListItem() {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.link'))
            .fontSize(14)
            .fontColor([$r('app.color.qj_brand')])
            .width(16)
            .height(16)
          Text('项目仓库')
            .fontSize(WearMetrics.LABEL_SIZE)
            .fontColor($r('app.color.app_text_primary'))
          Blank()
          Text('›')
            .fontSize(16)
            .fontColor($r('app.color.app_text_secondary'))
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)
        .padding({ left: 14, right: 14 })
        .onClick((): void => {
          this.onOpenQr();
        })
      }
      .height(40)
      .borderRadius(20)
      .backgroundColor($r('app.color.app_bg_card'))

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
