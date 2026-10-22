/**
 * 拖拽排序的数据层（v3.91 改成纯函数）。
 *
 * **为什么改成纯函数**：V2 里 `@Observed` 类的字段变更不会让持有它的 `@Local` 刷新
 * （`@Observed` 只对 `@ObjectLink` 子组件生效）。原来 `DragListDataSource` 是 `@Observed` 类、
 * 视图拿 `@Local source`，结果 `reset()` 改了 `source.items` 视图毫无反应——
 * 重置按钮"无效"就是这个原因。
 *
 * 现在视图持 `@Local items: DragItem[]`，所有变更都**整体替换数组**（`this.items = 新数组`），
 * V2 才能检测到并重渲染。本文件只剩纯函数，不持有状态。
 */

/** 一个可拖拽条目。 */
export class DragItem {
  readonly id: string;
  readonly label: string;
  readonly tone: number;

  constructor(id: string, label: string, tone: number) {
    this.id = id;
    this.label = label;
    this.tone = tone;
  }
}

/** 拖拽排序的纯函数集合（无状态）。 */
export class DragListDataSource {
  /** 初始顺序。 */
  static readonly DEFAULT_LABELS: string[] = ['设计令牌', '断点布局', '主题切换', '多端装配', '无障碍'];

  /** 按标签列表建条目（tone 按序号轮转，保证相邻不同色）。 */
  static create(labels: string[]): DragItem[] {
    const next: DragItem[] = [];
    for (let i: number = 0; i < labels.length; i++) {
      next.push(new DragItem(`drag_${i}_${labels[i]}`, labels[i], i % 5));
    }
    return next;
  }

  /** 恢复默认顺序（重置按钮用）。 */
  static reset(): DragItem[] {
    return DragListDataSource.create(DragListDataSource.DEFAULT_LABELS);
  }

  /**
   * 把 `from` 位置的条目移到 `to` 位置，**返回新数组**。
   *
   * 边界夹取：任一越界或两者相等时原样返回（调用方可比较引用判断是否变化）。
   */
  static move(items: DragItem[], from: number, to: number): DragItem[] {
    const n: number = items.length;
    if (from === to || from < 0 || to < 0 || from >= n || to >= n) {
      return items;
    }
    const next: DragItem[] = items.slice();
    const picked: DragItem = next.splice(from, 1)[0];
    next.splice(to, 0, picked);
    return next;
  }

  /** 当前顺序的标签串（诊断与测试用）。 */
  static orderText(items: DragItem[]): string {
    return items.map((it: DragItem): string => it.label).join(' → ');
  }

  /** 与默认顺序是否一致（用于「重置」按钮的可用态）。 */
  static isDefaultOrder(items: DragItem[]): boolean {
    const labels: string[] = DragListDataSource.DEFAULT_LABELS;
    if (items.length !== labels.length) {
      return false;
    }
    for (let i: number = 0; i < items.length; i++) {
      if (items[i].label !== labels[i]) {
        return false;
      }
    }
    return true;
  }
}
