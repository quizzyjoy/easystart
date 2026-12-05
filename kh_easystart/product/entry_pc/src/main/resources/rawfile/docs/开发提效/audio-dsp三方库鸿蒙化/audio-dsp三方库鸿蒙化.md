# 用 HarmonyOS Dev Assistant 做三方库鸿蒙化：从零到 OHPM 上架

> **摘要**：教程向，目标只有一个：把「一个库从零做到能上 OHPM」这条流程走通，看清哪些环节能交给 Dev Assistant（下文简称「它」），哪些必须人来接。
>
> 全过程三段会话：一句需求跑出 0.1.0 并进入审核（338.5 秒）；一句「继续补 demo 和测试」（365.1 秒）；一句「0.2.0 发布」（38 秒）。
>
> 读完你能照着做一遍，也知道每一步该验什么。

> **案例**：`@quizzyjoy/audio-dsp`，Apache-2.0，已提交 OHPM 审核。文中耗时、包体与审核单时间戳均来自 DevEco 会话记录与 OHPM 个人中心。

## 一、项目背景

`@quizzyjoy/audio-dsp` 是一个鸿蒙端的音频分析库，定位很窄：**只做分析，不做解码、不做播放**。解码交给 `@ospark/free-pcm` 或 ffmpeg，播放交给 `AVPlayer` / `AudioRenderer`，它只吃 PCM，吐出频谱、波形、RMS 与峰值。

之所以从这个切口进去，是因为 OHPM 上刚好缺这一层：

| 能力 | OHPM 现状 |
| --- | --- |
| 解码 / 播放 | 有多个（opus/ogg、ffmpeg 封装、播放器） |
| 变速变调 | 2 个 soundtouch 移植（下载 20 / 105，且 LGPL） |
| 均衡 | 1 个 |
| **FFT / 频谱 / 波形 / 节拍** | **0** |

下游都在，中间那层「把 PCM 变成可看的数据」没人做。做可视化、做节拍灯、做电平表的人，要么自己写 FFT，要么把 LGPL 的库拖进商业项目。这个库填的就是这个空位。

它也只做分析这件事，边界清楚，用来演示「从零做一个库再到上架」正好：不会在「这个库该管多少事」上纠缠。

仓库门面也能对上这套定位：包名 `@quizzyjoy/audio-dsp`、组织 `quizzyjoy`、许可 Apache-2.0，README 开头就把「只做分析，不做解码、不做播放」写死，下面紧跟的正是上面那张空位表。语言构成 ArkTS 46.78%、C++ 35.47%、Markdown 9.15%、JavaScript 6.62%、CMake 1.24%，一半胶水、一半原生，符合「ArkTS 收口 + NAPI 干活」的分工。

![图 1 AtomGit 上的 audio-dsp 仓库首页：包名、组织、许可证与定位写在最前面，语言构成里 C++ 占 35.47%（右侧 Watch / Star / Fork 还都是 0）]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/01-14-AtomGit仓库.webp"))

本次目标是把这条路走通：从一个空目录开始，经三段会话到提交 OHPM 审核。期间有三处必须人来接手，建仓库、开自动签名、点提交，其余环节都能交给它。后面五节按这条线展开，每节都说清「你说什么、它做什么、你验什么」。

![图 2 走完流程后的产物：Mate 80 真机上的 demo，selftest PASS、30 fps，四屏分别覆盖低频、中频、高频与暂停]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/02-01-真机预览-四联.webp"))

## 二、准备：装插件、选模式

### 安装照上一篇即可

