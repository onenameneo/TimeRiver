# iPhone Duo 与 iPad 适配记录

2026-11-30；本机 Xcode 27.0／iOS 27 SDK，`simctl` 没有 Duo 设备类型，Duo 尚未实机验收。iPad Air 13 英寸（iOS 27.0）已按本文走查竖屏、横屏和居中表单。

## 官方依据

- [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)：外屏 compact、内屏 regular；保持功能、层级与状态连续；按尺寸类别而不是方向适配；两侧安全区不对称。
- [Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/)：iOS 27.1 SDK 才把内屏延伸到屏幕边缘，并在状态栏下方竖向排列导航和工具栏；推荐用 27.1 的 Duo 模拟器检查开合、旋转和 Split View。不要读取 `UIScreen.main`。
- [Strike a pose with adaptive layouts](https://developer.apple.com/videos/play/tech-talks/111463/)：折叠区域可用 ReservedRegion 表达；系统弹层会避让；自定义并列内容可用 ArrangementView。

## 当前实现（Flutter）

| 场景 | 行为 |
| --- | --- |
| 宽度 < 700，或 16 号字缩放 > 24 | 底栏导航；首页、复盘与目标详情单列；表单从底部展开 |
| 宽度 ≥ 700，高度 ≥ 600 | 侧栏默认展开，显示图标和文字；首页与复盘双栏；表单居中 |
| 宽度 ≥ 700，高度 < 600（短横屏） | 侧栏折叠为 48 图标栏，文字保留在提示与无障碍名称中；双栏；表单居中 |
| 尺寸变化（旋转、开合、Split View） | 只改变布局：页签、所选日期、复盘周期、滚动和未提交草稿保持 |
| 辅助功能字号 | 单列和底栏优先；分类组头、侧栏行高随字号增长，不缩字或截断主操作 |
| 安全区 | `SafeArea` 按边处理，背景和渐变可延伸到屏边；不复制单侧 inset |
| 导航形式 | 只用现有底栏／侧栏；不按机型、屏幕或方向分支 |

宽度、高度规则见 `docs/flutter-ui-standard.md` 第 4 节（窗口适配）。断点切换时页面子树用同一身份保留状态，回归测试在 `flutter_app/test/ui_regressions_test.dart`。

## 未完成与工具链限制

- 本机没有 Duo 模拟器；半折叠、相机保留区域、竖向工具栏、外屏↔内屏切换和真实 Split View 均未验收。
- 项目仍用 Xcode 27.0 构建；Duo 的完整全屏体验需要 27.1 SDK，升级前不要宣称已完成 Duo 验收。
- Flutter 没有 ReservedRegion／ArrangementView 对应物，暂不接入折叠区域的专用布局；系统安全区经 `MediaQuery` 传入。
- 短横屏即使由 Duo 内屏产生，也按“高度 < 600”折叠侧栏；如果 27.1 实测内屏需要常显文字，再调整高度阈值，不按机型判断。

## 27.1 验收清单

1. 用 Xcode 27.1 构建，在 Device Hub 选择 Duo；检查完整全屏、外屏／内屏的工具栏和侧栏位置。
2. 正在计时、停留在历史日期、目标详情及有未保存输入的复盘页面，分别开合、旋转和进出 Split View；当前页、日期、周期、输入和计时应保持。
3. 内屏放在 Split View 左右两侧和三分之一宽；检查两侧不对称安全区，底栏、侧栏、日期和操作都能触达。
4. 打开分类菜单或表单后折叠；草稿保留，关闭时出现确认，不产生多余记录。
5. 平板类窗口检查侧栏展开态的文字；短横屏检查图标栏与悬停／读屏名称。
6. 最大辅助字号、VoiceOver、键盘、画中画改变窗口高度；保持各姿态功能一致。
