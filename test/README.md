# UI 与沙盘回归

## 原生几何自动检查

```sh
swiftc TimeRiver/RiverGeometry.swift test/RiverGeometryChecks.swift -o /tmp/river-geometry-checks
/tmp/river-geometry-checks
```

覆盖地形与水体网格、六阶段水面增长、201 个过渡网格、有限坐标、单位法线、水面朝向、边界、海面高度及往返确定性。实际光照、材质和界面生命周期需用下方模拟器检查。

向已启动的 iPhone 模拟器安装 Debug 构建后，运行 `python3 test/native-scene-check.py`，自动验证菜单／页签切换的动画暂停与恢复、场景实例复用、减少动态效果。脚本会重启 App，并始终使用独立预览数据库。

旧 Web 原型（`test/index.html` 与 `test/scene-check.cjs`）已删除，验收只依据原生检查。

## 原生界面复现

Debug 构建支持以下启动参数，可在 Xcode Scheme → Run → Arguments 中添加：

- `--preview-data`：独立内存数据库，包含六条示例记录和一个目标，不读写用户记录。
- `--qa-goals`：启动后切到目标页；可与 `--preview-data --qa-completed-goal` 一起检查未完成和已完成目标。`--qa-completed-goal` 只在预览数据中增加一个已完成目标及关联记录。
- `--qa-all-goals-completed`：与 `--preview-data --qa-goals` 一起使用，检查没有未完成目标时的空状态及已完成入口。
- `--qa-goal-detail`：与 `--preview-data --qa-goals` 一起进入目标详情；叠加 `--qa-empty-goal` 检查零记录空状态，或叠加 `--qa-completed-goal --qa-completed-detail` 检查已完成详情。
- `--qa-river-scroll`：等待 4 秒后上滑到记录面板，停留 6 秒后返回顶部，检查收起／恢复；与 `--preview-data` 一起使用。
- `--qa-native-tabs`：自动切到目标再返回时间流，检查原生页签切换与记录附件的显示／隐藏；与 `--preview-data` 一起使用。
- `--qa-record-action`：经过 prominent Tab 的实际 selection 路由，等待 6 秒后打开、4 秒后关闭、再等 4 秒打开开始面板，验证按钮锚点及重复呈现；与 `--preview-data` 一起使用。
- `--qa-record-menu`：自动展开再关闭记录菜单，检查菜单从开始按钮原位展开／收回；与 `--preview-data` 一起使用。
- `--qa-categories`：自动进入分类管理；与 `--preview-data` 一起使用。可叠加 `--qa-category-expanded` 展开工作分类，或 `--qa-category-form` 打开新增分类表单。
- `--qa-active-record`：启动后立即创建一条已进行 22 分钟的进行中记录，用于检查时间流里的进行中行、顶部提示与实时活动；与 `--preview-data` 一起使用。
- `--qa-stop-intent`：等 8 秒后执行 `StopRecordingIntent.perform()`，验证结束记录并收起实时活动的落库路径；与 `--preview-data --qa-active-record` 一起使用。
- `--qa-previous-day`：等 6 秒后切到前一天，用于检查进行中的记录只在所属日期显示；与 `--preview-data --qa-active-record` 一起使用。
- `--preview-diagnostics`：将 RealityKit 水量、活动状态、减少动态效果状态、动画订阅和时钟写入临时目录 `river-scene.txt`；`river-scene-lifetime.txt` 记录场景创建次数，菜单开关前后应保持为 1。
- `--river-stage 0` 至 `--river-stage 5`：只覆盖沙盘视觉阶段，便于独立检查六阶段，不修改记录或统计；可传入小数。
- `--river-reduced-motion`：只对沙盘启用减少动态效果，便于验证没有动画订阅；完整页面仍需检查系统辅助功能设置。

以上参数在 Release 构建中不启用。

## 人工交互检查

