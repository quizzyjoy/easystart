# [应用开发] 分享一种Grid布局 —— 随易App开发实战之GridCol组件设计开发

项目地址：[app_EasyRandom: 随易app (gitee.com)](https://gitee.com/Yan_m233/app_EasyRandom)本页面位于项目AllasOne页面中

> 本案例，分享一个GridCol组件的响应式布局

效果如下：

![cke_4347.png]($rawfile("docs/基础与组件/鸿蒙GridCol布局/图片/01-cke_4347.webp"))

完整代码如下，使用时将最内部的子组件替换为你自己的即可：

```javascript
import BaGuaCard from '../widgets/BaGuaCard'
import FlipCoinCard from '../widgets/FlipCoinCard'
import RandomColorsCard from '../widgets/RandomColorsCard'
import RollBlessingsCard from '../widgets/RollBlessingsCard'
import RollDiceCard from '../widgets/RollDiceCard'
import RollWheelCard from '../widgets/RollWheelCard'
import {Blessings,Dices,Coin} from '../widgets/Components'
const tag = 'AddFormMenuItem';
@Entry
@Component
struct AllasOne {
   private readonly  titleFontColor = 0x333333
  private readonly  titleFontSize = 16
  private readonly  cardBorderRadius =24
  build() {
    Scroll() {
      GridRow({
        columns: {
          sm: 4,
          md: 8,
          lg: 12
        },
        gutter: 24
      }) {


        //八卦
        GridCol({
          span: 2,
          offset: 0
        }) {
          Column() {
            BaGuaCard()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.BaGuaCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(5)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)

            //.backgroundColor(0x00ff00)
          }
          .width('100%')
          .height('100%')

        }
        .aspectRatio(10 / 12)

        //硬币
        GridCol({
          span: 2,
          offset: 0
        }) {
          Column() {
            Coin()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.FlipCoinCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(5)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
        .aspectRatio(10 / 12)

        //骰子
        GridCol({
          span: 2,
          offset: 0
        }) {
          Column() {
            Dices()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.RollDiceCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(5)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
        .aspectRatio(10 / 12)

        //颜色
        GridCol({
          span: 2,
          offset: 0
        }) {
          Column() {
            RandomColorsCard()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.RandomColorsCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(5)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
        .aspectRatio(10 / 12)


        //转盘
        GridCol({
          span: 2,
          offset: 0
        }) {
          Column() {
            RollWheelCard()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.RollWheelCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(5)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
        .aspectRatio(10 / 12)


        //木鱼
        GridCol({
          span: 2,
          offset: 0
        }) {
          Column() {
            Blessings()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.RollBlessingsCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(5)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
        .aspectRatio(10 / 12)

        //转盘
        GridCol({
          span: 4,
          offset: 0
        }) {
          Column() {
            RollWheelCard()
              .width('100%')
              .aspectRatio(1)
              .backgroundColor(0xffffff)
              .borderRadius(this.cardBorderRadius)
              .clip(true)
              .clickEffect({ level: ClickEffectLevel.MIDDLE, scale: 0.9 })
            Row() {
              Text($r("app.string.RollWheelCard_display_name"))
                .textAlign(TextAlign.Center)
                .fontSize(this.titleFontSize)
                .fontColor(this.titleFontColor)
                .border({ style: BorderStyle.Solid, width: 1, color: 0xfffffff })
            }
            .width('100%')
            .aspectRatio(10)
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          }
          .width('100%')
          .height('100%')
        }
        .aspectRatio(10 / 11)

      }
      .padding(24)
      .backgroundColor(0xf1f3f5)
      .width('100%')
    }
    .height('100%')
    .width('100%')
    .scrollable(ScrollDirection.Vertical)
  }
}

export default AllasOne
```
