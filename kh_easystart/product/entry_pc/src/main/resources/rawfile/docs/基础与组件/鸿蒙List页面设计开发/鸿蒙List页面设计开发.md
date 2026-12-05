# [鸿蒙原生应用] List 页面设计开发

## 随易 App 开发实战：List 页面设计开发

项目地址：[app_EasyRandom: 随易app (gitee.com)](https://gitee.com/Yan_m233/app_EasyRandom)

> 本案例，将通过 List 组件 ForEach 循环渲染配合断点功能，设计实现一个完整的响应式的列表渲染的 List 页面案例，该页面的主体 List 组件会在大设备中显示 3 列，在中小设备分别显示 2 列和 1 列。希望能助力您的应用开发，完整代码在文章末尾。

![[0070086000036505009.20241015171519.85638632987846175605650325912610.jpg]]
### 相关技术要素

- [ForEach](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides-V5/arkts-rendering-control-foreach-V5)：循环渲染
- [List](https://developer.huawei.com/consumer/cn/doc/harmonyos-references-V5/ts-container-list-V5)：列表组件
- 断点监听：实现响应式布局

本案例依照本人开发的原生应用[随易](https://gitee.com/Yan_m233/app_EasyRandom)，本案例完整代码将写在文章最后，项目的完整代码和详情请访问：[随易 Gitee 项目地址](https://gitee.com/Yan_m233/app_EasyRandom)（本案例文件位于项目 `product/default/src/main/ets/pages/MorePage` 文件中）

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

首先要进行对于组件的数据类型进行分析，通过统一的数据类型方便后续的循环渲染，数据显示方面需要图片和标题，在功能性上则需要根据需求设计（例如需要路由功能可添加路由路径与参数）。为了后续的样式定义还可以预留一个颜色类型，因此设计如下数据结构并建立示例数据。

```TypeScript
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

let Apps: Array<AppItem> = [
  new AppItem('八卦', $r("app.media.icon_DevineBaGua"),
    'components/DevineBaGua', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),
  new AppItem('祝福木鱼', $r("app.media.MuYu"),
    'components/RollBlessings', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),
  new AppItem('人生必去的100个地方', $r("app.media.icon_RandomPlace"),
    'components/RandomPlaces', '', null),
  new AppItem('二维码转换', $r("app.media.QRcode"),
    'components/TransQR', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),
];
```

### 2. 页面基础搭建

使用 List、ListItem 组件配合列表渲染完成组件基础搭建

#### 2.1 子组件 ListItem 封装

通过子组件的封装和统一的数据结构，方便后续的列表渲染。在组件添加 onClick 事件函数，如此处为组件添加 router 功能，在数据定义时便可统一给组件的跳转位置和附带参数进行赋值，方便后续的修改添加等。

```TypeScript
@Builder
ListItem(app: AppItem) {
  Row() {
    Column() {
      Row() {
        Image(app.img)
          .height('96%')
          .margin('2%')
          .aspectRatio(1)
          .border({
            color: Color.Blue,
            width: 0,
            style: BorderStyle.Solid,
            radius: 12
          })
        Text(app.name.toString())
          .opacity(0.88)
          .fontColor(0x000000)
          .fontSize('80%')
          .fontWeight(800)
          .textAlign(TextAlign.Center)
      }
      .position({ left: 0 })
    }
    .width('98%')
    .margin({ left: '1%', right: '1%', top: '5%' })
    .aspectRatio(5 / 2)
    .backgroundColor($r("app.color.view_bgc_1"))
    .border({
      color: Color.Red,
      width: 0,
      style: BorderStyle.Solid,
      radius: 12
    })
  }
  .width('100%')
  .border({
    color: Color.Blue,
    width: 0,
    style: BorderStyle.Solid,
    radius: 12
  })
  .justifyContent(FlexAlign.Center)
  .alignItems(VerticalAlign.Center)

  .onClick(() => {
    router.pushUrl({ url: app.url, params: app.params })
  })
}
```

先前规范定义的参数在此便能够充分发挥作用，通过合理的赋值关系方便后续统一的进行列表渲染。

#### 2.2 ForEach 循环渲染

通过 ForEach 循环渲染，我们可以方便的通过数据驱动来修改页面内容，方便后续的更改与维护。

```TypeScript
List() {
  ForEach(this.DataList, (app: AppItem) => {
    ListItem() {
      this.ListItem(app)
    }
  })
}
```

#### 2.3 调整组件样式

外观样式比较主观，仅作简单参考（完整示例代码在文章末尾）。List 组件的具体开发细节可查看官方文档，在此列举几个重要的属性和用法：

- `lanes()` — 列表列数，此属性为后续的响应式布局提供基础，内部传入 number 类型可决定列表的列数
- `padding()` — 内边距

### 3. 实现响应式（通过监听断点）

首先要了解 ArkUI 有很多种实现响应式和监听的方式：可在此链接选择[响应式布局-布局能力](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/responsive-layout-0000001820880409#ZH-CN_TOPIC_0000001857916509__%E6%96%AD%E7%82%B9)，这里选择使用断点 BreakpointSystem 来实现，断点的基础使用方式如下：

```TypeScript
import { BreakpointState, BreakpointSystem } from '@ohos/common'
//以上文件为从官网案例中下载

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

此响应式的关键点便在于将断点值与上文提到的重要属性 **lanes()** 有机结合，使用三元运算符 `this.currentBreakpoint.value === 'sm' ? 1 : (this.currentBreakpoint.value === 'md' ? 2 : 3)`。便可轻松实现小设备显示 1 列，中设备显示两列，大设备显示三列的效果。可根据实际情况进行调整，使用其它监听方式也同样可以使用此方法完成响应式操作，完整写法如下：

```TypeScript
@Entry
@Component
struct MorePage {
  @State DataList: Array<AppItem> = Apps;
  @State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })
  @State fontSize: number = 16;

  aboutToAppear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().start()
  }

  aboutToDisappear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().stop()
  }

  build() {
    Column() {
      List() {
        ForEach(this.DataList, (app: AppItem) => {
          ListItem() {
            this.ListItem(app)
          }
        })
      }
      .width('100%')
      .height('100%')
      .lanes(this.currentBreakpoint.value === 'sm' ? 1 : (this.currentBreakpoint.value === 'md' ? 2 : 3))
      .padding({
        left: this.currentBreakpoint.value == 'sm' ? 6 : 12,
        right: this.currentBreakpoint.value == 'sm' ? 6 : 12
      })
    }
  }
}
```

## 页面完整代码

```TypeScript
import { BreakpointState, BreakpointSystem } from '@ohos/common';
import router from '@ohos.router';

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

