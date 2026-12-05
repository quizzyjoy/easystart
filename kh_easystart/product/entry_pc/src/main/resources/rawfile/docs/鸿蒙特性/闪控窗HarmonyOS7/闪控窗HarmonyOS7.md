# 鸿蒙开发实战·HarmonyOS7专题：闪控窗——临境声场悬浮播控实战

> **摘要**：`@ohos.window.floatView` 是 HarmonyOS 7（API 26）的新能力，能让应用在其他应用之上挂一块自己的播控面板。这篇把临境声场的闪控窗从 0 做到上架：该不该用、权限怎么过、两种形态怎么做，以及六个真实踩过的坑。

> **本篇判据**：判断一个功能该不该做成闪控窗——**单一功能、跨应用可见、一键可控**三条同时成立才值得做；只想切歌暂停就接 AVSession，想把整个主界面浮起来就是能力超配。

> **关于代码**：实例为已上架 AppGallery 的临境声场；环境 DevEco Studio 26 / HarmonyOS 7（API 26）/ Pura X Max 模拟器（940×664 vp 窗口，密度 2.75）。

## 一、先想清楚：你到底该不该用闪控窗

音乐类 App 想在“用户用别的应用时”还能控播，有三种做法，我全试过：

| 方案 | 跨应用可见 | 退后台是否失效 | 用户心智 | 成本 |
| --- | --- | --- | --- | --- |
| 应用内弹窗 / 半模态 Sheet | 否 | 失效 | 自然 | 极低 |
| 系统播控中心（接 AVSession） | 能 | 不失效 | 很强，但**承载不了自定义 UI** | 低（必接） |
| **闪控窗 floatView** | 能 | 不失效 | 略陌生，需要自解释 | 高（权限 + 适配） |

关键判断是第二列和第三列：**系统播控中心能显示歌名封面、能切歌，但装不下你的完整播控面板**（音量行、歌词翻页、自定义按钮）。闪控窗补的正是这一段。

还有个红线：闪控窗的定位是「承载**单一功能**的跨应用轻量窗口」。我曾想用它承载整个播放器，结果一是尺寸放不下，二是审核也过不去——它不该变成第二个主界面。

### 它和 AVSession 是两条控制通道

接入闪控窗之后，你的播放器会同时被三处驱动：应用内 UI、系统播控中心、闪控窗。**这三处的状态必须收口**，否则会互相打脸。

我的做法是：闪控窗页面不自己持有播放状态，只读 ViewModel；闪控窗里的按键也不直接调播放器，而是调 ViewModel 的同一套方法。

反面教材我也写过：早期闪控窗直接用 `avPlayer.pause()`，播控中心那边的会话状态没更新，用户看到「窗里暂停了、播控中心还在播」。这类 bug 不会崩，但很难查，因为两套 UI 各自看都对。

### 和画中画、闪控球、应用内浮层怎么选

四个方案经常被混为一谈，适用场景差别很大：

| 方案 | 谁来显示 | 能否跨应用 | 适合什么 | 主要限制 |
| --- | --- | --- | --- | --- |
| **闪控窗**（本篇） | 应用创建，系统托管 | 能 | 播控、通话、录屏这类**轻操作**入口 | 尺寸受系统限位，不能改位置 |
| 画中画 | 应用创建 | 能 | 视频、直播这类**画面**内容 | 与闪控窗**互斥**，形态由系统定 |
| 闪控球 | 系统能力 | 能 | 快捷入口 | 只做入口，不承载内容；**可与闪控窗绑定互切** |
| 应用内悬浮层 | 应用自己画 | **不能** | 应用内常驻入口 | 切走应用就看不见 |

一句话区分：要跨应用看见、内容又是**控制**，选闪控窗；要跨应用看见、内容是**画面**，选画中画；只要一个入口，用闪控球。

还有一个常见误读：**闪控窗和闪控球不是二选一**。官方给闪控窗留了 `bind()` / `unbind()`，两者绑定后可以互相切换——用户点球展开成窗、把窗收进球。想同时要「轻入口」和「完整面板」，正确做法是两个都接，而不是挑一个。