- 鸿蒙开发者社区：[HarmonyOS Dev Assistant 全流程实践：装、配、用](https://developer.huawei.com/consumer/cn/blog/topic/03230792754731256)
- CSDN：[同篇](https://blog.csdn.net/bagayalucaonima/article/details/171205174)

装完确认三件：华为账号实名、DevEco 路径填到安装目录、模型接上。

### 关键是选对模式

这篇用的是 **三方库鸿蒙化**，不是一多适配。它的输入框提示语写着：「打开 Flutter、RN 或安卓原生三方库目录，输入鸿蒙化适配需求」。模式选错，后面全是废动作。

本次环境：DevEco Studio 26、HarmonyOS 6.1.0(23)、DeepSeek V4.1 Flash。

## 三、第一步：把需求说清楚

### 指令里放三个要素

07:12，我在一个空目录里说了第一句：

```
目标：做 audio-dsp 的鸿蒙三方库适配，完工后发布至 ohpm 中心仓
```

拆开就是三要素：**对象**（哪个库、什么形态）、**完工标准**（能发布，不是能编译）、**终点**（ohpm 中心仓）。技术路线与目录结构都没写，留给它判断。

### 最容易写错的两处

**漏掉终点。**「帮我把这个库适配到鸿蒙」这种说法，它会在代码写完就停，包结构、三件套、发布检查都要再来一轮。

**替它选实现。** 指定「用某某库」看着省事，实际是把选型从它手里拿走了，而选型恰恰是它做得比较稳的一环。

### 它交回什么

338.5 秒后：

```
audio-dsp/
├── README.md / SPEC.md / CHANGELOG.md / LICENSE / NOTICE / THIRD_PARTY_NOTICES.md
└── harmony/
    └── library/              # HAR 模块 = OHPM 包
        ├── Index.ets         # 对外入口
        ├── src/main/ets/     # ArkTS API
        ├── src/main/cpp/     # NAPI + kissfft（BSD-3，已 vendored）
        └── README / CHANGELOG / LICENSE / THIRD_PARTY_NOTICES
```

![图 3 07:12 那句需求与 338.5 秒的产出：交付物树、实现说明、构建与验证表]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/03-02-会话-指令与0.1.0产出.webp"))

### 不产出功能的两个文件，别忽略

`SPEC.md` 把范围与数据契约写死：做什么、不做什么、输入输出是什么。后面所有实现以它为准，改需求先改它。

三件套（LICENSE、NOTICE、THIRD_PARTY_NOTICES）是审核要看的东西；vendored 了第三方库，更要写清版本与许可。

这两样不产出一行功能代码，但决定这个库能不能过审、能不能被商业项目引。

## 四、第二步：验收它交付的东西

### 它会报一堆数字

release HAR 917.7 kB、17 个文件、覆盖 arm64-v8a 与 x86_64；自研 lint 0 error / 0 warn；本地 `ohpm install` 该 HAR 成功。

数字参考即可，真正的验收只有两条：

### 你只需要验两条

- **能不能被引**：新建空工程，`ohpm install` 这个 HAR，写一行 import 跑通
- **包结构对不对**：解包看有没有多余源码，`.d.ts` 是否齐全

第一条最值得做。自己装自己的包，是发现「包名、入口、类型声明」问题最快的办法。

### 第一轮验收清单

| 看什么 | 通过标准 |
| --- | --- |
| 工程结构 | `harmony/library` 是独立 HAR 模块，入口只有一个 `Index.ets` |
| 规范件 | SPEC 有范围与数据契约，三件套写明第三方库版本与许可 |
| 包体 | 解包后没有多余源码，`.d.ts` 齐全，体积在合理范围 |

三样都过，才值得往下补 demo。第一轮返工的代价比补测试大得多。

## 五、第三步：补 demo 与测试

### 一句「继续」，接上它自己的待办

07:21，第二句：

```
Github仓我会交给其他agent创建，接下来你继续完善该库的示例demo工程与单元测试
```

365.1 秒后提交 `7a840a3`。demo 不需要麦克风权限：信号自己合成，基频加谐波，频谱上能看到多个峰；首屏直接显示原生自检 `selftest PASS/FAIL`。

![图 4 第二句「继续补 demo 与单元测试」与产出：demo 元素、合成音说明、以及需要你在 DevEco 里点的那一步]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/04-04-会话-demo与测试.webp"))

### demo 不是可选项

OHPM 审核会看「开源代码仓库 + demo」。只有 HAR 没有跑起来的截图，审查看不出可用性，读者也不敢引。

首屏放自检结果是个划算的设计：拿到 demo 的人打开就能判断「这个库在这台机器上行不行」，不用先读 README。

这一步你必须动手：DevEco 里 Project Structure → Signing Configs → 勾选 Automatically generate signature，然后选 `entry` 运行。签名材料落本机，`build-profile.json5` 里的凭据不入库（`git update-index --skip-worktree` 排除），换机重新生成。

### 测试分三层

| 层 | 谁跑 | 验什么 |
| --- | --- | --- |
| 原生自检 | 设备上，一行调用 | 标准音的峰值频带、静音、波形范围、电平容差 |
| Hypium 设备测试 | 设备上 | 调用契约、归一化、频带落点 |
| 一致性检查脚本 | 本地或 CI，无需 SDK | 版本一致、README 九要素、三件套、原生源文件 |

第一层最值钱：它把「算法对不对」变成设备上可跑的布尔值，还贴在 demo 首屏。

### 一个必踩的坑：自检 PASS，界面不动

第一版 demo 首屏 PASS，读数却全是 0、频谱条不动。两处 ArkUI 细节：`ForEach` 用纯索引当键，节点只标脏不重建；读数用 `@Builder` 传值，值变了不重算。键改成「索引加值」、读数改成 `@Prop` 组件属性，才动起来。

![图 5 修复前的实机截图：selftest 是 PASS，读数全 0、频谱条平]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/05-08-修复前-界面静止.webp"))

记住这条：**自检 PASS 只证明算法对，不证明界面活着**。

## 六、第四步：发布前自检

### 三条命令

```bash
# 1) 一致性检查（无需 SDK，CI 可跑）
node scripts/check-release.mjs

# 2) 包结构 lint（严格模式）
npx @quizzyjoy/ohpm-lint harmony/library/build/default/outputs/default/library.har --strict

# 3) 能否上架
ohpm prepublish harmony/library/build/default/outputs/default/library.har
```

### 两个容易误判的输出

| 输出 | 是不是问题 |
| --- | --- |
| `contains source code` | 不是。字节码 HAR 的通用告警，解包确认只有 `.d.ts` 即可 |
| lint 里 1 条 info「不写 `main`」 | 不是。字节码 HAR 特性，`main` 字段被省略 |

判断标准只有一条：**解包看实际内容**，别只看告警那行字。

## 七、第五步：提交审核

### 一句「发布」跑完的事

08:33：

```
0.2.0发布ohpm中心仓
```

38 秒后：

```
package: @quizzyjoy/audio-dsp@0.2.0
package size: 923.8 kB (18 files)
libs: arm64-v8a / x86_64 (libaudio_dsp.so + libc++_shared.so)
Thanks for your contribution, the submitted OHPM library is under review
```

同一次回复里还有一件容易漏看的事：**`v0.2.0` 标签已推到 GitHub**。发版不只是传包，标签与仓库要同步。

![图 6 08:33 那句「0.2.0 发布」与 38 秒的结果：923.8 kB / 18 文件、tag 已推]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/06-05-会话-0.2.0发布.webp"))

### 提交不等于通过

OHPM 个人中心的 Package 列表里，audio-dsp 两个版本的审核状态都是「审核中」，申请时间是 2026-11-24，发布时间一栏还是 `--`。同页上面那条 `@quizzyjoy/shaderport@0.1.0` 才是「已上架」，申请时间与发布时间都有值。

![图 7 OHPM 个人中心的 Package 列表：audio-dsp 的 0.1.0 与 0.2.0 都是「审核中」、发布时间为空；上面那条 shaderport 才是「已上架」]($rawfile("docs/开发提效/audio-dsp三方库鸿蒙化/图片/07-06-OHPM-Package审核状态.webp"))

`ohpm info @quizzyjoy/audio-dsp` 在通过前返回 404，这是正常的。对外表述时区分「提交」与「通过」，比多写十个功能更专业。

### 它做不了、但会说清楚的那一段

第一段会话里，它主动写了一段：

> 包的 `repository` 指向 `github.com/quizzyjoy/audio-dsp`，但这个仓库还没建（`gh` 未登录，我无法创建）。OHPM 审核会看「开源代码仓库 + demo」。请二选一：你建仓我推，或者 `gh auth login` 后我直接建。

这就是这类工具的边界：需要凭证与授权的动作它接不了，但它会把后果讲清楚，把选项给出来。

### 提交前该就位的四样

- 开源仓库可访问，`repository` 字段与仓库地址一致
- 仓库里有能跑起来的 demo，不是只有库代码
- 三件套与 SPEC 齐全，vendored 依赖写明版本与许可
- 包体合理，解包后没有源码泄漏

缺一样就是一个来回。

## 八、这套流程能复用到哪

### 适用与不适用

**适用**：把自己写的 native 库或算法封成 ohpm 包；把现有三方库适配到鸿蒙；给已有库补 demo 与测试。

**不适用**：需要绑定应用 UI 的封装（库应保持无 ArkUI 依赖）；需要精密测量的算法（可视化用的平滑会掩盖精度）；一次想吃下解码、播放、分析的巨包。

### 三个常见失败点

1. **第一句没给终点**：代码写完就停，包结构、三件套、发布检查都要再来一轮
2. **只信它的自检**：自检 PASS 但 demo 界面不动，这种问题它自己发现不了
3. **发版忘了同步仓库**：包提交了，tag 还在本地，审核看仓库时对不上版本

### 照抄这套节奏时

1. 先要 `SPEC.md` 与三件套，别先要代码
2. 要一个能在设备上跑的自检函数，不是一堆测试文件
3. 让 demo 当审核材料，首屏就放自检结果
4. 把发布前检查脚本化，让「发版」变成一句话
5. 凭证类的事自己做：建仓、签名、点发布

这个库的下一步是 0.4 的重采样与变速不变调；审核通过后补 OHPM 详情页与真实下载数据。

## 参考资料

**官方文档**

- [了解 HarmonyOS 开发助手](https://developer.huawei.com/consumer/cn/doc/start/hosdevassistant-intro-0000002588328126) — 能力总览与 IDE 支持矩阵
- [场景化开发](https://developer.huawei.com/consumer/cn/doc/start/hosdevassistant-function-0000002618910915) — 四大功能的详细口径，含三方库鸿蒙化
- [HAR 包开发与引用](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/har-package) — 字节码 HAR 与 `assembleHar`
- [Node-API 开发指导](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/napi-introduction) — 原生层封装的规范依据

**本系列前作**

- [HarmonyOS Dev Assistant 全流程实践：装、配、用](https://developer.huawei.com/consumer/cn/blog/topic/03230792754731256) — 安装、登录、配模型
- [用 HarmonyOS Dev Assistant 做三方库鸿蒙化：48 个 WebGPU 效果搬进鸿蒙](https://developer.huawei.com/consumer/cn/blog/topic/03230215788624134) — 同一模式的上一例

**案例工程**

- [audio-dsp（AtomGit）](https://atomgit.com/quizzyjoy/audio-dsp) · [Gitee](https://gitee.com/quizzyjoy/audio-dsp) · [GitHub](https://github.com/quizzyjoy/audio-dsp) — Apache-2.0

---

## 🔗 发布链接

- **CSDN**：https://blog.csdn.net/bagayalucaonima/article/details/171327755
- **鸿蒙开发者社区**：（待回填）
