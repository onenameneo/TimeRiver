import Foundation
import XCTest
@testable import Runner

final class RunnerTests: XCTestCase {
  func testStopSurvivesReloadAndBlocksResyncUntilAcknowledged() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: url) }
    let id = UUID()
    let wireID = id.uuidString.lowercased()

    var journal = try TimerStopJournal.read(from: url)
    XCTAssertTrue(journal.sync(wireID))
    try journal.write(to: url)

    journal = try TimerStopJournal.read(from: url)
    XCTAssertEqual(journal.stop(id, endedAt: 1234)?.id, wireID)
    try journal.write(to: url)

    journal = try TimerStopJournal.read(from: url)
    XCTAssertNil(journal.activeID)
    XCTAssertFalse(journal.sync(id.uuidString))
    XCTAssertNil(journal.stop(id, endedAt: 5678))
    XCTAssertFalse(journal.ackStop(UUID()))
    XCTAssertEqual(journal.pendingStop, .init(id: wireID, endedAt: 1234))
    XCTAssertTrue(journal.ackStop(id))
    try journal.write(to: url)
    XCTAssertNil(try TimerStopJournal.read(from: url).pendingStop)
  }

  func testStaleStopAndResyncLeaveNewTimerAlone() {
    var journal = TimerStopJournal()
    let old = UUID()
    let new = UUID()
    XCTAssertTrue(journal.sync(old.uuidString))
    XCTAssertNotNil(journal.stop(old, endedAt: 1))
    XCTAssertTrue(journal.sync(new.uuidString))
    XCTAssertFalse(journal.sync(old.uuidString))
    XCTAssertNil(journal.stop(old, endedAt: 2))
    XCTAssertEqual(journal.activeID, new.uuidString)
    XCTAssertNotNil(journal.stop(new, endedAt: 3))
    XCTAssertEqual(journal.pendingStop?.id, new.uuidString)
    XCTAssertTrue(journal.ackStop(new))
    XCTAssertEqual(journal.pendingStop?.id, old.uuidString)
  }
}
