<p align="center">
  <img src="docs/images/logo.png" width="96" alt="Time River 标志">
</p>

<h1 align="center">Time River</h1>

<p align="center">
  <a href="README.md">English</a> · <strong>简体中文</strong>
</p>

Time River 是一款离线优先的时间记录与复盘应用，面向 iPhone、iPad 和 Android，使用 Flutter 构建。开始一件事时点一下计时，随时看看今天的时间去了哪里，并按日、周、月回看时间分配。

无需账号、无需同步、不联网：所有记录都以本地文件保存在设备上。

## 功能

**记录**

- 一键开始／结束计时，同一时间只允许一条记录。
- 补记过去的时间，或编辑已有记录的起止时间。
- 内置十个大类及子类，也可以自行添加、重命名。
- iOS 可在锁屏／灵动岛结束计时，Android 可在 Android 16 实时更新（Live Updates）或系统通知中结束。

**复盘**

- 日、周、月三种范围，查看已记录总时长与分类分布。
- 下钻到子类和原始记录，或聚焦某个分类查看每日趋势。
- 每天、每周、每月一条随手笔记，输入即保存。
- 可选目标：把记录关联到目标并查看投入；不创建目标也能完整使用记录与统计。

**个性化**

- 浅色、深色或跟随系统；十种主题色与三档玻璃质感。
- 界面支持简体中文与英文，可跟随系统。
- 首页水景随当日记录上涨，闲置时回落；它只是风景，不改变任何记录或统计。
- 适配 iPad 分屏与折叠设备。

## 截图

| 时间流 | 复盘 | 设置 |
| :---: | :---: | :---: |
| <img src="docs/images/zh/iphone-home.png" width="240" alt="时间流"> | <img src="docs/images/zh/iphone-review.png" width="240" alt="复盘"> | <img src="docs/images/zh/iphone-settings.png" width="240" alt="设置"> |

| iPad | 深色外观 |
| :---: | :---: |
| <img src="docs/images/zh/ipad-home.png" width="520" alt="iPad 上的 Time River"> | <img src="docs/images/zh/iphone-home-dark.png" width="200" alt="深色外观"> |

## 项目状态

v0.1.0 是首个公开预览版，iOS 与 Android 共用同一套 Flutter 工程。数据模型和本地存储已可日常使用，产品细节仍在迭代。

## 技术栈

- Flutter 3.50.1 / Dart 3.14.0
- [`prism_ui 0.1.3`](https://pub.dev/packages/prism_ui) 提供玻璃质感、导航底栏与动效
- iOS 17+（WidgetKit 实时活动）、Android 16 实时更新（Live Updates）与系统计时通知
- 本地 JSON 存储——无账号、无服务端、无网络访问

## 本地开发

项目通过 [fvm](https://fvm.app) 固定 Flutter 版本（见 `.fvmrc`）。

```sh
cd flutter_app
fvm use
fvm flutter pub get
fvm flutter devices
fvm flutter run -d <device-id>
```

检查与构建：

```sh
fvm flutter analyze
fvm flutter test
fvm flutter build apk --debug
fvm flutter build ios --simulator
```

iOS 使用 `ios/Runner.xcworkspace`，其中同时包含 Runner 和 `TimeRiverWidget` 扩展。真机运行时需要为两个 target 配置签名。

## 目录结构

```
flutter_app/   iOS 与 Android 的 Flutter 应用
docs/          产品、需求与界面说明
```

## 版本与发布

版本号遵循 `0.x.y`，发布时打 `v0.1.0`、`v0.2.0` 形式的 Git tag。每次发版递增 `flutter_app/pubspec.yaml` 中 `+` 之后的构建号。

## 许可

本仓库源码采用 MIT 许可，见 [LICENSE](LICENSE)。

应用依赖 `prism_ui 0.1.3`（GPL-3.0），分发二进制时还需同时满足该许可的要求。
