# Time River · Flutter

这是 Time River 的 iOS 17+ 和 Android 应用，可直接从本目录构建。首页地形、水量与滚动镜头由 Flutter 绘制；`prism_ui 0.1.3` 提供玻璃面板、导航底栏和交互动效。

## 本地开发

已验证的工具链：Flutter 3.50.1 / Dart 3.14.0（fvm 固定，见 `.fvmrc`）、Xcode 27.0（iOS），以及 JDK 17 / Android SDK 36 / Gradle 9.5.0 / AGP 9.3.1 / Kotlin 2.4.20（Android）。从本目录运行：

```sh
fvm use
fvm flutter pub get
fvm flutter devices
fvm flutter run -d <device-id>
fvm flutter analyze
fvm flutter test
```

仅构建：

```sh
fvm flutter build ios --simulator
fvm flutter build apk --debug
```

- iOS：`ios/Runner.xcworkspace` 包含 Runner 和内嵌的 TimeRiverWidget。先用 Flutter 构建以生成 Xcode 所需文件；真机运行时须为两个 target 配置签名。
- Android：项目保留 `android/gradle/wrapper/gradle-wrapper.properties` 来固定 Gradle 版本，首次用 Flutter 构建时会补齐未入库的 `gradlew`、`gradlew.bat` 和 wrapper JAR，不需要先单独安装 Gradle 或重新生成平台项目。拒绝系统通知权限不影响 App 内计时。
- `prism_ui 0.1.3` 按组件导入；Flutter 3.50.1 下其总入口也可编译。Material／Cupertino 组件随 3.50 改用独立的 `material_ui`／`cupertino_ui` 包，不混用两套同名类型。

## README 截图

根目录 README 的截图由集成测试生成：

```sh
fvm flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/screenshots_test.dart -d <device-id> \
  --dart-define=SHOT_PREFIX=iphone
```

截图写入 `screenshots/`（已忽略），挑选后复制到根目录 `docs/images/`。iPad 只需首页时加 `--dart-define=SHOT_FULL=false`。

## 数据与发布

- Flutter 应用沿用自己的安装标识和本地数据文件，不读取、覆盖或迁移旧版 SwiftData。移除旧项目源码不会删除已安装应用的数据。
- iOS 锁屏和灵动岛使用原生 WidgetKit；Android 使用系统计时通知。从系统界面结束计时时，原生层先保存该条记录的结束时间，Flutter 回到前台后将其写入记录和统计。
- `prism_ui 0.1.3` 为 GPL-3.0。当前用于本地验证；若计划闭源分发，请先处理该依赖的授权问题。
- 发布前验收真机锁屏结束、Android 通知权限与渲染性能，以及 iPad 分屏和折叠设备姿态。
