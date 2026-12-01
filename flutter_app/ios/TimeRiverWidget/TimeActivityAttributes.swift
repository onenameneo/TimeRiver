import ActivityKit
import Foundation

/// 正在计时这条记录的实时活动内容。
///
/// 这个文件同时属于 App 与 Widget 两个 target。计时文本用
/// `Text(timerInterval:)` 交给系统时钟推进，所以活动期间不需要
/// `Activity.update`，也不需要推送；`ContentState` 因此保持为空。
struct TimeActivityAttributes: ActivityAttributes {
    static let currentInteractionVersion = 5
    struct ContentState: Codable, Hashable {}

    /// 对应 `TimeEntry.id`，用来判断已存在的活动是否还对应同一条记录。
    var entryID: UUID
    var categoryTitle: String
    var symbol: String
    /// `ColorValue` 的原始值。Widget 只拿字符串，再按共享配色还原。
    var colorName: String
    var startedAt: Date
    var goalTitle: String?
    /// 由 Flutter 按 App 语言传入的界面文案；旧活动没有这些字段。
    var runningLabel: String?
    var stopLabel: String?
    var stopAccessibility: String?
    var runningAccessibility: String?
    var startedLabel: String?
    /// 旧版本活动没有此字段，App 下次启动时会替换其交互视图。
    var interactionVersion: Int? = currentInteractionVersion
}
