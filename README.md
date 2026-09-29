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

## 界面与动画

首页使用暖白／深林绿自适应配色。记录面板上滑时，原生滚动位置驱动沙盘视角转向、缩小与淡出；底部记录附件保持可用。模型水量变化与自然动画分别运行，水量不变时仍有落滴、涟漪、水纹与轻微漂浮。地形和植被几何复用缓存，嵌入场景最多以约 30 fps 更新；后台、非当前页和表单遮挡时暂停，支持系统“减少动态效果”。

底栏使用原生 `TabView`，选中滑块、按住拖动反馈和 Liquid Glass 层级由系统管理。iOS 26 及以上，开始／停止按钮和计时状态位于 `tabViewBottomAccessory`；iOS 26.1 及以上按当前页启用附件，旧系统使用安全区内的材质附件。开始按钮使用 `.buttonStyle(.glass)`，分类面板通过锚定到按钮的 `.popover` 展开，并用 `.presentationCompactAdaptation(.popover)` 保持紧凑屏幕上的弹出形式。弹出背景、过渡动画和无障碍焦点均由系统管理，不再叠加自绘玻璃滑块或手写缩放动画。分类选择使用直接点选卡片，回顾页显示完整周期占比环，目标和记录使用统一的自适应内容底色与点击反馈。回归命令与独立示例数据入口见 [test/README.md](test/README.md)。