let Apps: Array<AppItem> = [
  new AppItem('八卦', $r("app.media.icon_DevineBaGua"),
    'components/DevineBaGua', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),

  new AppItem('祝福木鱼', $r("app.media.MuYu"),
    'components/RollBlessings', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),

  new AppItem('人生必去的100个地方', $r("app.media.icon_RandomPlace"),
    'components/RandomPlaces', '', null),

  new AppItem('二维码转换', $r("app.media.QRcode"),
    'components/TransQR', '', [[0x00beff, 0], [0xffeb00, 0.5], [0xffff00, 1]]),
];

@Entry
@Component
struct MorePage {
  @State DataList: Array<AppItem> = Apps;
  @State currentBreakpoint: BreakpointState<string> = BreakpointState.of({ sm: "sm", md: "md", lg: "lg" })
  @State fontSize: number = 16;

  aboutToAppear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().start()
  }

  aboutToDisappear() {
    BreakpointSystem.getInstance().attach(this.currentBreakpoint)
    BreakpointSystem.getInstance().stop()
  }

  @Builder
  ListItem(app: AppItem) {
    Row() {
      Column() {
        Row() {
          Image(app.img)
            .height('96%')
            .margin('2%')
            .aspectRatio(1)
            .border({
              color: Color.Blue,
              width: 0,
              style: BorderStyle.Solid,
              radius: 12
            })
          Text(app.name.toString())
            .opacity(0.88)
            .fontColor(0x000000)
            .fontSize('80%')
            .fontWeight(800)
            .textAlign(TextAlign.Center)
        }
        .position({ left: 0 })
      }
      .width('98%')
      .margin({ left: '1%', right: '1%', top: '5%' })
      .aspectRatio(5 / 2)
      .backgroundColor($r("app.color.view_bgc_1"))
      .border({
        color: Color.Red,
        width: 0,
        style: BorderStyle.Solid,
        radius: 12
      })
    }
    .width('100%')
    .border({
      color: Color.Blue,
      width: 0,
      style: BorderStyle.Solid,
      radius: 12
    })
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)

    .onClick(() => {
      router.pushUrl({ url: app.url, params: app.params })
    })
  }

  build() {
    Column() {
      List() {
        ForEach(this.DataList, (app: AppItem) => {
          ListItem() {
            this.ListItem(app)
          }
        })
      }
      .width('100%')
      .height('100%')
      .lanes(this.currentBreakpoint.value === 'sm' ? 1 : (this.currentBreakpoint.value === 'md' ? 2 : 3))
      .padding({
        left: this.currentBreakpoint.value == 'sm' ? 6 : 12,
        right: this.currentBreakpoint.value == 'sm' ? 6 : 12
      })
    }
  }
}

export default MorePage
```
