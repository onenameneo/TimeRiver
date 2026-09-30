# Time River

原生 iOS 版本，使用 SwiftUI + SwiftData 开发。

## 当前功能

- 时间流：开始／停止计时、历史日期、补记、编辑和防重叠校验；进行中的记录也显示在当天列表里，实时走秒
- 灵动岛与锁屏：计时中显示实时活动，可直接停止并保存；数字由系统时钟推进，不需要 App 在前台
- 分类：默认大类与子类，可自行添加；记录可以只选大类
- 目标：可选创建、关联与查看投入；可标记完成、查看已完成目标并撤销完成；新用户不预设目标
- 回顾：日／周／月分类、子类、目标与每日趋势；只统计已结束记录，日占比以 24 小时为分母
- 首页离线水景：圆角地层、山谷林地与有深浅波光的水面；按当天已完成记录成长，闲置一小时后缓慢蒸发，滚动时镜头随列表收起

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

首页使用暖白／深林绿自适应配色。记录面板在 iOS 26 及以上使用系统 Liquid Glass regular 材质（包含 iOS 27），记录行共用面板背景；旧系统使用 regularMaterial，开启“降低透明度”时使用实色底。记录面板上滑时，统一的滚动进度驱动沙盘缓慢转向、俯视、轻缩与淡出，回滚沿原路径恢复；下拉时有有限的弹性放大。模型高度适应屏幕，底栏保持可用。沙盘使用 RealityKit 非 AR 渲染（兼容 iOS 17），通过 SwiftUI 的 UIViewRepresentable 承载，不启动摄像头会话。程序化网格包含更宽更深的山谷河床、加厚的圆角分层地质基座、立体树冠和沿岸岩石，使用原生材质、暖色主光、冷色补光与实时阴影。水面沿地形裁切，以浅滩／河水／深水三种材质表达深度，边界补齐立体水体。水量按 0.025 阶段精度平滑更新，静态地形不重复生成；水面细光与轻微漂浮使用独立动画时钟，不改变记录数据。场景动画更新上限约 30 次／秒（不等同于渲染器帧率），后台、非当前页和表单遮挡时取消动画订阅；减少动态效果时停止自然动画并直接更新水量。

进行中的记录不会从界面上消失：它按统计口径以外的「展示口径」进入当天列表（`TimeMath.runningSeconds`），时长列每秒走秒并取薄荷色，副标题写明开始时刻。面板顶部的「已记录」总时长仍然只累计已结束记录，其下用一行小字说明进行中的记录停止后才计入。`TimeActivityAttributes`、`StopRecordingIntent` 与 `Palette.swift` 同时属于 App 和 `TimeRiverWidget` 两个 target：Widget 负责渲染锁屏卡片与灵动岛，计时文本交给 `Text(timerInterval:)` 由系统推进，不需要推送或 `Activity.update`。灵动岛上的「停止」按钮是 `LiveActivityIntent`，系统会在 App 进程里执行它，因此 `TimeRiverApp.init()` 注册的回调可以直接复用 `TimeRiverStore.shared`，与 App 内的停止走同一条落库路径。App 回到前台时按「当前是否有进行中的记录」收敛一次活动状态，开始、停止、编辑结束和重启都不会留下多余的活动。

底栏使用系统 `TabView`，选中滑块、按住拖动反馈和 Liquid Glass 层级由系统管理。页签切换的状态变化包在 `.smooth(duration: 0.55)` 事务里，系统玻璃选中层的滑移和 prominent 圆钮的融合／分离动画跟随该曲线（默认事务过快、缺少弧线感；可在 `RiverProminentTabs` 调整时长）。iOS 27 及以上，开始／停止按钮为系统 prominent 圆钮，与页签胶囊并排；iOS 26 使用 `tabViewBottomAccessory`，旧系统使用安全区内的材质附件。iOS 27 的分类卡片使用独立的无箭头玻璃浮层，通过系统 `UITab.frame(in:)` 读取开始按钮的真实位置，使用 SwiftUI 弹簧缩放与位移从按钮展开、收回。它是保留卡片内容的自定义过渡，不是 Picker 私有菜单动画。浮层不会替换 Tab 内容，首页不重复播放入场动画，RealityKit 场景保持同一实例；点击外部、关闭按钮或辅助功能 Escape 均可关闭。较旧系统继续使用按钮锚定的系统 popover。分类选择使用直接点选卡片，回顾页显示完整周期占比环，目标和记录使用统一的自适应内容底色与点击反馈。回归命令与独立示例数据入口见 [test/README.md](test/README.md)。
