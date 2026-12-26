# 摆烂心法 / Let It Be

一坨烂泥躺在你手机里。它扶不上墙，也没打算上。撑不住的时候戳它一下，它还你一句不废的话。

A lump of mud that lives in your phone. It will never be a wall, and it's fine with that. Poke it on a bad day and it gives you one honest line.

<p>
  <img src="docs-assets/home-tired.png" width="200" alt="累">
  <img src="docs-assets/home-numb.png" width="200" alt="麻">
  <img src="docs-assets/home-hide.png" width="200" alt="躲">
  <img src="docs-assets/home-annoyed.png" width="200" alt="烦">
</p>

## 它会什么

- **戳一下，换一句。** 旧句子一个字一个字掉进泥里被吃掉，新的一句浮上来。200 句手写短句，中英各一份，深夜、周一、周日晚上会遇到应景的那几句。
- **按住不放，一起呼吸。** 泥跟着起伏，手机跟着轻轻震动。松手就停。
- **四种状态，四种躺法。** 累的摊平，麻的发呆，躲的裹着被子，烦的坐立不安。
- **缓一缓。** 三种呼吸节奏；把烦心事写下来喂给它（不保存、不上传）；雨、海、风扇、低鸣四种声音，锁屏也能放；一件小到几乎不算事的小事。
- **捡回来的。** 收藏句子，或者写一句给以后的自己，它会混在别的句子里出现。
- **桌面、锁屏、控制中心、灵动岛、Siri。** 桌面上的泥也能戳，不用打开 App。
- **写下的内容像是在求救时，** 会先递上当地的心理援助热线，而不是一口吃掉。

没有账号，没有上传，没有统计，没有打卡。

在网页上也能先戳两下：<https://letitbe.liaoxingyi.com>

## 工程

iOS 18+，Swift 6，SwiftUI。没有第三方依赖。

```
ios/
  LetItBeApp/
    project.yml     工程定义，改了目录或 target 之后跑 xcodegen generate
    App/            入口、路由、升级迁移
    Core/           App 与小组件共用：状态、配色、句子、共享存储
    Lump/           那坨泥：着色器、物理、渲染、触摸
    Home/           首页、掉进泥里的字、抽句子
    Relief/         缓一缓：呼吸、扔掉、声音、小事
    Keepsakes/      收藏与自己写的句子
    Share/          分享图
    Settings/       设置与关于
    Intents/        Siri、快捷指令、控制中心
    Support/        触感、控件样式、外观、热线
    Resources/      句子、文案、字体、声音
  LetItBeWidget/    小组件、控制中心按钮、实时活动
  LetItBeTests/     单元测试
  LetItBeUITests/   界面测试、无障碍审计、巡屏截图
  Tools/            出图、裁字体、合成声音
  scripts/          打包上传
web/                官网，纯静态，没有构建步骤
```

泥是一段 Metal 着色器实时算出来的，不是图片也不是视频。App、分享图、图标和小组件素材用的是同一份代码；改了长相或配色，跑一遍 `ios/Tools/render-assets.sh`，再跑 `ios/Tools/port_shader.py` 更新官网上的那坨。

### 运行与测试

第一次编译前需要 Metal 工具链：`xcodebuild -downloadComponent MetalToolchain`。

```bash
cd ios/LetItBeApp
xcodegen generate
xcodebuild test -project LetItBeApp.xcodeproj -scheme LetItBeApp \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

`ScreenTour` 会把主要画面拍一遍附在测试结果里，改界面先看它。

### 改句子

- `Resources/Lines.json`：每条有中英两份正文和一句小声补充，`when` 是应景标签（`lateNight`、`monday` 等）。
- `Resources/Archive.json`：2.x 的旧卡片，只为已经收藏过它们的人保留，不再抽到。
- `Resources/Localizable.xcstrings`：界面文案。

写法：不下命令，不承诺会变好，不和别人比，不制造内疚。测试会挡住明显越线的词。用到新的汉字时测试会报缺字，按 `Tools/subset_fonts.py` 开头的说明重新裁字体。

### 发版

版本号只在 `project.yml` 里改（`MARKETING_VERSION`、`CURRENT_PROJECT_VERSION`），然后跑 `ios/scripts/release_appstore.sh`。加 `--no-upload` 只打包不上传。

签名和上传用 App Store Connect API key，Xcode 不用登录账号，需要三个环境变量：`APPSTORE_API_KEY_ID`、`APPSTORE_API_ISSUER_ID`、`APPSTORE_API_P8_PATH`。App Group 没法用 API key 登记，换了标识要去开发者网站手动建。

### 官网

`web/` 里的文件原样同步到服务器就行。本地看：`cd web && python3 -m http.server`。页面里的文字变了要重新跑 `ios/Tools/subset_fonts.py`，不然新字会缺。

## 字体

正文字体是[朱雀仿宋](https://github.com/TrionesType/zhuque)的子集，按 SIL Open Font License 1.1 使用，许可证在 `ios/LetItBeApp/Resources/Fonts/OFL.txt`。
