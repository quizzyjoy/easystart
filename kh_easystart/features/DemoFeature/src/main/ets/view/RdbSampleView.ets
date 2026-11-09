import { AppFontSize, AppFontWeight, AppRadius, AppSpacing, DesignToken } from '@quizzyjoy/foundation';
import { BreakpointManager, WindowAdapter } from '@quizzyjoy/platform';
import { CommonToast } from '@easystart/app-component';
import { common } from '@kit.AbilityKit';
import { RdbNote, RdbOutcome, RdbRepository } from '../data/RdbRepository';

/**
 * 关系型数据库（RDB）示例（独立页，v3.87）。
 *
 * 补齐缺口 A2：本仓此前 `relationalStore` / `createRdbStore` 零命中。
 *
 * 演示的是**一条完整的持久化链路**，而不是「插入一条就完事」：
 * 1. **开库 + 建表**：进页面 `aboutToAppear` 调 `init()`，`CREATE TABLE IF NOT EXISTS`；
 * 2. **增**：输入标题 → `insert()` → **重新查询**（不是本地 push，避免"界面有、库里没有"）；
 * 3. **查**：`queryAll()` 按 `created_at` 倒序，`ResultSet` 逐行 `goToNextRow()` 取字段；
 * 4. **改**：点条目把它带回输入框 → 保存走 `update()`；
 * 5. **删**：单条删除 + 清空，两者都靠 `RdbPredicates` 而不是拼 SQL 字符串。
 *
 * 为什么每次操作后都重新查询：RDB 是**外部真相**，本地缓存数组一旦与库不同步，
 * 就会出现"删了又回来"这种最难查的问题。本页的做法对性能不友好但绝对正确，
 * 大规模列表应改成"按需分页查询 + 变更后局部刷新"。
 */
@ComponentV2
export struct RdbSampleView {
  @Local breakpoint: BreakpointManager = BreakpointManager.getInstance();
  @Local windowAdapter: WindowAdapter = WindowAdapter.getInstance();

  @Local notes: RdbNote[] = [];
  @Local inputText: string = '';
  @Local busy: boolean = false;
  /** 正在编辑的条目 id（0 = 新增模式）。 */
  @Local editingId: number = 0;
  @Local dbReady: boolean = false;

  private repo: RdbRepository = RdbRepository.getInstance();

  aboutToAppear(): void {
    this.bootstrap();
  }

  private async bootstrap(): Promise<void> {
    const ctx: common.Context = this.getUIContext().getHostContext() as common.Context;
    this.dbReady = await this.repo.init(ctx);
    if (!this.dbReady) {
      CommonToast.info($r('app.string.rdb_init_failed'));
      return;
    }
    await this.reload();
  }

  /** 重新查询（所有写操作之后都调它）。 */
  private async reload(): Promise<void> {
    this.notes = await this.repo.queryAll();
  }

