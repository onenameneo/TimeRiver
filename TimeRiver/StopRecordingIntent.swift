import AppIntents
import Foundation

/// 灵动岛／锁屏实时活动上的「停止」按钮。
///
/// 这个文件同时属于 App 与 Widget 两个 target：Widget 需要它来构造
/// `Button(intent:)`，而 `LiveActivityIntent` 保证点击后由 **App 进程**
/// 执行 `perform()`（必要时系统会先把 App 拉起来），所以真正结束记录的
/// 逻辑留在 App 侧的 `TimeActivityBridge.stopHandler` 里。
struct StopRecordingIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "停止计时"
    static var description = IntentDescription("结束正在进行的计时并保存记录")
    /// 这个文件在两个 target 各编译一份，显式固定标识符，
    /// 保证 Widget 里编码的意图一定能对应到 App 侧的实现。
    static var persistentIdentifier: String { "com.neoland.TimeRiver.stopRecording" }

    func perform() async throws -> some IntentResult {
        await TimeActivityBridge.stopHandler?()
        return .result()
    }
}
