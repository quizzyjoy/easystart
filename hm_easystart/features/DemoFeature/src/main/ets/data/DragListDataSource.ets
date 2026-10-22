/**
 * 拖拽排序的数据源（缺口 A1 的配套数据层，v3.87）。
 *
 * 为什么单独成文件：拖拽排序的**状态迁移逻辑**（谁插到谁前面、边界怎么夹）比 UI 更容易写错，
 * 抽出来可以单测、可以被其它页面复用；视图只负责把 `onDragStart` / `onDrop` 的索引喂进来。
 *
 * 约定：
 * 1. `items` 是唯一真相，视图只读它渲染、只通过 `move()` 改它；
 * 2. `move()` 做**边界夹取**（from/to 越界直接忽略），调用方不需要自己判；
 * 3. 每次移动后 `version` 自增，供 `@ObjectLink` 感知（V2 里数组原地变更不会自动触发）；
 * 4. 不持有任何 UI 类型，纯数据 + 纯函数式变更。
 */

/** 一个可拖拽条目。 */
@Observed
export class DragItem {
  id: string = '';
  label: string = '';
  /** 语义色索引（0-4），仅用于视觉区隔，不参与排序逻辑。 */
  tone: number = 0;

  constructor(id: string, label: string, tone: number) {
    this.id = id;
    this.label = label;
    this.tone = tone;
  }
}

/** 拖拽排序数据源。 */
@Observed
export class DragListDataSource {
  /** 当前顺序（唯一真相）。 */
  items: DragItem[] = [];
  /** 变更计数：每次 move/reset 自增，供 @ObjectLink 感知数组原地变更。 */
  version: number = 0;

  /**
   * @param labels 初始标签（顺序即初始顺序）
   */
  constructor(labels: string[]) {
    this.reset(labels);
  }

  /** 重置为给定顺序（tone 按序号轮转，保证相邻条目不同色）。 */
  reset(labels: string[]): void {
    const next: DragItem[] = [];
    for (let i: number = 0; i < labels.length; i++) {
      next.push(new DragItem(`drag_${i}_${labels[i]}`, labels[i], i % 5));
    }
    this.items = next;
    this.version++;
  }

  /**
   * 把 `from` 位置的条目移动到 `to` 位置。
   *
   * 边界夹取：`from` / `to` 任一越界、或两者相等时直接返回（不改 version）。
   * 返回是否真的发生了移动，调用方可据此决定要不要给震动/提示。
   */
  move(from: number, to: number): boolean {
    const n: number = this.items.length;
    if (from === to || from < 0 || to < 0 || from >= n || to >= n) {
      return false;
    }
    const next: DragItem[] = this.items.slice();
    const picked: DragItem = next.splice(from, 1)[0];
    next.splice(to, 0, picked);
    this.items = next;
    this.version++;
    return true;
  }

  /** 当前顺序的标签串（诊断与测试用）。 */
  orderText(): string {
    return this.items.map((it: DragItem): string => it.label).join(' → ');
  }

  /** 条目数。 */
  size(): number {
    return this.items.length;
  }

  /** 按 id 找下标（找不到返回 -1）。 */
  indexOf(id: string): number {
    for (let i: number = 0; i < this.items.length; i++) {
      if (this.items[i].id === id) {
        return i;
      }
    }
    return -1;
  }
}