  /** 新增或保存编辑。 */
  private async submit(): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    let outcome: RdbOutcome;
    if (this.editingId > 0) {
      outcome = await this.repo.update(this.editingId, this.inputText);
    } else {
      outcome = await this.repo.insert(this.inputText);
    }
    this.busy = false;
    if (!outcome.ok) {
      CommonToast.info(outcome.reason);
      return;
    }
    this.inputText = '';
    this.editingId = 0;
    await this.reload();
  }

  private async removeOne(note: RdbNote): Promise<void> {
    if (this.busy) {
      return;
    }
    this.busy = true;
    const outcome: RdbOutcome = await this.repo.remove(note.id);
    this.busy = false;
    if (!outcome.ok) {
      CommonToast.info(outcome.reason);
      return;
    }
    await this.reload();
  }

  private async clearAll(): Promise<void> {
    if (this.busy || this.notes.length === 0) {
      return;
    }
    this.busy = true;
    const outcome: RdbOutcome = await this.repo.clear();
    this.busy = false;
    if (!outcome.ok) {
      CommonToast.info(outcome.reason);
      return;
    }
    this.editingId = 0;
    this.inputText = '';
    await this.reload();
  }

  /** 点条目把它带回输入框（编辑模式）。 */
  private editOne(note: RdbNote): void {
    this.editingId = note.id;
    this.inputText = note.title;
  }

  private bp(): string {
    return `${this.breakpoint.breakpoint}`;
  }

  @Builder
  sectionTitle(title: string, hint: string) {
    Column({ space: 2 }) {
      Text(title)
        .fontSize(AppFontSize.TITLE_SM)
        .fontWeight(AppFontWeight.MEDIUM)
        .fontColor($r('app.color.app_text_primary'))
        .width('100%')
      Text(hint)
        .fontSize(AppFontSize.CAPTION)
        .fontColor($r('app.color.app_text_tertiary'))
        .width('100%')
    }
    .width('100%')
    .margin({ top: AppSpacing.LG, bottom: AppSpacing.SM })
    .alignItems(HorizontalAlign.Start)
  }

  @Builder
  noteRow(note: RdbNote) {
    Row({ space: AppSpacing.SM }) {
      Column({ space: 2 }) {
        Text(note.title)
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(`id=${note.id}`)
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .width('100%')
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Button('改')
        .fontSize(AppFontSize.CAPTION)
        .height(30)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .fontColor($r('app.color.qj_brand'))
        .borderRadius(AppRadius.FULL)
        .onClick((): void => {
          this.editOne(note);
        })
      Button('删')
        .fontSize(AppFontSize.CAPTION)
        .height(30)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .fontColor($r('app.color.app_text_secondary'))
        .borderRadius(AppRadius.FULL)
        .onClick((): void => {
          this.removeOne(note);
        })
    }
    .width('100%')
    .padding(AppSpacing.MD)
    .borderRadius(AppRadius.MD)
    .backgroundColor($r('app.color.app_bg_card'))
  }

  build() {
    Scroll() {
      Column({ space: AppSpacing.SM }) {
        Text($r('app.string.rdb_heading'))
          .fontSize(AppFontSize.TITLE)
          .fontWeight(AppFontWeight.BOLD)
          .fontColor($r('app.color.app_text_primary'))
          .width('100%')

        Text($r('app.string.rdb_intro'))
          .fontSize(AppFontSize.BODY_SM)
          .fontColor($r('app.color.app_text_secondary'))
          .lineHeight(AppFontSize.BODY_SM * 1.6)
          .width('100%')

        // 就绪状态（未就绪时禁用一切写操作）
        Row({ space: AppSpacing.XS }) {
          SymbolGlyph(this.dbReady ? $r('sys.symbol.checkmark_circle') : $r('sys.symbol.exclamationmark_circle'))
            .fontSize(14)
            .fontColor([this.dbReady ? $r('app.color.qj_brand') : $r('app.color.app_text_tertiary')])
          Text(this.dbReady ? '数据库已就绪 · easystart_demo.db / notes' : '数据库初始化失败')
            .fontSize(AppFontSize.CAPTION)
            .fontColor($r('app.color.app_text_tertiary'))
        }
        .width('100%')

        // ── 块 1：增 + 改 ─────────────────────────────────
        this.sectionTitle(this.editingId > 0 ? '2 · 改（update）' : '1 · 增（insert）',
          this.editingId > 0
            ? '正在编辑条目，保存后回到新增模式；写操作完成后一律重新查询。'
            : '输入标题点保存；插入后重新 query 拉回列表，不在本地 push。')

        Row({ space: AppSpacing.SM }) {
          TextInput({ text: this.inputText, placeholder: '一条便签' })
            .layoutWeight(1)
            .height(44)
            .fontSize(AppFontSize.BODY_SM)
            .backgroundColor($r('app.color.app_bg_card'))
            .borderRadius(AppRadius.MD)
            .onChange((value: string): void => {
              this.inputText = value;
            })
          Button(this.editingId > 0 ? '保存' : '添加')
            .fontSize(AppFontSize.BODY_SM)
            .height(44)
            .fontColor($r('app.color.app_text_on_brand'))
            .backgroundColor($r('app.color.qj_brand'))
            .borderRadius(AppRadius.MD)
            .enabled(this.dbReady && !this.busy)
            .onClick((): void => {
              this.submit();
            })
        }
        .width('100%')

        if (this.editingId > 0) {
          Button('取消编辑')
            .fontSize(AppFontSize.CAPTION)
            .height(32)
            .backgroundColor($r('app.color.app_bg_card'))
            .fontColor($r('app.color.app_text_secondary'))
            .borderRadius(AppRadius.FULL)
            .onClick((): void => {
              this.editingId = 0;
              this.inputText = '';
            })
        }

        // ── 块 2：查 + 删 ─────────────────────────────────
        this.sectionTitle(`3 · 查与删（query / delete）· 共 ${this.notes.length} 条`,
          '列表来自 queryAll() 的实时结果；「改」把条目带回输入框，「删」按 id 走 RdbPredicates。')

        if (this.notes.length === 0) {
          Column({ space: AppSpacing.XS }) {
            Text('还没有数据')
              .fontSize(AppFontSize.BODY_SM)
              .fontColor($r('app.color.app_text_tertiary'))
            Text('在上面输入一条保存后就会出现')
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_tertiary'))
          }
          .width('100%')
          .padding(AppSpacing.XL)
          .borderRadius(AppRadius.LG)
          .backgroundColor($r('app.color.app_bg_card'))
          .alignItems(HorizontalAlign.Center)
        } else {
          Column({ space: AppSpacing.XS }) {
            ForEach(this.notes, (note: RdbNote) => {
              this.noteRow(note)
            }, (note: RdbNote): string => `note_${note.id}_${note.title}`)
          }
          .width('100%')

          Button(`清空（${this.notes.length} 条）`)
            .fontSize(AppFontSize.CAPTION)
            .height(36)
            .backgroundColor($r('app.color.app_bg_card'))
            .fontColor($r('app.color.app_text_secondary'))
            .borderRadius(AppRadius.FULL)
            .enabled(!this.busy)
            .onClick((): void => {
              this.clearAll();
            })
        }

        // ── 表结构说明 ────────────────────────────────────
        this.sectionTitle('表结构',
          'fork 后加字段请按 version 递增写 ALTER TABLE，不要直接改 CREATE（老用户库里表已存在）。')

        Column({ space: AppSpacing.XS }) {
          ForEach([
            'notes(',
            '  id         INTEGER PRIMARY KEY AUTOINCREMENT,',
            '  title      TEXT NOT NULL,',
            '  created_at INTEGER NOT NULL',
            ')'
          ], (line: string) => {
            Text(line)
              .fontSize(AppFontSize.CAPTION)
              .fontColor($r('app.color.app_text_secondary'))
              .width('100%')
          }, (line: string): string => `ddl_${line}`)
        }
        .width('100%')
        .padding(AppSpacing.MD)
        .borderRadius(AppRadius.LG)
        .backgroundColor($r('app.color.app_bg_page_deep'))
        .alignItems(HorizontalAlign.Start)

        Text($r('app.string.rdb_footer'))
          .fontSize(AppFontSize.CAPTION)
          .fontColor($r('app.color.app_text_tertiary'))
          .lineHeight(AppFontSize.CAPTION * 1.6)
          .width('100%')
          .margin({ top: AppSpacing.LG })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: DesignToken.contentMaxWidth(this.bp()) })
      .padding({
        left: DesignToken.pagePadding(this.bp()),
        right: DesignToken.pagePadding(this.bp()),
        top: AppSpacing.MD,
        bottom: DesignToken.tabPageBottomPadding(this.bp(), this.windowAdapter.bottomAvoidVp)
      })
    }
    .width('100%')
    .height('100%')
    .backgroundColor($r('app.color.app_bg_page'))
    .scrollBar(BarState.Off)
    .edgeEffect(EdgeEffect.Spring)
  }
}