真正互斥的是**画中画**：画中画在显示时再启动闪控窗，会拿到 `1300034`。

## 二、权限：它是 system_basic，不是普通权限

这是最容易翻车的地方。我先写了代码，运行起来系统弹出授权框、点了允许就能跑，于是顺手在 `module.json5` 里只写了 `user_grant`。

**这个判断是错的。** 查 SDK 里的 `PermissionDefinitions.json`：

```json
{
  "name": "ohos.permission.FLOAT_VIEW",
  "grantMode": "user_grant",
  "availableLevel": "system_basic",
  "availableType": "NORMAL",
  "since": "26.0.0",
  "provisionEnable": true
}
```

`grantMode=user_grant` 只说明“要用户点同意”，**`availableLevel=system_basic` 说明它是受限开放权限（ACL）**，必须在 AGC 申请，否则上架审核过不了。

### 从 AGC 申请 ACL

申请入口：AGC → 选择应用 → 项目设置 → **ACL 权限** → 搜 `FLOAT_VIEW` → 勾选（图中这一步）：

![图1 AGC 的 ACL 权限申请页，搜索“闪控”后勾选 FLOAT_VIEW]($rawfile("docs/鸿蒙特性/闪控窗HarmonyOS7/图片/01-01-ACL权限申请页.webp"))

申请材料里有两块要提前准备，别到提审时才补：

**申请原因（限 256 字符）**。我的写法是三句话：先说场景（用户切走后仍需控制播放），再说为什么不用现成方案（系统播控中心装不下自定义 UI、画中画是画面不是控制），最后说最小化承诺（只承载单一播控功能、不弹广告、不遮挡输入法）。

**用户授权路径 + 演示视频**。视频要覆盖「用户主动开启」的完整链路：应用内入口 → 权限弹窗 → 允许 → 窗挂出来 → 关闭。审核看的不是你功能多强，而是「用户是否知情、可随时关掉」。

运行时申请要注意两点：**别在启动流程里申请**（用户还没理解为什么需要悬浮），要放在用户主动点的那个入口里。

```typescript
const result = await atManager.requestPermissionsFromUser(ctx, ['ohos.permission.FLOAT_VIEW']);
// 用户勾了“禁止且不再询问”时，这里会静默返回未授权 → 引导去设置页，而不是继续弹
if (!granted) {
  PromptUtil.showToast(ctx, { message: '需要「悬浮窗」权限才能在其他应用上显示播控' });
  // 兜底：拉起权限设置页，或直接把入口置灰并写清原因
}
```

我给被拒分支留的出口是：把入口行变成“去授权”，点一下跳应用详情页的权限页；用户授权回来再走创建流程。

`module.json5` 里正常声明即可（`user_grant` 仍需运行时申请），完整写法见第三节步骤 1。

## 三、教程：从零跑通常规态

这一节是可以照着敲的顺序。先把边界和接口看一遍，再按五步走。

### 动手前：七条边界

每个边界都对应一次真实的失败：

| 项目 | 约束 |
| --- | --- |
| API 版本 | **26 起**（`@ohos.window.floatView`） |
| 系统能力 | `SystemCapability.Window.SessionManager` |
| 权限 | `ohos.permission.FLOAT_VIEW`，`user_grant` + **`system_basic`（必须过 ACL）** |
| 实例数 | 同应用**仅 1 个**；启动第二个返回 `1300033` |
| 与闪控球的关系 | **可绑定配合**：`bind()` 后可互相切换（收进球 / 从球展开），不是互斥 |
| 与画中画的关系 | **互斥**：画中画正在显示时启动闪控窗返回 `1300034` |
| 模型 | 仅 Stage 模型 |
| 启动条件 | 仅应用在前台时可启动 |

低版本设备不用走这条链路：`isFloatViewEnabled()` 在 API 23 上返回 `false`，调用方据此直接隐藏入口。

### 动手前：五个错误码

错误码是排障的第一手线索：

| 错误码 | 含义 | 通常原因 |
| --- | --- | --- |
| `1300002` | 窗口状态异常 | context 不对、系统异常 |
| `1300016` | 参数错误 | 模板类型非法 |
| `1300031` | 当前状态不支持该操作 | 未到 `STARTED` 就读属性 |
| `1300033` | 实例数超限 | 已有一个闪控窗在跑 |
| `1300034` | 与互斥形态冲突 | 画中画正在显示（闪控球不算互斥） |

