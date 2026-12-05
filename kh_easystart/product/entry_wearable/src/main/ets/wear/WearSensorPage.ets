import { ArcList, ArcListItem, LengthMetrics } from '@kit.ArkUI';
import { WearMetrics } from './WearConstants';
import { WearSensorKind, WearSensorManager, WearSensorReading } from './WearSensorManager';

/** 传感器行状态。 */
class SensorRow {
  kind: WearSensorKind = WearSensorKind.ACCELEROMETER;
  label: string = '';
  unit: string = '';
  triple: boolean = true;
  available: boolean = false;
  text: string = '—';

  constructor(kind: WearSensorKind, label: string, unit: string, triple: boolean) {
    this.kind = kind;
    this.label = label;
    this.unit = unit;
    this.triple = triple;
  }
}

/**
 * 传感器页（`wear.sensor`）—— 手表独有硬件的实时读数。
 *
 * 只做**三方权限可用**的七种：加速度 / 陀螺 / 气压 / 环境光 / 湿度 / 温度 / 计步。
 * 心率（HEART_RATE）需 `ohos.permission.READ_HEALTH_DATA`（受限权限），本页**不提供**。
 *
 * 生命周期纪律：`aboutToAppear` 订阅、`aboutToDisappear` **必须全部取消**，
 * 否则传感器持续采样会明显耗电（手表上代价尤其大）。
 */
@ComponentV2
export struct WearSensorPage {
  @Local rows: SensorRow[] = [];
  private handles: number[] = [];

  aboutToAppear(): void {
    const defs: SensorRow[] = [
      new SensorRow(WearSensorKind.ACCELEROMETER, '加速度', 'm/s²', true),
      new SensorRow(WearSensorKind.GYROSCOPE, '陀螺仪', 'rad/s', true),
      new SensorRow(WearSensorKind.BAROMETER, '气压', 'hPa', false),
      new SensorRow(WearSensorKind.AMBIENT_LIGHT, '环境光', 'lux', false),
      new SensorRow(WearSensorKind.HUMIDITY, '湿度', '%', false),
      new SensorRow(WearSensorKind.TEMPERATURE, '温度', '°C', false),
      new SensorRow(WearSensorKind.PEDOMETER, '计步', '步', false)
    ];
    defs.forEach((row: SensorRow): void => {
      row.available = WearSensorManager.available(row.kind);
      if (row.available) {
        const id: number = WearSensorManager.subscribe(row.kind, WearSensorManager.INTERVAL_NORMAL,
          (reading: WearSensorReading): void => {
            this.applyReading(row.kind, reading);
          });
        if (id > 0) {
          this.handles.push(id);
        }
      }
    });
    this.rows = defs;
  }

  aboutToDisappear(): void {
    WearSensorManager.unsubscribeAll();
    this.handles = [];
  }

  /** 读数写回（按 kind 找到行，局部更新）。 */
  private applyReading(kind: WearSensorKind, reading: WearSensorReading): void {
    const next: SensorRow[] = this.rows.map((row: SensorRow): SensorRow => {
      if (row.kind !== kind) {
        return row;
      }
      const copy: SensorRow = new SensorRow(row.kind, row.label, row.unit, row.triple);
      copy.available = row.available;
      copy.text = row.triple
        ? `${reading.x.toFixed(2)} / ${reading.y.toFixed(2)} / ${reading.z.toFixed(2)}`
        : `${reading.value.toFixed(1)}`;
      return copy;
    });
    this.rows = next;
  }

  build() {
    ArcList() {
      ForEach(this.rows, (row: SensorRow) => {
        ArcListItem() {
          Column({ space: 1 }) {
            Row({ space: 8 }) {
              Text(row.label)
                .fontSize(WearMetrics.LABEL_SIZE)
                .fontWeight(FontWeight.Medium)
                .fontColor(row.available ? $r('app.color.app_text_primary') :
                  $r('app.color.app_text_tertiary'))
              Blank()
              Text(row.available ? row.unit : '不支持')
                .fontSize(WearMetrics.FOOTNOTE_SIZE)
                .fontColor($r('app.color.app_text_tertiary'))
            }
            .width('100%')

            Text(row.text)
              .fontSize(row.triple ? WearMetrics.LABEL_SIZE : 18)
              .fontWeight(FontWeight.Medium)
              .fontColor(row.available ? $r('app.color.qj_brand') : $r('app.color.app_text_tertiary'))
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
          }
          .width('100%')
          .padding({ left: 12, right: 12, top: 4, bottom: 4 })
          .alignItems(HorizontalAlign.Start)
        }
        .height(52)
        .borderRadius(14)
        .backgroundColor($r('app.color.app_bg_card'))
      }, (row: SensorRow): string => 'sensor-' + row.kind)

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
