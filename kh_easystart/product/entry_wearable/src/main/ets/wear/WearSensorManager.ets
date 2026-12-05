import { sensor } from '@kit.SensorServiceKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';

const DOMAIN: string = 'wear';
const TAG: string = 'WearSensorManager';

/** 手表端可用的传感器种类（心率需受限权限，已排除）。 */
export enum WearSensorKind {
  ACCELEROMETER = 'accelerometer',
  GYROSCOPE = 'gyroscope',
  BAROMETER = 'barometer',
  AMBIENT_LIGHT = 'ambientLight',
  HUMIDITY = 'humidity',
  TEMPERATURE = 'temperature',
  PEDOMETER = 'pedometer'
}

/** 一次读数（统一成三轴 + 可选单值，便于同一套 UI 渲染）。 */
export class WearSensorReading {
  x: number = 0;
  y: number = 0;
  z: number = 0;
  /** 单值类传感器（气压/光照/湿度/温度/步数）用这个，三轴类为 NaN。 */
  value: number = Number.NaN;
  /** 采样时间戳（ms）。 */
  at: number = 0;
}

/** 订阅句柄：0 表示无效（避免与 sensor 回调 id 冲突，内部自增）。 */
export class WearSensorHandle {
  id: number = 0;
  kind: WearSensorKind = WearSensorKind.ACCELEROMETER;
}

/**
 * 手表端传感器订阅封装（精简自 EasyTools `SensorManager`）。
 *
 * 设计要点：
 * - **只暴露手表上真有三方权限的七种**（加速度/陀螺/气压/环境光/湿度/温度/计步）；
 *   心率（HEART_RATE）需 `ohos.permission.READ_HEALTH_DATA`，受限权限，一律不做；
 * - 每次 `subscribe` 返回句柄，页面 `aboutToDisappear` 必须 `unsubscribe`，
 *   否则传感器会持续采样耗电（手表上这个代价尤其明显）；
 * - 采样间隔用纳秒，非高频场景不低于 100ms（`INTERVAL_NORMAL = 200ms`）。
 */
export class WearSensorManager {
  /** 快速采样（80ms）：仅用于水平仪/罗盘这类需要跟手的场景。 */
  static readonly INTERVAL_FAST: number = 80000000;
  /** 常规采样（200ms）：读数类页面默认。 */
  static readonly INTERVAL_NORMAL: number = 200000000;

  private static nextId: number = 1;
  private static active: Map<number, WearSensorHandle> = new Map<number, WearSensorHandle>();

  private constructor() {
  }