### 动手前：接口长什么样

`@ohos.window.floatView` 整个模块只有 5 个导出函数：

| 函数 | 作用 |
| --- | --- |
| `isFloatViewEnabled()` | 设备/系统是否支持闪控窗（**先判断再往下走**） |
| `create(config)` | 创建，返回 `FloatViewController` |
| `getFloatViewLimits(templateType)` | 拿系统允许的尺寸区间与比例区间 |
| `bind` / `unbind` | 与闪控球绑定/解绑 |

`FloatViewController` 有 15 个方法，常用的就这些：

```typescript
setUIContext(path, storage?)      // 加载页面（必须在 main_pages.json 里）
setUIContextByName(name, storage?)
setWindowSize(size)               // 改尺寸，也只能改尺寸
switchTemplate(property)          // 切 ROUNDED_RECTANGLE / HORIZONTAL_BAR
start() / stop()
getWindowProperties()             // 仅在 STARTED 后可用
onStateChange / onRectChange / onLimitsChange
```

**最重要的一条结论**：控制器**没有设置位置的 API**（没有 `move`、没有 `setPosition`）。位置完全由用户拖拽 + 系统决定，你只能通过 `onRectChange` **读**到当前矩形（我是靠这个知道 mini 态贴在左边还是右边）。翻遍 d.ts 也只能接受这个事实：想代码里“吸附到右上角”的别惦记了。

### 动手前：三个入口，一条状态源

闪控窗上线后，播控会被三处驱动：**应用内 UI、系统播控中心、闪控窗**。如果各自直接调播放器，三处状态一定对不上。

做法是收口：闪控窗页面不持有播放状态，只读 ViewModel；窗里的按键也不直接调播放器，而是调 ViewModel 的方法，由 ViewModel 负责「改播放器 + 更新 AVSession 的 `setAVPlaybackState` + 通知其他订阅者」。

### 步骤 1：工程准备

`module.json5` 声明权限（`user_grant` 也要运行时申请）：

```json5
"requestPermissions": [
  {
    "name": "ohos.permission.FLOAT_VIEW",
    "reason": "$string:permission_float_view_reason",
    "usedScene": { "abilities": ["EntryAbility"], "when": "inuse" }
  }
]
```

闪控窗里加载的页面必须在 `main_pages.json` 注册，否则 `setUIContext` 会失败：

```json
{ "src": ["pages/Index", "pages/FloatViewPage"] }
```

### 步骤 2：能力探测与权限申请

先判断设备支不支持，再谈权限，两件事的顺序不能反：

```typescript
async ensureReady(ctx: common.UIAbilityContext): Promise<boolean> {
  // 1) 设备/系统是否支持闪控窗
  if (!floatView.isFloatViewEnabled()) return false;

  // 2) 运行时申请权限，用户拒绝过就不再骚扰
  const atManager = abilityAccessCtrl.createAtManager();
  const result = await atManager.requestPermissionsFromUser(ctx, ['ohos.permission.FLOAT_VIEW']);
  if (result.authResults[0] === 0) return true;

  // 3) 被拒绝：给出口，不循环弹窗
  PromptUtil.showToast(ctx, { message: '需要「悬浮窗」权限才能在其他应用上显示播控' });
  return false;
}
```

### 步骤 3：创建控制器并加载页面

```typescript
const ctrl = await floatView.create({
  context: ctx,
  templateType: floatView.FloatViewTemplateType.ROUNDED_RECTANGLE
});

// 页面路径必须在 main_pages.json 里
await ctrl.setUIContext('pages/FloatViewPage');
```

### 步骤 4：等 STARTED 再读属性、补避让

`getWindowProperties()` 只在 `STARTED` 之后有效，提前读会抛 `1300031`：

```typescript
ctrl.onStateChange((info) => {
  if (info.state === floatView.FloatViewState.STARTED) {
    this.applyAvoidArea(ctrl, this.cardSize);
  }
});

await ctrl.start();
```

