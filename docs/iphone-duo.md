# iPhone Duo 适配记录

2026-09-30；本机 Xcode 27.0／iOS 27 SDK，无 Duo 模拟器。

## 官方依据

- [Designing for iPhone Duo](https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo)：外屏 compact、内屏 regular；保持功能、层级与状态连续，工具栏与标签栏交由系统排列，内容按各侧安全区布局。
- [Prepare your app for iPhone Duo](https://developer.apple.com/videos/play/tech-talks/111461/)：Xcode 27.1／iOS 27.1 SDK 提供完整全屏；避免按设备 idiom、屏幕或方向判断布局，测试左右不对称安全区及 Split View。
- [Strike a pose with adaptive layouts](https://developer.apple.com/videos/play/tech-talks/111463/)：折叠区域通过 ReservedRegion 表达；系统 popover、sheet 和警告会适配避让，自定义并列内容可采用 ArrangementView。

## 当前实现

| 场景 | 行为 |
| --- | --- |
| compact 水平尺寸类别 | 首页、复盘与目标详情单列；系统 prominent 入口提供开始／停止 |
| regular 水平尺寸类别 | 首页、复盘与目标详情双栏；记录面板内提供开始／停止 |
| 辅助功能字号 | 内容单列，记录操作纵向排列 |
| 工具栏／标签栏移动 | 使用 NavigationStack、ToolbarItemGroup、TabView；分类与外观有文字和符号，由系统选择呈现方式 |
| 分类菜单 | 使用系统呈现，不使用屏幕坐标或“按钮在底部”的假设；compact 使用 sheet，regular 使用按钮锚定的 popover |
| 尺寸类别变化 | 关闭当前菜单，保留分类、子类及关联目标草稿；重新打开可继续；显式关闭按钮或开始计时后清空 |
| 状态与数据 | AnyLayout 保留子视图身份；日期、复盘笔记及计时存储不按尺寸重建 |
| 安全区 | 正文和操作留在安全区内，背景可延伸；不复制一侧的 inset 到另一侧 |

内容最大宽度限制是阅读宽度，双栏决策不再使用 700pt 的屏幕断点。未强制 Duo 使用侧栏，保留系统默认标签栏位置。未增加方向或机型专用分支。

## 当前工具链限制

本次没有接入 27.1 才提供的 ReservedRegion／ArrangementView。自定义双栏不会因此自动获得按折叠区域重新分配每栏的能力。现有模拟器与 QA 参数可验证尺寸类别、窗口约束、安全区及状态迁移，不能证明 Duo 的半折叠、相机保留区域、竖向工具栏和真实 Split View 已完成验收。

## 27.1 Device Hub 后续验收

1. 使用 Xcode 27.1 构建并选择 Duo；检查完整全屏以及外屏／内屏的工具栏位置。
2. 正在计时、停留在历史日期、目标详情及有未保存输入的复盘页面，分别展开、收起、旋转；当前页、日期、输入和计时应保持。
3. 在内屏将 App 分别放到 Split View 左侧和右侧；检查两侧不对称安全区，列表、日期及操作都能访问。
4. 打开分类菜单后折叠；检查锚点、系统避让及草稿保留，不创建多余记录。
5. 将 RiverColumns 的并列内容按需要接入 ArrangementView／SplitArrangement；导航容器仍在外层。书本与桌面半折叠姿态下，确保模型、统计、日期及主操作清晰可见、可触达。
6. 检查大字号、VoiceOver、键盘、PiP 改变窗口高度以及内屏相机启用；保持各姿态功能一致。

模拟器回归与截图保存在 `output/duo/`，命令见 `test/README.md`。所有自动场景使用独立预览数据库。