1. 零记录时显示干河床，没有落水滴和涟漪；不操作时记录时长仍为零。
2. 首页上滑，沙盘缓慢转向并抬高视角、小幅缩小与淡出，退入记录面板背后；回滚沿原路径恢复，下拉顶部时有有限的弹性放大。空记录也可以上滑收起沙盘。
3. 点击底栏开始按钮打开分类面板，iOS 27 系统 prominent 入口打开原生 sheet；下滑或点击关闭按钮后关闭面板。选择分类并确认后开始，按钮变为停止；滚动和切换日期不会移除结束入口。
4. 开始计时后，当天列表立刻出现这条记录：副标题“正在计时 · HH:MM 开始”，时长列每秒走秒并取薄荷色，图标带薄荷色描边，排在列表最前；顶部“已记录”数字不变，其下出现“工作正在计时，停止后计入统计”。切到历史日期后该行与提示都不显示（历史日期“已记录”仍为原值），切回今天恢复；切日期不影响底部按钮仍处于“停止”状态与实时活动仍在。
5. 计时中离开 App，检查灵动岛紧凑态为分类图标＋分类色计时，宽度不会被时间文本撑满；长按展开后，上方显示“正在计时”和 Time River，下方分类、目标、时长、开始时间和“结束”按钮清晰可见。锁屏为深墨绿双层卡片，标题不能被计时挤掉。
   - Xcode 中打开 `TimeRiverLiveActivity.swift` 的预览，检查锁屏、紧凑态、展开态、长标题与跨小时场景；目标为空时应显示“正在计时”。
   - 检查大字号和窄屏：标题与目标单行截断，时间可缩放、按钮可换行，不互相覆盖；紧凑态超过一小时仍显示累计分钟（如 `82:09`）。
   - 修改 Widget 后完整构建并安装 App 与扩展，打开 App 会替换旧版实时活动。若仍显示旧布局，先 Clean Build Folder 再构建；不要为刷新布局删除用户数据。
6. 点灵动岛或锁屏上的“停止”，确认记录直接结束并出现结束时间（不会打开 App 界面，实时活动随即收起）；回到 App 后列表、汇总与水量都已更新，底部按钮回到“开始记录”。分别检查 App 在后台、被系统终止后的冷启动，以及重复点击；真实锁屏点按需要人工验收。停止意图直接编译进 App 和 Widget，使用系统默认标识与主 App 后台执行策略；更新安装后先打开 App，已有活动会按交互版本替换，不需要删除记录。
7. 结束计时，列表、汇总与水量更新；模型过渡到新水量。
8. 切换页签、进入后台或打开表单后暂停模型，返回恢复。
9. 开启系统“减少动态效果”，沙盘不漂浮、不旋转，水量直接切换。
10. 浅色／深色模式下查看首页、目标、复盘、分类与编辑表单，以及锁屏上的实时活动卡片；大字号下检查文字及点击区域。

## 原生控件回归范围

- 底栏使用系统 `TabView`，不再隐藏系统 tab bar 或安装自定义拖动手势。
- 按住任一页签并左右拖动，观察系统玻璃选中层；检查点击、拖出边界、VoiceOver 和减少动态效果。
- 时间流页显示记录附件或 prominent 圆钮，目标／复盘页隐藏；返回后计时状态保持。
- iOS 27 compact 分类面板使用原生 sheet，regular 使用按钮锚定的 popover，系统负责呈现、避让与关闭；旧系统使用按钮锚定的 popover，检查展开、点击外部关闭、关闭按钮、选择分类后开始计时和结束保存。
- 菜单只有点选分类并点击“开始计时”才创建记录。

自动启动参数覆盖程序化页签切换和 popover 展开／关闭，不能替代真实触摸拖动与辅助功能检查。

## 分类管理回归

1. 使用 `--preview-data --qa-categories` 启动：十个分类默认收起，显示图标、名称、单行子类摘要；导航栏有返回及新增按钮。
2. 展开分类，原有子类及行内输入出现，摘要隐藏。输入新名称后点加号或键盘完成，子类立即出现，输入清空且保持焦点；连续添加不需要打开弹窗。
3. 全空白名称不可添加；同一分类中重复名称（含首尾空白、大小写差异）不可添加，不同分类允许同名。
4. 打开新增分类，直接点图标和颜色；名称旁预览同步更新。空白或重复名称不可保存；保存后列表出现分类，取消不写入数据。
5. 检查深浅色、大字号和长名称：分类名称可换行，摘要单行截断，图标／颜色按钮有可见选中态与 VoiceOver 标签；键盘弹出后仍可滚动表单。
6. 展开、收起及返回首页后，历史记录、默认分类与子类不受影响；Release 不响应 QA 启动参数。

## 目标状态回归

1. 用 `--preview-data --qa-goals --qa-completed-goal` 启动：未完成目标显示累计投入，不显示“进行中”；“已完成目标”进入独立列表，详情仍有累计投入、活动构成和相关记录。
2. 在未完成目标详情点“标记完成”：目标移入已完成列表，新计时的目标选择器不再列出它；补记和编辑记录仍能选择它。
3. 在已完成目标详情点“撤销完成”：目标返回未完成列表及新计时选择器，旧记录和累计投入不归零。
4. 用 `--preview-data --qa-goals --qa-all-goals-completed` 检查无未完成目标时，空状态和已完成入口同时可见。
5. 编辑目标名称并返回目标详情、时间流和复盘，检查已关联记录仍归属原目标；同名和空白名称不能保存。

## 清透配色与外观

