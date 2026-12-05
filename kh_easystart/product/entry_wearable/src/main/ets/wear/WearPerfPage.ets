import { ArcList, ArcListItem, LengthMetrics } from '@kit.ArkUI';
import { bundleManager } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { display } from '@kit.ArkUI';
import { process } from '@kit.ArkTS';
import { Logger } from '@quizzyjoy/foundation';
import { WearMetrics } from './WearConstants';
import { WearableHaptics, WearHapticSemantic } from './WearableHaptics';

const DOMAIN: string = 'wear';
const TAG: string = 'WearPerfPage';

/** 一个指标卡。 */
class PerfMetric {
  label: string = '';
  value: string = '';
  hint: string = '';

  constructor(label: string, value: string, hint: string) {
    this.label = label;
    this.value = value;
    this.hint = hint;
  }
}

/**
 * 性能快照页（`wear.perf`）—— 只做**三方权限拿得到**的数字。
 *
 * 明确不做的（权限不够，别假装有）：
 * - 内存 RSS / CPU 占用率：`hidebug.getPss()` / `getCpuUsage()` 需 `ohos.permission.DUMP`（系统权限）；
 * - 进程列表：`appManager.getAppRunningProcessInformation` 需 `RUNNING_STATE_OBSERVER`。
 *
 * 实际给出的：进程启动耗时（`process.getStartRealtime`）、本进程累计 CPU（`process.getPastCpuTime`）、
 * 系统运行时长（`process.uptime`）、手表 HAP 包体、屏幕刷新率、是否 64 位。
 */
@ComponentV2
export struct WearPerfPage {
  @Local metrics: PerfMetric[] = [];

  aboutToAppear(): void {
    this.sample();
  }

  private sample(): void {
    const rows: PerfMetric[] = [];

    // 进程启动耗时：startRealtime 是"进程启动时刻"（相对系统启动的 ms），当前时间减它即存活时长
    try {
      const startMs: number = process.getStartRealtime();
      const aliveMs: number = Date.now() % 1 === 0 ? aliveSince(startMs) : 0;
      rows.push(new PerfMetric('进程存活', `${(aliveMs / 1000).toFixed(1)}s`, 'process.getStartRealtime'));
    } catch (err) {
      rows.push(new PerfMetric('进程存活', '—', '读取失败'));
    }

    // 本进程累计 CPU 时间
    try {
      const cpuMs: number = process.getPastCpuTime();
      rows.push(new PerfMetric('累计 CPU', `${cpuMs.toFixed(0)}ms`, 'process.getPastCpuTime'));
    } catch (err) {
      rows.push(new PerfMetric('累计 CPU', '—', '读取失败'));
    }

    // 系统运行时长
    try {
      const up: number = process.uptime();
      rows.push(new PerfMetric('系统运行', `${(up / 3600).toFixed(1)}h`, 'process.uptime'));
    } catch (err) {
      rows.push(new PerfMetric('系统运行', '—', '读取失败'));
    }

    // 包体
    try {
      const info: bundleManager.BundleInfo = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      // 三方拿不到 HAP 文件字节数（HapModuleInfo 无 hapPath 字段），改为显示模块数
      const moduleCount: number = info.hapModulesInfo.length;
      rows.push(new PerfMetric('HAP 模块', `${moduleCount} 个`, 'bundleManager'));
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'bundle info failed: ' + error.code);
      rows.push(new PerfMetric('手表包体', '—', '读取失败'));
    }

    // 刷新率 + 位数
    try {
      const d: display.Display = display.getDefaultDisplaySync();
      rows.push(new PerfMetric('屏幕刷新率', `${d.refreshRate}Hz`, 'display'));
    } catch (err) {
      rows.push(new PerfMetric('屏幕刷新率', '—', '读取失败'));
    }
    rows.push(new PerfMetric('运行时', process.is64Bit() ? '64 位' : '32 位', 'process.is64Bit'));

    this.metrics = rows;
  }

  private refresh(): void {
    WearableHaptics.fire(WearHapticSemantic.BEAT);
    this.sample();
  }

  build() {
    Column({ space: 4 }) {
      ArcList() {
        ForEach(this.metrics, (item: PerfMetric) => {
          ArcListItem() {
            Row({ space: 8 }) {
              Column({ space: 1 }) {
                Text(item.label)
                  .fontSize(WearMetrics.FOOTNOTE_SIZE)
                  .fontColor($r('app.color.app_text_tertiary'))
                Text(item.hint)
                  .fontSize(8)
                  .fontColor($r('app.color.app_text_tertiary'))
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)

              Text(item.value)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor($r('app.color.qj_brand'))
            }
            .width('100%')
            .padding({ left: 12, right: 12 })
            .alignItems(VerticalAlign.Center)
          }
          .height(42)
          .borderRadius(14)
          .backgroundColor($r('app.color.app_bg_card'))
        }, (item: PerfMetric): string => 'perf-' + item.label)

        ArcListItem() {
          Column().height(10)
        }
      }
      .width('100%')
      .layoutWeight(1)
      .borderRadius('100%')
    .padding({ left: 26, right: 26 })
      .digitalCrownSensitivity(CrownSensitivity.MEDIUM)
      .space(LengthMetrics.vp(4))
      .scrollBar(BarState.Off)

      Text('点此重新采样')
        .fontSize(WearMetrics.FOOTNOTE_SIZE)
        .fontColor($r('app.color.qj_brand'))
        .padding({ bottom: 8 })
        .onClick((): void => {
          this.refresh();
        })
    }
    .width('100%')
    .height('100%')
    .padding({ left: WearMetrics.PAGE_PAD_H, right: WearMetrics.PAGE_PAD_H, top: 2 })
    .alignItems(HorizontalAlign.Center)
    .backgroundColor($r('app.color.app_bg_page'))
  }
}

/** 用系统启动时刻（uptime-base）推算进程存活时长。 */
function aliveSince(startRealtimeMs: number): number {
  const uptimeMs: number = process.uptime() * 1000;
  const alive: number = uptimeMs - startRealtimeMs;
  return alive > 0 ? alive : 0;
}
