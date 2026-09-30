import ActivityKit
import Foundation

/// 正在计时这条记录的实时活动内容。
///
/// 这个文件同时属于 App 与 Widget 两个 target。计时文本用
/// `Text(timerInterval:)` 交给系统时钟推进，所以活动期间不需要
/// `Activity.update`，也不需要推送；`ContentState` 因此保持为空。
struct TimeActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {}

    /// 对应 `TimeEntry.id`，用来判断已存在的活动是否还对应同一条记录。
    var entryID: UUID
    var categoryTitle: String
    var symbol: String
    /// `ColorValue` 的原始值。Widget 只拿字符串，再按共享配色还原。
    var colorName: String
    var startedAt: Date
    var goalTitle: String?
}

/// App 与 Widget 之间的桥。
///
/// 灵动岛上的按钮由 Widget 渲染，但 `LiveActivityIntent` 保证
/// `perform()` 在 App 进程执行，所以 App 在 `init()` 里注册回调即可；
/// Widget 进程里这个属性始终是 nil，也不会被调用。这样 Widget target
/// 不需要链接 SwiftData，也不需要打开数据库。
enum TimeActivityBridge {
    static var stopHandler: (@MainActor () async -> Void)?
}
