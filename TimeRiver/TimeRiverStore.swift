import Foundation
import SwiftData

/// App 与 App Intent 共用的数据容器。
///
/// 实时活动上的「停止」按钮是 `LiveActivityIntent`，`perform()` 在 App
/// 进程内执行。共用同一个容器，按钮结束后界面上的 `@Query` 会直接刷新，
/// 不需要额外的通知机制。
enum TimeRiverStore {
    static let shared: ModelContainer = makeContainer()

    private static func makeContainer() -> ModelContainer {
        let schema = Schema([TimeEntry.self, Goal.self, ActivityCategory.self, ActivitySubcategory.self, ReflectionNote.self])
        do {
            return try ModelContainer(for: schema,
                configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: previewMode))
        } catch {
            fatalError("无法创建数据容器：\(error)")
        }
    }
}

var previewMode: Bool {
    #if DEBUG
    ProcessInfo.processInfo.arguments.contains("--preview-data")
    #else
    false
    #endif
}