  /** 当前设备是否具备该传感器（无权限/不存在都会返回 false）。 */
  static available(kind: WearSensorKind): boolean {
    try {
      const list: sensor.Sensor[] = sensor.getSensorListSync();
      const target: sensor.SensorId = WearSensorManager.toSensorId(kind);
      return list.some((item: sensor.Sensor): boolean => item.sensorId === target);
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'getSensorListSync failed: ' + error.code);
      return false;
    }
  }

  /**
   * 订阅一种传感器。返回句柄（0 = 订阅失败）。
   */
  static subscribe(kind: WearSensorKind, intervalNs: number,
    onReading: (reading: WearSensorReading) => void): number {
    const id: number = WearSensorManager.nextId;
    const handle: WearSensorHandle = new WearSensorHandle();
    handle.id = id;
    handle.kind = kind;
    try {
      WearSensorManager.startNative(kind, intervalNs, onReading);
      WearSensorManager.nextId = id + 1;
      WearSensorManager.active.set(id, handle);
      Logger.info(DOMAIN, TAG, 'subscribed ' + kind + ' id=' + id);
      return id;
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'subscribe ' + kind + ' failed: ' + error.code);
      return 0;
    }
  }

  /** 取消订阅。 */
  static unsubscribe(id: number): void {
    const handle: WearSensorHandle | undefined = WearSensorManager.active.get(id);
    if (handle === undefined) {
      return;
    }
    try {
      WearSensorManager.stopNative(handle.kind);
      Logger.info(DOMAIN, TAG, 'unsubscribed ' + handle.kind + ' id=' + id);
    } catch (err) {
      const error: BusinessError = err as BusinessError;
      Logger.warn(DOMAIN, TAG, 'unsubscribe failed: ' + error.code);
    }
    WearSensorManager.active.delete(id);
  }

  /** 全部取消（页面兜底）。 */
  static unsubscribeAll(): void {
    const ids: number[] = Array.from(WearSensorManager.active.keys());
    ids.forEach((id: number): void => {
      WearSensorManager.unsubscribe(id);
    });
  }

  private static toSensorId(kind: WearSensorKind): sensor.SensorId {
    switch (kind) {
      case WearSensorKind.GYROSCOPE:
        return sensor.SensorId.GYROSCOPE;
      case WearSensorKind.BAROMETER:
        return sensor.SensorId.BAROMETER;
      case WearSensorKind.AMBIENT_LIGHT:
        return sensor.SensorId.AMBIENT_LIGHT;
      case WearSensorKind.HUMIDITY:
        return sensor.SensorId.HUMIDITY;
      case WearSensorKind.TEMPERATURE:
        return sensor.SensorId.AMBIENT_TEMPERATURE;
      case WearSensorKind.PEDOMETER:
        return sensor.SensorId.PEDOMETER;
      case WearSensorKind.ACCELEROMETER:
      default:
        return sensor.SensorId.ACCELEROMETER;
    }
  }

  private static startNative(kind: WearSensorKind, intervalNs: number,
    onReading: (reading: WearSensorReading) => void): void {
    const options: sensor.Options = { interval: intervalNs };
    switch (kind) {
      case WearSensorKind.ACCELEROMETER:
        sensor.on(sensor.SensorId.ACCELEROMETER, (data: sensor.AccelerometerResponse): void => {
          onReading(WearSensorManager.triple(data.x, data.y, data.z));
        }, options);
        break;
      case WearSensorKind.GYROSCOPE:
        sensor.on(sensor.SensorId.GYROSCOPE, (data: sensor.GyroscopeResponse): void => {
          onReading(WearSensorManager.triple(data.x, data.y, data.z));
        }, options);
        break;
      case WearSensorKind.BAROMETER:
        sensor.on(sensor.SensorId.BAROMETER, (data: sensor.BarometerResponse): void => {
          onReading(WearSensorManager.single(data.pressure));
        }, options);
        break;
      case WearSensorKind.AMBIENT_LIGHT:
        sensor.on(sensor.SensorId.AMBIENT_LIGHT, (data: sensor.LightResponse): void => {
          onReading(WearSensorManager.single(data.intensity));
        }, options);
        break;
      case WearSensorKind.HUMIDITY:
        sensor.on(sensor.SensorId.HUMIDITY, (data: sensor.HumidityResponse): void => {
          onReading(WearSensorManager.single(data.humidity));
        }, options);
        break;
      case WearSensorKind.TEMPERATURE:
        sensor.on(sensor.SensorId.AMBIENT_TEMPERATURE, (data: sensor.AmbientTemperatureResponse): void => {
          onReading(WearSensorManager.single(data.temperature));
        }, options);
        break;
      case WearSensorKind.PEDOMETER:
        sensor.on(sensor.SensorId.PEDOMETER, (data: sensor.PedometerResponse): void => {
          onReading(WearSensorManager.single(data.steps));
        }, options);
        break;
      default:
        break;
    }
  }

  private static stopNative(kind: WearSensorKind): void {
    switch (kind) {
      case WearSensorKind.ACCELEROMETER:
        sensor.off(sensor.SensorId.ACCELEROMETER);
        break;
      case WearSensorKind.GYROSCOPE:
        sensor.off(sensor.SensorId.GYROSCOPE);
        break;
      case WearSensorKind.BAROMETER:
        sensor.off(sensor.SensorId.BAROMETER);
        break;
      case WearSensorKind.AMBIENT_LIGHT:
        sensor.off(sensor.SensorId.AMBIENT_LIGHT);
        break;
      case WearSensorKind.HUMIDITY:
        sensor.off(sensor.SensorId.HUMIDITY);
        break;
      case WearSensorKind.TEMPERATURE:
        sensor.off(sensor.SensorId.AMBIENT_TEMPERATURE);
        break;
      case WearSensorKind.PEDOMETER:
        sensor.off(sensor.SensorId.PEDOMETER);
        break;
      default:
        break;
    }
  }

  private static triple(x: number, y: number, z: number): WearSensorReading {
    const r: WearSensorReading = new WearSensorReading();
    r.x = x;
    r.y = y;
    r.z = z;
    r.at = Date.now();
    return r;
  }

  private static single(value: number): WearSensorReading {
    const r: WearSensorReading = new WearSensorReading();
    r.value = value;
    r.at = Date.now();
    return r;
  }
}
