import { AppError, Logger, Result } from '@quizzyjoy/foundation';
import { ErrorMapper } from '@quizzyjoy/platform';

const DOMAIN: string = 'demo';
const TAG: string = 'HomeRepository';

/**
 * 模板能力目录项的目标（导航语义载荷，v3.38 收口为三项）。
 *
 * feature 不感知路由名：本枚举由**入口装配层** switch 映射到 `AppRoute` 常量后再 push
 * （与 DemoFeature 的 `DemoSample` 同一范式），feature 侧零 RouterManager import；
 * 枚举到路由名的映射唯一出处在 product 入口层。
 *
 * v3.38：场景子页（令牌 / 反馈 / 看板 / 表单 / 列表 / 搜索）已统一收口到示例 Tab 首页，
 * 本目录只留「模板已装好的基础设施」三项，避免同一入口在首页与目录各一份。
 */
export enum HomeTarget {
  /** 设置中心子页 */
  SETTINGS,
  /** 详情页范式（push 本项**对象**，示例「列表 → 详情」链路） */
  DETAIL,
  /** 账号登录页范式（v3.40 从设置域迁出，push 独立页） */
  ACCOUNT_SAMPLE,
  /** 设备能力（入口切换到底部「开发工具」Tab，不 push） */
  DEVICE
}

/**
 * 首页目录项模型（模板能力目录：一行一卡，点击由入口按 target 分发）。
 *
 * v3.26 起首页由「One..Four 占位卡」改为**能力目录**：卡片即模板能力入口，
 * fork 后把本文件的数据换成真实接口（或真实业务条目）即可，视图与装配无需改动。
 */
export class HomeItem {
  id: string = '';
  title: ResourceStr = '';
  description: ResourceStr = '';
  /** 点击目标（入口 switch 分发；默认落在详情页范式）。 */
  target: HomeTarget = HomeTarget.DETAIL;
  /** 详情页元信息标签（仅 DETAIL 项使用；HomeDetailView 对空数组安全）。 */
  tags: ResourceStr[] = [];
  /** 详情页正文段落（仅 DETAIL 项使用）。 */
  body: ResourceStr[] = [];

  constructor(id: string, title: ResourceStr, description: ResourceStr, target: HomeTarget) {
    this.id = id;
    this.title = title;
    this.description = description;
    this.target = target;
  }

  /** 链式设置详情标签（目录数据声明更紧凑）。 */
  withTags(tags: ResourceStr[]): HomeItem {
    this.tags = tags;
    return this;
  }

  /** 链式设置详情正文段落。 */
  withBody(body: ResourceStr[]): HomeItem {
    this.body = body;
    return this;
  }
}

/**
 * 数据仓库（Repository）。
 *
 * 三条约定：
 * 1. feature 内的数据获取一律走 Repository，View / ViewModel 不得直接发请求。
 * 2. 返回值用 Result<T> 表达"可预期的失败"，只有意外才 throw。
 * 3. 边界处（网络 / 存储 / 系统 API）统一用 ErrorMapper 把系统异常转成 AppError。
 *
 * 当前为模板能力目录（占位实现），接入真实接口时只替换本文件。
 */
export class HomeRepository {
  async fetchItems(): Promise<Result<HomeItem[]>> {
    Logger.info(DOMAIN, TAG, 'fetchItems start (placeholder)');
    try {
      const items: HomeItem[] = [
        new HomeItem('1', $r('app.string.home_item_settings_title'),
          $r('app.string.home_item_settings_desc'),
          HomeTarget.SETTINGS),
        new HomeItem('2', $r('app.string.home_item_detail_title'),
          $r('app.string.home_item_detail_desc'),
          HomeTarget.DETAIL)
          .withTags([
            $r('app.string.home_item_detail_tag_1'),
            $r('app.string.home_item_detail_tag_2'),
            $r('app.string.home_item_detail_tag_3')
          ])
          .withBody([
            $r('app.string.home_item_detail_body_1'),
            $r('app.string.home_item_detail_body_2'),
            $r('app.string.home_item_detail_body_3')
          ]),
        new HomeItem('3', $r('app.string.home_item_account_title'),
          $r('app.string.home_item_account_desc'),
          HomeTarget.ACCOUNT_SAMPLE)
      ];
      if (items.length === 0) {
        // 可预期失败：属于正常业务分支，用 Result 返回而非抛异常
        return Result.fail<HomeItem[]>(AppError.expected(1, 'empty data set', DOMAIN));
      }
      Logger.info(DOMAIN, TAG, `fetchItems done, size=${items.length}`);
      return Result.ok<HomeItem[]>(items);
    } catch (err) {
      // 意外失败：映射成 AppError 后仍以 Result 交给上层，由上层决定 UI 表现
      const appError: AppError = ErrorMapper.from(err, DOMAIN, 'fetchItems');
      return Result.fail<HomeItem[]>(appError);
    }
  }
}
