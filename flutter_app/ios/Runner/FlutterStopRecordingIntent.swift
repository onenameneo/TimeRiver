import AppIntents
import Foundation

struct FlutterStopRecordingIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "停止计时"
  static var isDiscoverable: Bool { false }
  static var authenticationPolicy: IntentAuthenticationPolicy { .alwaysAllowed }

  @available(iOS 26, *)
  static var supportedModes: IntentModes { .background }

  @available(iOS 27, *)
  static var allowedExecutionTargets: IntentExecutionTargets { .main }

  @Parameter(title: "Timer ID") var entryID: String

  init() {}

  init(entryID: UUID) {
    self.entryID = entryID.uuidString
  }

  @MainActor
  func perform() async throws -> some IntentResult {
    if let id = UUID(uuidString: entryID) {
      try await stop(id)
    }
    return .result()
  }

  @MainActor
  private func stop(_ id: UUID) async throws {
    #if WIDGET_EXTENSION
    throw CocoaError(.featureUnsupported)
    #else
    try await TimerLiveActivity.stop(id)
    #endif
  }
}
