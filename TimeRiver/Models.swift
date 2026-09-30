import Foundation
import SwiftData

enum ActivityKind: String, CaseIterable, Codable, Identifiable {
    case work, study, rest, sleep, entertainment, exercise, social, food, commute, life

    var id: String { rawValue }

    var label: String {
        switch self {
        case .work: "工作"
        case .study: "学习"
        case .rest: "休息"
        case .sleep: "睡眠"
        case .entertainment: "娱乐"
        case .exercise: "运动"
        case .social: "社交"
        case .food: "饮食"
        case .commute: "通勤"
        case .life: "生活事务"
        }
    }

    var symbol: String {
        switch self {
        case .work: "laptopcomputer"
        case .study: "book.closed"
        case .rest: "leaf"
        case .sleep: "moon.zzz"
        case .entertainment: "gamecontroller"
        case .exercise: "figure.run"
        case .social: "person.2"
        case .food: "fork.knife"
        case .commute: "tram.fill"
        case .life: "house"
        }
    }

    var color: ColorValue {
        switch self {
        case .work: .blue
        case .study: .purple
        case .rest: .mint
        case .sleep: .indigo
        case .entertainment: .red
        case .exercise: .green
        case .social: .pink
        case .food: .amber
        case .commute: .teal
        case .life: .peach
        }
    }
}

// `ColorValue` 位于 Palette.swift，与实时活动 Widget 共用。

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
    var completedAt: Date?

    init(title: String, subtitle: String, color: ColorValue, dailyTargetMinutes: Int = 120) {
        self.id = UUID()
        self.title = title
        self.subtitle = subtitle
        self.colorRawValue = color.rawValue
        self.dailyTargetMinutes = dailyTargetMinutes
        self.createdAt = .now
        self.completedAt = nil
    }

    var color: ColorValue { ColorValue(rawValue: colorRawValue) ?? .purple }
}

@Model
final class ReflectionNote {
    @Attribute(.unique) var periodKey: String
    var text: String

    init(periodKey: String, text: String = "") {
        self.periodKey = periodKey
        self.text = text
    }

    static func find(key: String, in context: ModelContext) throws -> ReflectionNote? {
        var descriptor = FetchDescriptor<ReflectionNote>(predicate: #Predicate { $0.periodKey == key })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// Explicit saves keep even the final edit before a date/tab change durable.
    static func write(_ text: String, key: String, in context: ModelContext) throws {
        if let note = try find(key: key, in: context) {
            note.text = text
        } else if !text.isEmpty {
            context.insert(ReflectionNote(periodKey: key, text: text))
        }
        if context.hasChanges { try context.save() }
    }
}

struct DefaultCategory {
    let id: UUID
    let kind: ActivityKind
    let children: [String]
}

let defaultCategories: [DefaultCategory] = [
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000001")!, kind: .work, children: ["深度工作", "会议", "沟通"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000002")!, kind: .study, children: ["阅读", "课程", "练习"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000003")!, kind: .rest, children: ["放松", "放空", "冥想"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000004")!, kind: .sleep, children: ["夜间睡眠", "午睡"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000005")!, kind: .entertainment, children: ["游戏", "影音", "兴趣"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000006")!, kind: .exercise, children: ["散步", "有氧", "力量"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000007")!, kind: .social, children: ["家人", "朋友", "聚会"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000008")!, kind: .food, children: ["用餐", "做饭", "茶歇"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000009")!, kind: .commute, children: ["步行", "公共交通", "驾车"]),
    DefaultCategory(id: UUID(uuidString: "A1000000-0000-0000-0000-000000000010")!, kind: .life, children: ["家务", "购物", "就医"])
]
