import AppIntents
import Foundation

/// 同一份源码编译进 App 和 Widget，使两端都生成停止动作的元数据。
/// 系统使用默认意图标识映射到 App；不要把 bundle identifier 写进标识。
struct StopRecordingIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "停止计时"
    static let description = IntentDescription("结束正在进行的计时并保存记录")
    static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

    @available(iOS 26, *)
    static var supportedModes: IntentModes { .background }

    @available(iOS 27, *)
    static var allowedExecutionTargets: IntentExecutionTargets { .main }

    @MainActor
    func perform() async throws -> some IntentResult {
        // 直接访问共享容器，不依赖 SwiftUI App / Scene 先初始化回调。
        try await stopActiveEntry()
        return .result()
    }
}

#if WIDGET_EXTENSION
// LiveActivityIntent 必须交给 App。误分发时明确失败，不能假装保存成功。
@MainActor
private func stopActiveEntry() async throws {
    throw StopRecordingError.appExecutionRequired
}

private enum StopRecordingError: LocalizedError {
    case appExecutionRequired

    var errorDescription: String? { "请由 Time River 结束计时并保存记录" }
}
#endif
