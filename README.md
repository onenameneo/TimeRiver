# Time River

Time River 是一款离线时间记录应用，面向 iPhone、iPad 和 Android。应用源码位于 [`flutter_app/`](flutter_app/README.md)，由 Flutter 构建；iOS 实时活动扩展也包含在该项目内。

## 当前功能

- 时间流：开始／结束计时，浏览历史日期，补记或编辑记录；同一时间只允许一条记录。
- 分类与目标：使用预设或自定义分类，可将记录关联到目标，查看投入并标记完成。
- 复盘：查看日／周／月分类分布、目标投入和每日趋势，随手笔记自动保存。统计只计入已结束的记录。
- 首页水景：水量随当日记录增长，闲置时逐渐回落，不改变原始记录或统计。
- 系统计时：iOS 锁屏与灵动岛、Android 系统通知可显示进行中的计时，并提供结束操作。

## 本地构建

```sh
cd flutter_app
flutter pub get
flutter build ios --simulator
flutter build apk --debug
```

开发环境、运行命令、签名和数据说明见 [Flutter 项目 README](flutter_app/README.md)。旧版 SwiftUI 项目可从 Git 历史查阅；仓库保留的旧版适配记录和截图不代表当前 Flutter 界面。
