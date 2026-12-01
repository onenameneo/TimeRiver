import ActivityKit
import CoreFoundation
import Flutter
import Foundation
import os

@MainActor
final class TimerLiveActivity {
  private static var channel: FlutterMethodChannel?
  private static var reconciliation: Task<Void, Never>?
  private static let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Runner", category: "LiveActivity")

  static func connect(to messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "timeriver/timer", binaryMessenger: messenger)
    channel.setMethodCallHandler(handle)
    self.channel = channel
  }

  private static func handle(_ call: FlutterMethodCall, result: FlutterResult) {
    do {
      switch call.method {
      case "sync":
        if call.arguments == nil || call.arguments is NSNull {
          try sync(id: nil, attributes: nil)
        } else if let map = call.arguments as? [String: Any],
          let id = map["id"] as? String, let entryID = UUID(uuidString: id),
          let title = map["title"] as? String,
          let symbol = map["symbol"] as? String,
          let color = map["color"] as? String,
          let startedAt = map["startedAt"] as? NSNumber,
          ["c", "s", "i", "l", "q"].contains(String(cString: startedAt.objCType)),
          CFGetTypeID(startedAt) != CFBooleanGetTypeID(),
          map["goal"] == nil || map["goal"] is NSNull || map["goal"] is String
        {
          try sync(id: id, attributes: TimeActivityAttributes(
            entryID: entryID, categoryTitle: title, symbol: symbol, colorName: color,
            startedAt: Date(timeIntervalSince1970: Double(startedAt.int64Value) / 1000),
            goalTitle: map["goal"] as? String,
            runningLabel: map["running"] as? String,
            stopLabel: map["stop"] as? String,
            stopAccessibility: map["stopAccessibility"] as? String,
            runningAccessibility: map["runningAccessibility"] as? String,
            startedLabel: map["started"] as? String))
        } else {
          result(FlutterError(code: "invalid_arguments", message: "Expected a timer or null", details: nil))
          return
        }
        result(nil)
      case "pendingStop":
        result(try TimerStopJournal.read(from: journalURL()).pendingStop?.payload)
      case "ackStop":
        guard let value = call.arguments as? String, let id = UUID(uuidString: value) else {
          result(FlutterError(code: "invalid_arguments", message: "Expected a timer UUID", details: nil))
          return
        }
        let url = try journalURL()
        var journal = try TimerStopJournal.read(from: url)
        if journal.ackStop(id) { try journal.write(to: url) }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      logger.error("Live Activity journal operation failed: \(String(describing: error), privacy: .private)")
      result(FlutterError(code: "timer_storage", message: "Could not access the timer stop journal", details: nil))
    }
  }

  private static func journalURL() throws -> URL {
    try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
      appropriateFor: nil, create: true).appendingPathComponent("timer-stop.json")
  }

  private static func sync(id: String?, attributes: TimeActivityAttributes?) throws {
    let url = try journalURL()
    var journal = try TimerStopJournal.read(from: url)
    let previousID = journal.activeID
    if journal.sync(id) {
      if journal.activeID != previousID { try journal.write(to: url) }
      scheduleReconciliation(attributes)
    } else if journal.activeID == nil {
      scheduleReconciliation(nil)
    }
  }

  static func stop(_ id: UUID) async throws {
    let url = try journalURL()
    var journal = try TimerStopJournal.read(from: url)
    if let stop = journal.stop(id, endedAt: Int64(Date.now.timeIntervalSince1970 * 1000)) {
      try journal.write(to: url)
      reconciliation?.cancel()
      channel?.invokeMethod("timerStopped", arguments: stop.payload)
    }
    for activity in Activity<TimeActivityAttributes>.activities where activity.attributes.entryID == id {
      await activity.end(nil, dismissalPolicy: .immediate)
    }
  }

  private static func scheduleReconciliation(_ desired: TimeActivityAttributes?) {
    let previous = reconciliation
    previous?.cancel()
    reconciliation = Task {
      // Wait for an in-flight end before deciding which activity can be kept.
      await previous?.value
      await reconcile(desired)
    }
  }

  private static func reconcile(_ desired: TimeActivityAttributes?) async {
    let desired = ActivityAuthorizationInfo().areActivitiesEnabled ? desired : nil
    var kept = false
    for activity in Activity<TimeActivityAttributes>.activities {
      guard !Task.isCancelled else { return }
      if !kept, let desired, matches(activity.attributes, desired),
        activity.activityState == .active || activity.activityState == .stale
      {
        kept = true
      } else {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
    }
    guard !Task.isCancelled, !kept, let desired else { return }
    do {
      _ = try Activity.request(attributes: desired,
        content: ActivityContent(state: .init(), staleDate: nil))
    } catch {
      logger.info("Live Activity unavailable: \(String(describing: error), privacy: .private)")
    }
  }

  private static func matches(_ existing: TimeActivityAttributes, _ desired: TimeActivityAttributes) -> Bool {
    existing.entryID == desired.entryID && existing.interactionVersion == desired.interactionVersion
      && existing.categoryTitle == desired.categoryTitle && existing.symbol == desired.symbol
      && existing.colorName == desired.colorName && existing.startedAt == desired.startedAt
      && existing.goalTitle == desired.goalTitle
      && existing.runningLabel == desired.runningLabel && existing.stopLabel == desired.stopLabel
      && existing.stopAccessibility == desired.stopAccessibility
      && existing.runningAccessibility == desired.runningAccessibility
      && existing.startedLabel == desired.startedLabel
  }
}