避让的关键是**窗口高度 = 卡片高度 + titlebar 高度**，因为 titlebar 盖在窗口上层、不占你的布局：

```typescript
private applyAvoidArea(ctrl: floatView.FloatViewController, card: window.Size): void {
  const avoidTopPx = this.readAvoidTopPx(ctrl);   // 系统标题栏实际高度
  const size = { width: card.width, height: card.height + avoidTopPx };
  ctrl.setWindowSize(size);
  AppStorage.setOrCreate('floatViewAvoidTopVp', px2vp(avoidTopPx));
}
```

### 步骤 5：切换形态与收尾

```typescript
// 切 mini 态：横条模板
await ctrl.switchTemplate({
  templateType: floatView.FloatViewTemplateType.HORIZONTAL_BAR
});

// 切回常规态
await ctrl.switchTemplate({
  templateType: floatView.FloatViewTemplateType.ROUNDED_RECTANGLE
});

// 收尾：先 stop 再释放引用，避免 1300031/1300033
await ctrl.stop();
```

页面结构上只需要一个根容器，按形态切两层内容：

```typescript
build() {
  Stack() {
    if (this.isMini) {
      MiniBar({ vm: this.vm })      // 图标 + 一行歌词
    } else {
      ExpandedCard({ vm: this.vm }) // 封面 + 播控 + 歌词翻页
    }
  }
  .hitTestBehavior(this.isMini ? HitTestMode.Transparent : HitTestMode.Default)
}
```

完整的判定顺序是：**`isFloatViewEnabled()` → 权限 → `create()` → `setUIContext()` → 监听 `STARTED` → 补避让 → `start()`**。少任何一步，表现都是「窗出来了但不对」。

## 四、两种形态：常规态给信息，mini 态给不打扰

闪控窗只有两个标准模板：`ROUNDED_RECTANGLE`（常规态）和 `HORIZONTAL_BAR`（mini 态）。

![图2 实机三态一行：mini 态横条、展开态封面页、展开态歌词页，同一份 FloatViewPage]($rawfile("docs/鸿蒙特性/闪控窗HarmonyOS7/图片/02-05-三态一行.webp"))

### 常规态：播控与歌词两页

**常规态**我做成了两页，第一页播控，第二页歌词。同一张卡里横向翻页，底部小圆点指示。

![图3 常规态第一页：封面 + 歌名 + 进度 + 五个控制键 + 音量行]($rawfile("docs/鸿蒙特性/闪控窗HarmonyOS7/图片/03-02-常规态-播控页.webp"))

![图4 常规态第二页：五行歌词，当前行高亮]($rawfile("docs/鸿蒙特性/闪控窗HarmonyOS7/图片/04-03-常规态-歌词页.webp"))

两页之间用了最轻的实现：一个横向 `Swiper`，指示条压到卡片底部（`indicatorAtBottom`）。这样不用自己写手势，也不用处理翻页动画。

视觉上有两个细节值得记：

- **背景不能是纯色**。窗口是浮在别人应用上的，纯色会像贴了块板子。我用封面高斯模糊做底，再叠一层半透明遮罩。
- **控件要能一眼分清主次**。播放键是实心圆钮（尺寸比其余键大一档），其余四键是描边样式。

### mini 态：只剩一行

**mini 态**的窗口高度被系统固定（实测窗口约 37vp，规范里内容区是 32vp），这直接决定了内容取舍：

![图5 mini 态：只剩应用图标、一行歌词，以及系统形态键与关闭键]($rawfile("docs/鸿蒙特性/闪控窗HarmonyOS7/图片/05-04-mini态32vp.webp"))

32vp 里塞不下“图标 + 歌名 + 播放 + 上一首 + 下一首”。我最初的版本放满了，结果每个热区不到 24vp，点起来像抽奖。

最后的方案是**只留三样**：应用图标、一行歌词（超出走滚动）、系统自带的形态键与关闭键。播放控制全部交给常规态，mini 态的定位就是「让你知道在放什么」。

## 五、六个高频坑

原始清单更长，去重后真正会重复踩的是六条。每条只留「现象 → 根因 → 一行解法」：

