# [应用开发] 常用Want跳转汇总 —— 随易App开发实战

项目地址：[app_EasyRandom: 随易app (gitee.com)](https://gitee.com/Yan_m233/app_EasyRandom)

对应页面位于pages>SettingPage>MoreOpt.ets

> 在应用开发中，拉取其他应用是一项重要的功能，本文章分享了其中最基础最重要的几种跳转，例如跳转到浏览器并打开指定链接，跳转到指定应用的应用商店商店页面，拉取指定应用等。我在函数中加入了相应的popup文本提示，并在最后给出了完整的逻辑代码。

```kotlin
注意：无论任何方式此条语句获取Context都是不可缺少的： const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
```

1.拉取浏览器：

这里我将其封装为一个函数，传入定义的contex和string类型的链接即可

```javascript
function startBrowsableAbility(context: common.UIAbilityContext,src:string): void {
  let want: Want = {
    action: 'ohos.want.action.viewData',
    entities: ['entity.system.browsable'],
    uri:src
  };
  context.startAbility(want)
    .then(() => {
      promptAction.showToast({
        message: '正在尝试跳转浏览器'
      })
    })
    .catch((err: BusinessError) => {
      promptAction.showToast({
        message: '跳转失败'
      })
      console.error(`Failed to startAbility. Code: ${err.code}, message: ${err.message}`);
    });
}
```

2.拉取应用商店：

注意将代码中的bundlename等替换为您自己的

```javascript
跳转应用商店
              const want: Want = {
                uri: `store://appgallery.huawei.com/app/detail?id=${AppBundleName}`
              };
              promptAction.showToast({
                message: '正在尝试转到应用商店查看'+AppName
              })
              context.startAbility(want).then(() => {
                //拉起成功
              }).catch(() => {
                //跳转应用商店失败
                     promptAction.showToast({
                      message: '跳转失败'
                    })
              })
```

3.拉取指定应用：

注意将代码中的bundlename、mouldName等属性替换为您指定的

```javascript
             let want: Want = {
                deviceId: '',
                bundleName:LinkAppBundleName,
                abilityName: 'EntryAbility',
                moduleName:"entry"
              };
              promptAction.showToast({
                message: `正在尝试打开${LinkAppName}`
              })
              //const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
              let context = getContext(this) as common.UIAbilityContext;
              context.startAbility(want, (err: BusinessError) => {
                if (err.code) {
                  promptAction.showToast({
                    message: `应用打开失败`
                  })
                }
              });
```

4.打开指定应用详情：

```javascript
                const wantParam: Want = {
                  parameters: {
                    bundleName: AppBundleName
                  }
                }
                const callback: productViewManager.ProductViewCallback = {
                  onError: (error: BusinessError) => {
                    hilog.error(0x0001, 'TAG', `loadService onError.code is ${error.code}, message is ${error.message}`)
                    promptAction.showToast({
                      message: '跳转失败'
                    })
                  }
                }
                productViewManager.loadProduct(context, wantParam, callback);
```

结合以上有关联性的2/3/4三种功能，可以直接使用一下代码逻辑。点击后会尝试跳转指定应用，跳转失败则会拉取应用商店到此应用，拉取应用商店失败则会尝试显示应用信息，均失败后会弹出提示信息：

```javascript
         let want: Want = {
                deviceId: '',
                bundleName:LinkAppBundleName,
                abilityName: 'EntryAbility',
                moduleName:"entry"
              };
              promptAction.showToast({
                message: `正在尝试打开${LinkAppName}`
              })
              //const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
              let context = getContext(this) as common.UIAbilityContext;
              context.startAbility(want, (err: BusinessError) => {
                if (err.code) {
                  console.error(`Failed to startAbility. Code: ${err.code}, message: ${err.message}`);//拉取应用失败信息
                  //打开失败
                  // 尝试跳转应用商店
                  promptAction.showToast({
                    message: `尝试打开应用商店`
                  })
                  const want: Want = {
                    uri: `store://appgallery.huawei.com/app/detail?id=${LinkAppBundleName}`
                  };
                  context.startAbility(want).then(() => {
                    //跳转应用商店成功
                  }).catch(() => {
                    //跳转应用商店失败
                    // 尝试打开应用详情
                    const wantParam: Want = {
                      parameters: {
                        bundleName: LinkAppBundleName
                      }
                    }
                    const callback: productViewManager.ProductViewCallback = {
                      onError: (error: BusinessError) => {
                        hilog.error(0x0001, 'TAG', `loadService onError.code is ${error.code}, message is ${error.message}`)//显示应用详情失败
                       //统统失败
                        // 弹出错误信息
                        promptAction.showToast({
                          message: '跳转失败'
                        })
                      }
                    }
                    productViewManager.loadProduct(context, wantParam, callback);//打开应用详情
                  })
                }
              });
```

注意文章开始的Context不要遗漏了
