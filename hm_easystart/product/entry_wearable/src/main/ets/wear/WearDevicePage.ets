import { ArcList, ArcListItem, LengthMetrics } from '@kit.ArkUI';
import { display } from '@kit.ArkUI';
import { deviceInfo } from '@kit.BasicServicesKit';
import { CapabilityManager } from '@quizzyjoy/platform';
import { Logger } from '@quizzyjoy/foundation';
import { WearMetrics } from './WearConstants';
import { WearScreenUtil } from '../utils/WearScreenUtil';

const DOMAIN: string = 'wear';
const TAG: string = 'WearDevicePage';

/** 一行读数：标签 + 值。 */
class DeviceRow {
  label: string = '';
  value: string = '';

  constructor(label: string, value: string) {
    this.label = label;
    this.value = value;
  }
}

/**
 * 设备信息页（`wear.device`）—— 手表调试第一站。
 *
 * 三个分组，全部是"一眼能核对"的实测值而非猜测定值：
 * 屏幕（尺寸/形状/密度/刷新率/安全边距/内容区宽）、断点（bp/grid/形态）、系统（API/SDK/型号）。
 * 数据来自 `display` + `WearScreenUtil` + `CapabilityManager` + `deviceInfo`，无需权限。
 */
@ComponentV2
export struct WearDevicePage {
  @Local screenRows: DeviceRow[] = [];
  @Local breakpointRows: DeviceRow[] = [];
  @Local systemRows: DeviceRow[] = [];

  aboutToAppear(): void {
    this.collect();
  }

  private collect(): void {
    let widthVp: number = WearScreenUtil.screenWidthVp();
    let density: number = 0;
    let refreshRate: number = 0;
    try {
      const d: display.Display = display.getDefaultDisplaySync();
      widthVp = Math.round(d.width / d.densityPixels);
      density = d.densityPixels;
      refreshRate = d.refreshRate;
    } catch (err) {
      Logger.warn(DOMAIN, TAG, 'display read failed');
    }

    this.screenRows = [
      new DeviceRow('屏幕尺寸', `${Math.round(WearScreenUtil.screenWidthVp())}×${Math.round(WearScreenUtil.screenHeightVp())}vp`),
      new DeviceRow('屏幕形状', WearScreenUtil.isRound() ? '圆形' : '方形'),
      new DeviceRow('尺寸分级', WearScreenUtil.sizeBucket()),
      new DeviceRow('像素密度', density > 0 ? density.toFixed(2) : '—'),
      new DeviceRow('刷新率', refreshRate > 0 ? `${refreshRate}Hz` : '—'),
      new DeviceRow('安全边距', `${WearScreenUtil.safePadding()}vp`),
      new DeviceRow('内容区宽', WearScreenUtil.contentWidthRatio()),
      new DeviceRow('触摸目标', `${WearScreenUtil.minTouchSize()}vp`)
    ];

    this.breakpointRows = [
      new DeviceRow('设备形态', `${CapabilityManager.getDeviceType()}`),
      new DeviceRow('断点', `bp=${wearBp()}`),
      new DeviceRow('栅格列数', `${Math.max(1, Math.round(widthVp / 60))}`),
      new DeviceRow('窗口宽', `${widthVp}vp`)
    ];

    this.systemRows = [
      new DeviceRow('API 版本', `${CapabilityManager.SDK_API_VERSION}`),
      new DeviceRow('产品型号', safeText((): string => deviceInfo.productModel)),
      new DeviceRow('品牌', safeText((): string => deviceInfo.brand)),
      new DeviceRow('系统版本', safeText((): string => deviceInfo.osFullName))
    ];
  }

  @Builder
  sectionTitle(text: string) {
    Row({ space: 8 }) {
      Divider().strokeWidth(1).color($r('app.color.app_fill_subtle')).width(26)
      Text(text)
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.app_text_tertiary'))
      Divider().strokeWidth(1).color($r('app.color.app_fill_subtle')).width(26)
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  rowOf(item: DeviceRow) {
    Row({ space: 8 }) {
      Text(item.label)
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontColor($r('app.color.app_text_tertiary'))
      Blank()
      Text(item.value)
        .fontSize(WearMetrics.LABEL_SIZE)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.app_text_primary'))
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width('100%')
    .padding({ left: 12, right: 12, top: 3, bottom: 3 })
  }

  build() {
    ArcList() {
      ArcListItem() {
        this.sectionTitle('屏幕')
      }

      ForEach(this.screenRows, (item: DeviceRow) => {
        ArcListItem() {
          this.rowOf(item)
        }
      }, (item: DeviceRow): string => 'screen-' + item.label)

      ArcListItem() {
        this.sectionTitle('断点')
      }

      ForEach(this.breakpointRows, (item: DeviceRow) => {
        ArcListItem() {
          this.rowOf(item)
        }
      }, (item: DeviceRow): string => 'bp-' + item.label)

      ArcListItem() {
        this.sectionTitle('系统')
      }

      ForEach(this.systemRows, (item: DeviceRow) => {
        ArcListItem() {
          this.rowOf(item)
        }
      }, (item: DeviceRow): string => 'sys-' + item.label)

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
    .space(LengthMetrics.vp(2))
    .scrollBar(BarState.Off)
  }
}

/** 手表端断点：按内容区宽度粗分（与 BreakpointManager 的 xs 档一致）。 */
function wearBp(): string {
  const w: number = WearScreenUtil.screenWidthVp();
  if (w < 280) {
    return 'xs';
  }
  if (w < 400) {
    return 'sm';
  }
  return 'md';
}

function safeText(read: () => string): string {
  try {
    return read();
  } catch (err) {
    return '—';
  }
}
