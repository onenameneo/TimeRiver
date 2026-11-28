import Foundation

struct TimerStopJournal: Codable, Equatable {
  struct Stop: Codable, Equatable {
    let id: String
    let endedAt: Int64

    var payload: [String: Any] { ["id": id, "endedAt": endedAt] }
  }

  private(set) var activeID: String?
  private var stops: [Stop] = []

  var pendingStop: Stop? { stops.last }

  mutating func sync(_ id: String?) -> Bool {
    if let id, stops.contains(where: { UUID(uuidString: $0.id) == UUID(uuidString: id) }) {
      return false
    }
    activeID = id
    return true
  }

  mutating func stop(_ id: UUID, endedAt: Int64) -> Stop? {
    guard let activeID, UUID(uuidString: activeID) == id else { return nil }
    let stop = Stop(id: activeID, endedAt: endedAt)
    stops.append(stop)
    self.activeID = nil
    return stop
  }

  mutating func ackStop(_ id: UUID) -> Bool {
    guard let index = stops.firstIndex(where: { UUID(uuidString: $0.id) == id }) else {
      return false
    }
    stops.remove(at: index)
    return true
  }

  static func read(from url: URL) throws -> Self {
    do {
      return try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
      return Self()
    }
  }

  func write(to url: URL) throws {
    // The pending stop must survive process exit and be writable on the lock screen.
    try JSONEncoder().encode(self).write(to: url, options: [
      .atomic, .completeFileProtectionUntilFirstUserAuthentication,
    ])
  }
}
