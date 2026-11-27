# [鸿蒙原生开发] Swiper 页面设计开发

## 随易 App 开发实战：Swiper 页面设计开发

项目地址：[app_EasyRandom: 随易app (gitee.com)](https://gitee.com/Yan_m233/app_EasyRandom)

> 本案例，将通过 Swiper 组件 ForEach 循环渲染配合断点功能，设计实现一个完整的响应式的 Swiper 页面案例。此轮播图组件会根据设备宽度自动更改轮播图的显示数量，使用 ArkTS 原生框架开发。

![随易App截图]($rawfile("docs/基础与组件/鸿蒙Swiper页面设计开发/图片/01-swiper效果截图.webp"))

### 相关技术要素

- [ForEach](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V5/arkts-rendering-control-foreach-V5)：循环渲染
- [Swiper](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V5/arkts-layout-development-create-looping-V5)：轮播图组件
- 断点监听：实现响应式布局

本案例依照本人开发的原生应用[随易](https://gitee.com/Yan_m233/app_EasyRandom)，本案例完整代码将写在文章最后，项目的完整代码和详情请访问：[随易 Gitee 项目地址](https://gitee.com/Yan_m233/app_EasyRandom)（本案例文件位于项目 `product/default/src/main/ets/pages/RandomPage` 文件中）

### 项目整体结构

```
├── common/src/main/ets                       //公共库
│  ├── components                             //公共组件
│  └── utils                                  //公共函数库
├── product/default/src/main/ets              // 代码区
│  ├── entryability                           //页面Ability
│  ├── components                             //子组件
│  ├── constants                              //公共常量
│  ├── datas                                  //页面数据
│  ├── pages                                  //主要页面
│  ├── defaultformability                     //卡片Ability
│  └── widgets                                //卡片组件
└── product/default/src/main/resources        // 资源文件目录
```

## 具体实现

### 1. 分析数据结构

首先要进行对于组件的数据类型进行分析，通过统一的数据类型方便后续的循环渲染，轮播图组件的核心是图片和标题，在功能性上则需要根据需求设计（例如有跳转功能可以加入跳转的链接与参数）。为了美观性我们还可以定义一个颜色，因此设计如下的数据结构：

```TypeScript
class AppItem {
  name: string  //标题
  img: Resource //图片
  url: string | null    //链接
  params: string | null //参数
  colors: Array<[ResourceColor, number]> | null  //颜色

  constructor(name: string, img: Resource, url: string, params: string | null,
    colors: Array<[ResourceColor, number]> | null) {
    this.name = name;
    this.img = img;
    this.url = url
    this.params = params
    this.colors = colors
  }
}
```

### 2. 页面基础搭建

使用 Swiper、子组件 swiperItem 配合列表渲染完成组件基础搭建

#### 2.1 轮播图子组件封装

通过子组件的封装和统一的数据结构，方便后续的列表渲染。在组件添加 onClick 事件函数，如此处为组件添加 router 功能，在数据定义时便可统一给组件的跳转位置和附带参数进行赋值，方便后续的修改添加等。

```TypeScript
@Builder
swiperItem(app: AppItem) {
  Image(app.img)
    .width('100%')
    .aspectRatio(1)
    .objectFit(ImageFit.Fill)
    .borderRadius(16)
    .backgroundColor(0x00beff)
    .onClick(() => {
      router.pushUrl({ url: app.url, params: app.params })
    })
}
```

先前规范定义的参数在此便能够充分发挥作用，通过合理的赋值关系方便后续统一的进行列表渲染。

#### 2.2 ForEach 循环渲染

通过 ForEach 循环渲染，我们可以方便的通过数据驱动来修改页面内容，方便后续的更改与维护。

```TypeScript
let Swipers: Array<AppItem> = [
  new AppItem('真心话大冒险', $r("app.media.icon_HonestOrChallenge"),
    'components/HonestOrChallenge', '', [[0xFF6347, 0], [0xFFD700, 0.5], [0xFFA500, 1]]),
  new AppItem('幸运转盘', $r("app.media.icon_Rolls"),
    'pages/Index', '', [[0x00BFFF, 0], [0x1E90FF, 0.5], [0x00008B, 1]]),
  new AppItem('人生必去的100个地方', $r("app.media.icon_RandomPlaces"),
    'components/RandomPlaces', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),
]

Swiper(
  ForEach(Swipers, (app: AppItem) => {
    this.swiperItem(app)
  })
)
```

#### 2.3 调整组件样式

外观样式比较主观，仅作简单参考（完整示例代码在文章末尾）。Swiper 组件的具体开发细节可查看官方文档，在此列举几个重要的属性和用法：

- `autoPlay(false)` — 是否自动轮播
- `indicator(true)` — 是否显示下标
- `itemSpace(10)` — 子组件间距
- `displayCount()` — 显示数量，此属性为后续的响应式布局提供基础，内部传入 number 类型可决定子组件的显示数量

### 3. 实现响应式（通过监听断点）

首先要了解 ArkUI 有很多种实现响应式和监听的方式，可参考此官方文档[响应式布局-布局能力](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/responsive-layout-0000001820880409#ZH-CN_TOPIC_0000001857916509__%E6%96%AD%E7%82%B9)进行选择。本案例这里选择使用断点 BreakpointSystem 来实现，断点的基础使用方式如下：

```typescript
import { BreakpointState, BreakpointSystem } from '@ohos/common'
// 以上文件为从官网案例中下载

@State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })

aboutToAppear() {
  BreakpointSystem.getInstance().attach(this.currentBreakpoint)
  BreakpointSystem.getInstance().start()
}

aboutToDisappear() {
  BreakpointSystem.getInstance().attach(this.currentBreakpoint)
  BreakpointSystem.getInstance().stop()
}
```

此响应式的关键点便在于将断点值与上文提到的重要属性 **displayCount()** 有机配合使用，使用三元运算符 `this.currentBreakpoint.value === 'sm' ? 1 : (this.currentBreakpoint.value === 'md' ? 2 : 3)` 便可实现轮播图组件在小设备显示 1 个，中设备显示两个，大设备显示三个的效果。可根据实际情况进行调整，使用其它监听方式也同样可以使用此方法完成响应式操作，Swiper 组件完整写法如下：

```TypeScript
@Component
struct Banner {
  @State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })

  aboutToAppear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().start()
  }

  aboutToDisappear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().stop()
  }

  build() {
    Swiper() {
      ForEach(Swipers, (app: AppItem) => {
        this.swiperItem(app)
      })
    }
    .autoPlay(false)
    .indicator(true)
    .itemSpace(10)
    .displayCount(this.currentBreakpoint.value === 'sm' ? 1 : (this.currentBreakpoint.value === 'md' ? 2 : 3))
    .width('100%')
    .padding({
      bottom: 36,
    })
  }
}
```

项目完整代码可前往 [app_EasyRandom - 码云 - 开源中国 (gitee.com)](https://gitee.com/Yan_m233/app_EasyRandom/blob/master/product/default/src/main/ets/pages/MorePage.ets)

## 页面完整代码

> 页面依赖的 BreakpointState 文件为官方教学案例文件，可从官方文档和代码示例 codelabs 中下载，也可直接在本项目 common 模块中下载使用。

```TypeScript
import { BreakpointState, BreakpointSystem } from '@ohos/common'
import { router } from '@kit.ArkUI'

@Entry
@Component
struct RandomPage {
  @State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })

  aboutToAppear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().start()
  }

  aboutToDisappear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().stop()
  }

  build() {
    List() {
      ListItem().margin({ top: 12 })
      ListItem() { Banner() }
      ListItem() { AppList() }
    }
    .width("100%")
    .padding({
      left: this.currentBreakpoint.value == 'sm' ? 12 : 24,
      right: this.currentBreakpoint.value == 'sm' ? 12 : 24
    })
  }
}

class AppItem {
  name: string
  img: Resource
  url: string | null
  params: string | null
  colors: Array<[ResourceColor, number]> | null

  constructor(name: string, img: Resource, url: string, params: string | null,
    colors: Array<[ResourceColor, number]> | null) {
    this.name = name;
    this.img = img;
    this.url = url
    this.params = params
    this.colors = colors
  }
}

let Swipers: Array<AppItem> = [
  new AppItem('真心话大冒险', $r("app.media.icon_HonestOrChallenge"),
    'components/HonestOrChallenge', '', [[0xFF6347, 0], [0xFFD700, 0.5], [0xFFA500, 1]]),
  new AppItem('幸运转盘', $r("app.media.icon_Rolls"),
    'pages/Index', '', [[0x00BFFF, 0], [0x1E90FF, 0.5], [0x00008B, 1]]),
  new AppItem('人生必去的100个地方', $r("app.media.icon_RandomPlaces"),
    'components/RandomPlaces', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),
]

@Component
struct Banner {
  @State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })

  aboutToAppear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().start()
  }

  aboutToDisappear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().stop()
  }

  @Builder
  swiperItem(app: AppItem) {
    Image(app.img)
      .width('100%')
      .aspectRatio(1)
      .objectFit(ImageFit.Fill)
      .borderRadius(16)
      .backgroundColor(0x00beff)
      .onClick(() => {
        router.pushUrl({ url: app.url, params: app.params })
      })
  }

  build() {
    Swiper() {
      this.swiperItem(Swipers[0])
      this.swiperItem(Swipers[1])
      this.swiperItem(Swipers[2])
    }
    .autoPlay(false)
    .indicator(true)
    .itemSpace(10)
    .displayCount(this.currentBreakpoint.value === 'sm' ? 1 : (this.currentBreakpoint.value === 'md' ? 2 : 3))
    .width('100%')
    .padding({
      bottom: 36,
    })
  }
}

let Apps: Array<AppItem> = [
  new AppItem('颜色搭配', $r("app.media.icon_RandomColors"),
    'components/RandomColors', '', [[0xDDA0DD, 0], [0xEE82EE, 0.5], [0x9400D3, 1]]),
  new AppItem('扔硬币', $r("app.media.icon_FlipCoin"),
    'components/FlipCoin', '', [[0xFF6347, 0], [0xFFD700, 0.5], [0xFFA500, 1]]),
  new AppItem('抽签', $r("app.media.icon_RandomNames"),
    'components/RandomNames', '', [[0x98FB98, 0], [0x32CD32, 0.5], [0x006400, 1]]),
  new AppItem('掷骰子', $r("app.media.icon_RollDices"),
    'components/RollDices', '', [[0x6A5ACD, 0], [0x483D8B, 0.5], [0x0000FF, 1]]),
  new AppItem('吃什么', $r("app.media.icon_RandomFoods"),
    'components/RandomFoods', '', [[0xADFF2F, 0], [0x7FFF00, 0.5], [0x008000, 1]]),
  new AppItem('随机数', $r("app.media.icon_RollNumbers"),
    'components/RandomNumbers', '', [[0xFFDAB9, 0], [0xFFE4B5, 0.5], [0xB8860B, 1]]),
]

@Component
struct AppList {
  @State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })
  private apps: Array<AppItem> = Apps;

  aboutToAppear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().start()
  }

  aboutToDisappear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().stop()
  }

  @Builder
  appListItem(app: AppItem) {
    Column() {
      Image(app.img)
        .width(this.currentBreakpoint.value === 'lg' ? 120 : 112)
        .height(this.currentBreakpoint.value === 'lg' ? 120 : 112)
        .margin({ bottom: 8 })
        .linearGradient({ angle: 180, colors: app.colors })
        .clip(true)
        .aspectRatio(1)
        .borderRadius(16)
      Text(app.name)
        .width(this.currentBreakpoint.value === 'lg' ? 120 : 112)
        .height(32)
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .textAlign(TextAlign.Center)
        .fontColor('#18181A')
        .margin({ bottom: 8 })
    }
    .onClick(() => {
      router.pushUrl({ url: app.url, params: app.params })
    })
  }

  build() {
    Column() {
      Row() {
        Text('热门功能').fontSize(20).fontWeight(FontWeight.Bold)
      }.justifyContent(FlexAlign.Start).width('100%').height(40).alignItems(VerticalAlign.Center)

      List({ space: this.currentBreakpoint.value === 'lg' ? 22 : 20 }) {
        ForEach(this.apps, (app: AppItem) => {
          ListItem() { this.appListItem(app) }
        })
      }
      .width('100%')
      .height(this.currentBreakpoint.value === 'lg' ? 320 : 280)
      .listDirection(Axis.Horizontal)
    }
    .width('100%')
    .height(this.currentBreakpoint.value === 'lg' ? 338 : 218)
    .padding({ bottom: 8 })
  }
}
```
