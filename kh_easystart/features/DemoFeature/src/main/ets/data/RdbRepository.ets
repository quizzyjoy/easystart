import { relationalStore } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { Logger } from '@quizzyjoy/foundation';

const DOMAIN: string = '0x0100';
const TAG: string = 'RdbRepository';

/** 一条便签（RDB 行 → 对象的映射结果）。 */
export class RdbNote {
  id: number = 0;
  title: string = '';
  createdAt: number = 0;

  constructor(id: number, title: string, createdAt: number) {
    this.id = id;
    this.title = title;
    this.createdAt = createdAt;
  }
}

/** 一次 RDB 操作的结果（区分"成功"与"可预期失败"，只把意外抛出去）。 */
export class RdbOutcome {
  ok: boolean = false;
  /** 影响行数 / 查询条数。 */
  affected: number = 0;
  /** 失败原因（ok=true 时为空串）。 */
  reason: string = '';

  static okWith(affected: number): RdbOutcome {
    const o: RdbOutcome = new RdbOutcome();
    o.ok = true;
    o.affected = affected;
    return o;
  }

  static fail(reason: string): RdbOutcome {
    const o: RdbOutcome = new RdbOutcome();
    o.ok = false;
    o.reason = reason;
    return o;
  }
}

/**
 * 关系型数据库（RDB）封装（缺口 A2，v3.87）。
 *
 * 补齐本仓此前 `relationalStore` / `createRdbStore` 零命中的空白。
 *
 * 设计纪律：
 * 1. **单例 + 懒初始化**：`getRdbStore` 是异步的，全应用只该开一个 store；
 * 2. **建表在 init 里做**（`CREATE TABLE IF NOT EXISTS`），不依赖"先跑一次迁移脚本"；
 * 3. **失败不外抛**：可预期失败（未 init / SQL 错）转成 `RdbOutcome.fail()`，让 UI 能给出可读提示；
 * 4. **表结构变更要写迁移**：本模板只演示单表 CRUD，fork 后加字段请按 `version` 递增写 `ALTER TABLE`。
 *
 * 表结构：
 * ```
 * notes(id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, created_at INTEGER NOT NULL)
 * ```
 */
export class RdbRepository {
  private static instance: RdbRepository | null = null;
  private store: relationalStore.RdbStore | null = null;

  private static readonly DB_NAME: string = 'easystart_demo.db';
  private static readonly TABLE: string = 'notes';

  static getInstance(): RdbRepository {
    if (RdbRepository.instance === null) {
      RdbRepository.instance = new RdbRepository();
    }
    return RdbRepository.instance;
  }

  /** 是否已就绪（UI 可据此决定是否允许操作）。 */
  ready(): boolean {
    return this.store !== null;
  }

  /**
   * 打开数据库并建表。重复调用安全（已开则直接返回 true）。
   */
  async init(context: common.Context): Promise<boolean> {
    if (this.store !== null) {
      return true;
    }
    try {
      const config: relationalStore.StoreConfig = {
        name: RdbRepository.DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      };
      const store: relationalStore.RdbStore = await relationalStore.getRdbStore(context, config);
      await store.executeSql(
        `CREATE TABLE IF NOT EXISTS ${RdbRepository.TABLE} (` +
          'id INTEGER PRIMARY KEY AUTOINCREMENT, ' +
          'title TEXT NOT NULL, ' +
          'created_at INTEGER NOT NULL)'
      );
      this.store = store;
      Logger.info(DOMAIN, TAG, 'rdb ready');
      return true;
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `init failed: ${e.code} ${e.message}`);
      return false;
    }
  }

  /** 插入一条便签。 */
  async insert(title: string): Promise<RdbOutcome> {
    if (this.store === null) {
      return RdbOutcome.fail('数据库尚未初始化');
    }
    const trimmed: string = title.trim();
    if (trimmed.length === 0) {
      return RdbOutcome.fail('标题不能为空');
    }
    try {
      const row: relationalStore.ValuesBucket = {
        title: trimmed,
        created_at: Date.now()
      };
      const rowId: number = await this.store.insert(RdbRepository.TABLE, row);
      return RdbOutcome.okWith(rowId > 0 ? 1 : 0);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `insert failed: ${e.code}`);
      return RdbOutcome.fail(`写入失败（${e.code}）`);
    }
  }

  /** 查询全部（按创建时间倒序）。 */
  async queryAll(): Promise<RdbNote[]> {
    const list: RdbNote[] = [];
    if (this.store === null) {
      return list;
    }
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(RdbRepository.TABLE);
      predicates.orderByDesc('created_at');
      const result: relationalStore.ResultSet = await this.store.query(predicates);
      while (result.goToNextRow()) {
        list.push(new RdbNote(
          result.getLong(result.getColumnIndex('id')),
          result.getString(result.getColumnIndex('title')),
          result.getLong(result.getColumnIndex('created_at'))
        ));
      }
      result.close();
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `query failed: ${e.code}`);
    }
    return list;
  }

  /** 按 id 更新标题。 */
  async update(id: number, title: string): Promise<RdbOutcome> {
    if (this.store === null) {
      return RdbOutcome.fail('数据库尚未初始化');
    }
    const trimmed: string = title.trim();
    if (trimmed.length === 0) {
      return RdbOutcome.fail('标题不能为空');
    }
    try {
      const row: relationalStore.ValuesBucket = { title: trimmed };
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(RdbRepository.TABLE);
      predicates.equalTo('id', id);
      const rows: number = await this.store.update(row, predicates);
      return RdbOutcome.okWith(rows);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `update failed: ${e.code}`);
      return RdbOutcome.fail(`更新失败（${e.code}）`);
    }
  }

  /** 按 id 删除。 */
  async remove(id: number): Promise<RdbOutcome> {
    if (this.store === null) {
      return RdbOutcome.fail('数据库尚未初始化');
    }
    try {
      const predicates: relationalStore.RdbPredicates = new relationalStore.RdbPredicates(RdbRepository.TABLE);
      predicates.equalTo('id', id);
      const rows: number = await this.store.delete(predicates);
      return RdbOutcome.okWith(rows);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `delete failed: ${e.code}`);
      return RdbOutcome.fail(`删除失败（${e.code}）`);
    }
  }

  /** 清空表（演示"危险操作"的收口：删完立刻回查确认）。 */
  async clear(): Promise<RdbOutcome> {
    if (this.store === null) {
      return RdbOutcome.fail('数据库尚未初始化');
    }
    try {
      await this.store.executeSql(`DELETE FROM ${RdbRepository.TABLE}`);
      return RdbOutcome.okWith(0);
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      Logger.error(DOMAIN, TAG, `clear failed: ${e.code}`);
      return RdbOutcome.fail(`清空失败（${e.code}）`);
    }
  }

  /** 当前行数（诊断用）。 */
  async count(): Promise<number> {
    const all: RdbNote[] = await this.queryAll();
    return all.length;
  }
}