运行 `python3 test/palette-check.py` 检查深浅两套主题的正文、次要文字、分类文字、主按钮与实时活动，包含浅青绿重点底色，共 112 组实色组合达到 4.5:1。材质与透明叠加仍需视觉验收。

- 首页原生工具栏的半明半暗图标 → 外观：跟随系统／浅色／深色，菜单显示当前选择。
- 切换外观后查看首页、目标、复盘、分类、补记与开始计时菜单；主按钮与分类选中态应清晰，原有记录保持。
- 重启 App 检查偏好保留；选「跟随系统」后切换系统外观，水景光照及页面应同步变化。
- 使用 `--preview-data --preview-diagnostics -riverAppearance light` 或 `-riverAppearance dark` 可临时覆盖启动外观；这些 UserDefaults 启动参数不会保存偏好。场景诊断的 `night` 应对应实际外观，切换时 `createdViews` 保持 1。
- 深色模式下检查降低透明度与减少动态效果；锁屏与灵动岛采用独立夜色，不跟随 App 内强制浅色。

## 复盘环形图与笔记

- `python3 test/reflection-check.py`：临时目录中运行独立 SwiftData 存储，检查旧 schema 迁移、记录保留、日周月隔离、反复编辑、重启恢复与清空保存；不读写用户数据库。
- Debug 启动参数 `--preview-data --qa-reflection` 直接打开复盘示例页；叠加 `--qa-reflection-empty` 查看上个周期空状态、`--qa-reflection-week`／`--qa-reflection-month` 查看周月、`--qa-reflection-note` 滚动到笔记区域。辅助状态只对预览数据库生效。
- 核对分类环形图与总时长、分类列表一致，灰色部分有中性说明；进行中记录不计入，跨日只统计周期内部分。
- 输入中文、多行笔记，立刻切换日期/周期/页签再回来；文字仍在原周期。清空后重启仍为空。实际持久重启验收使用专用测试安装，预览数据库按设计在退出后清空。
- 点击分类 → 子类 → 编辑记录，返回后环形图更新；展开更多统计检查周月趋势和目标明细。
- 检查浅色、深色、大字号、VoiceOver；键盘出现时可滚动，完成按钮收起键盘。


## iPad 与展开窗口

安装 Debug 构建到已启动的 iPad 模拟器：

```sh
python3 test/adaptive-layout-check.py --device <iPad-UUID>
python3 test/native-scene-check.py --device <iPhone-UUID>
```

前者使用独立内存预览数据库，自动在完整窗口 regular → 390pt compact → 740pt regular → 660pt compact → 完整窗口 regular 间切换，验证 RealityKit 创建次数保持为 1，并检查复盘编辑器和记录菜单草稿的状态都保持。后者检查记录菜单／页签切换后的暂停与恢复、减少动态效果；多个模拟器同时启动时应明确指定 UUID。

- `--preview-data --qa-window-width 740`：约束内容宽度，验证小型展开窗口的双栏；换成 `660`／`390` 并附加 `--qa-size-class compact` 验证单列及紧凑内容。宽度参数本身不改变尺寸类别，也不会模拟特定折叠机型。
- `--preview-data --qa-window-width 820 --qa-window-height 620`：验证宽而短的内容窗口、滚动空间与菜单高度；这是测试内容窗口尺寸，不等同于设备旋转。
- `--preview-data --qa-layout-resize --preview-diagnostics`：反复调整同一视图宽度，检查场景复用；叠加 `--qa-reflection` 检查笔记状态。测试笔记只写入内存预览数据库。
- 在 iPad 检查系统顶栏与侧栏、记录入口的原生 popover、开始／结束后状态；辅助功能字号应回到单列。
- 人工检查真实窗口缩放、侧栏开关、横竖屏、键盘弹出和 VoiceOver。当前 Xcode 无 iPhone Duo 模拟器，特定折叠姿态／铰链／尺寸类别转换需对应设备补验。

## Duo 通用适配回归

- `--qa-size-class compact`／`regular`：同步覆盖 SwiftUI 与 UIKit 尺寸类别，仅用于布局回归，不模拟 Duo 的系统侧边栏或硬件姿态。
- `--qa-safe-area-leading 80`／`--qa-safe-area-trailing 80`：分别增加 UIKit 容器一侧的安全区（同步到 SwiftUI），检查内容在左右不对称空间中的布局。
- `--qa-layout-resize --qa-record-draft-resize`：分类菜单在 tab 与记录面板间反复打开，检查分类、子类与关联目标保留，沙盘实例保持 1。该场景已包含在 adaptive-layout-check.py。
- Xcode 27.1 的全屏、真实竖向栏、折叠避让与 Split View 验收见 [Duo 适配记录](../docs/iphone-duo.md)。
