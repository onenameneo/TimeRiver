import Foundation
import SwiftData

enum ActivityKind: String, CaseIterable, Codable, Identifiable {
    case work, study, life, rest, social, exercise

    var id: String { rawValue }

    var label: String {
        switch self {
        case .work: "工作"
        case .study: "学习"
        case .life: "生活"
        case .rest: "休息"
        case .social: "陪伴"
        case .exercise: "运动"
        }
    }

    var symbol: String {
        switch self {
        case .work: "laptopcomputer"
        case .study: "book.closed"
        case .life: "house"
        case .rest: "moon.zzz"
        case .social: "person.2"
        case .exercise: "figure.run"
        }
    }

    var color: ColorValue {
        switch self {
        case .work: .blue
        case .study: .purple
        case .life: .peach
        case .rest: .mint
        case .social: .pink
        case .exercise: .green
        }
    }
}

enum ColorValue: String, Codable, CaseIterable, Identifiable {
    case blue, purple, peach, mint, pink, green
    var id: Self { self }
}

@Model
final class TimeEntry {
    var id: UUID
    var title: String
    var kindRawValue: String
    var startedAt: Date
    var endedAt: Date?
    var goalTitle: String?
    var categoryID: UUID?
    var subcategoryID: UUID?
    var goalID: UUID?

    init(title: String, kind: ActivityKind, startedAt: Date = .now, endedAt: Date? = nil, goalTitle: String? = nil, categoryID: UUID? = nil, subcategoryID: UUID? = nil, goalID: UUID? = nil) {
        self.id = UUID()
        self.title = title
        self.kindRawValue = kind.rawValue
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.goalTitle = goalTitle
        self.categoryID = categoryID
        self.subcategoryID = subcategoryID
        self.goalID = goalID
    }

    var kind: ActivityKind {
        get { ActivityKind(rawValue: kindRawValue) ?? .life }
        set { kindRawValue = newValue.rawValue }
    }

    var isActive: Bool { endedAt == nil }

    func duration(at date: Date = .now) -> TimeInterval {
        max(0, (endedAt ?? date).timeIntervalSince(startedAt))
    }
}

@Model
final class ActivityCategory {
    var id: UUID
    var title: String
    var symbol: String
    var colorRawValue: String
    var legacyKey: String?
    var sortOrder: Int

    init(id: UUID = UUID(), title: String, symbol: String, color: ColorValue, legacyKey: String? = nil, sortOrder: Int = 100) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.colorRawValue = color.rawValue
        self.legacyKey = legacyKey
        self.sortOrder = sortOrder
    }

    var color: ColorValue { ColorValue(rawValue: colorRawValue) ?? .mint }
}

@Model
final class ActivitySubcategory {
    var id: UUID
    var categoryID: UUID
    var title: String

    init(id: UUID = UUID(), categoryID: UUID, title: String) {
        self.id = id
        self.categoryID = categoryID
        self.title = title
    }
}

@Model
final class Goal {
    var id: UUID
    var title: String
    var subtitle: String
    var colorRawValue: String
    var dailyTargetMinutes: Int
    var createdAt: Date

    init(title: String, subtitle: String, color: ColorValue, dailyTargetMinutes: Int = 120) {
        self.id = UUID()
        self.title = title
        self.subtitle = subtitle
        self.colorRawValue = color.rawValue
        self.dailyTargetMinutes = dailyTargetMinutes
        self.createdAt = .now
    }

    var color: ColorValue { ColorValue(rawValue: colorRawValue) ?? .purple }
}

struct DefaultCategory {
    let id: UUID
    let kind: ActivityKind
    let children: [String]
}

let defaultCategories: [DefaultCategory] = [
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000001")!, kind: .work, children: ["专注", "会议", "事务"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000002")!, kind: .study, children: ["阅读", "课程", "练习"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000003")!, kind: .life, children: ["家务", "出行", "购物"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000004")!, kind: .rest, children: ["睡眠", "放松"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000005")!, kind: .social, children: ["家人", "朋友"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000006")!, kind: .exercise, children: ["散步", "有氧", "力量"])
]