| # | 现象 | 根因 | 解法 |
| --- | --- | --- | --- |
| 1 | mini 态拖不动 | 页面盖住了系统标题栏的手势区 | mini 根节点 `HitTestMode.Transparent`，常规态保持 `Default` |
| 2 | 读属性抛 `1300031` | 没等到 `STARTED` | 在 `onStateChange` 里收到 `STARTED` 再读 |
| 3 | 卡片顶部被 titlebar 盖住 | titlebar 盖在窗口上层、不占布局 | 窗口高度 = 卡片高 + `avoidTopPx` |
| 4 | mini 态内容忽左忽右被裁 | 左右系统按钮宽度不等 | 左右内缩分开算，顶部不缩 |
| 5 | 切形态后避让值是旧的 | 服务写避让值是异步的 | `onAreaChange` 里重新轮询，别同步读 |
| 6 | 窗里暂停，播控中心还在播 | 窗直接调了播放器，没更新 `AVSession` | 所有入口走 ViewModel，由它统一改状态 |

两条不在表里、但必须单独说的：

**热区。** mini 态内容区只有 32vp，减掉内边距可点区可能不到 24vp。做法是按钮容器 `height('100%')` 撑满条高，图标只占其中 13vp —— 看得见的是图标，点得准的是整条。

**调试边框。** 本地对布局时容易加描边（一圈红绿线），提审忘了关就是一次驳回。把它抽成 `DebugOverlay.SHOW_BORDERS = false`，提审前全局 grep 一遍。

## 六、结论：什么场景别用它

写完这套东西，我的判断是：

### 适合的三类场景

**适合**：音乐/听书/直播类，需要在其他应用上维持“一眼可见 + 一键可控”的单一功能面板。

### 不适合的四种场景

**不适合**：

- 只想切歌暂停 → 接 AVSession 即可，系统播控中心免费给你这块；
- 想把应用主界面整个浮起来 → 那是全局悬浮窗（`TYPE_FLOAT`），能力超配、权限更大、审核更严；
- 期待代码控制窗口位置 → 这个 API 不提供，位置归用户和系统；
- 想在窗口里做复杂交互（长列表、拖拽排序）→ 小尺寸下热区与手势都会打架。

**我放弃过的方案**：用 `window.TYPE_FLOAT` 做全局悬浮窗（权限更大且定位不符）；在 mini 态里塞满五个控制键（热区灾难）；把歌词做成无限列表（滚动和拖窗抢手势）。

最后一个血泪提醒：上线前把调试边框开关关掉。我吃过一次差点带着红色边框提审的亏。

如果让我给同类应用一句建议：**先把 AVSession 接完整，再决定做不做闪控窗**。因为前者是所有播控形态的基础，后者只是其中一种外显方式。

## 七、上线前检查清单

我把它当成提审前的固定动作：

- [ ] `isFloatViewEnabled()` 为 false 时，入口整行隐藏（不要显示灰态，用户会点）
- [ ] 权限被拒有出口，且不会循环弹窗
- [ ] `SHOW_BORDERS = false`（全局 grep 一遍）
- [ ] ACL 申请已通过，`module.json5` 的 `FLOAT_VIEW` 声明与 AGC 勾选一致
- [ ] 演示视频覆盖“用户主动开启”的完整路径
- [ ] 竖屏 / 横屏 / 折叠展开三种形态各拖一次、各切一次 mini
- [ ] 退后台、锁屏、来电各一次，确认状态能恢复或干净退出

## 参考

- [@ohos.window.floatView（闪控窗）API 参考](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/js-apis-floatview)：模块接口、错误码 1300031 等
- [闪控球和闪控窗（UX 设计规范）](https://developer.huawei.com/consumer/cn/doc/doccenter-ux-design/floatview-0000002624640357)：常规态与 mini 态的尺寸与交互规格
- [窗口类型开发概述](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/window-type-overview)：闪控窗、闪控球与全局悬浮窗的对比
- SDK `PermissionDefinitions.json`：`FLOAT_VIEW` 权限等级的事实来源

> 文中截图均取自 Pura X Max 模拟器；图示界面文字已确认不含账号、企业等敏感信息。
