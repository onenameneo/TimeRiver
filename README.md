# Time River

原生 iOS 版本，使用 SwiftUI + SwiftData 开发。

## 当前功能

- 时间流：开始／停止计时、历史日期、补记、编辑和防重叠校验
- 分类：默认大类与子类，可自行添加；记录可以只选大类
- 目标：可选创建、关联与查看投入；新用户不预设目标
- 回顾：日／周／月分类、子类、目标与每日趋势；只统计已结束记录，日占比以 24 小时为分母
- 首页离线水景：按当天已完成记录成长，闲置一小时后缓慢蒸发；滚动时旋转缩小并退到记录列表背后

目前按单条计时、单目标关联、禁止重叠记录处理。周／月占比使用完整周期分母；水景阶段阈值为累计 15、45、90、180、360 分钟，闲置满一小时后每小时蒸发约 4.8 分钟的视觉水量。视觉水量不会改写原始记录与统计。

## 打开项目

```bash
open TimeRiver.xcodeproj
```

命令行构建：

```bash
xcodebuild -project TimeRiver.xcodeproj \
  -scheme TimeRiver \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```
