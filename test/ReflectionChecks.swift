import Foundation
import SwiftData

@main
@MainActor
struct ReflectionChecks {
    static func check(_ value: Bool) { precondition(value) }

    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[2])
        let original = Schema([TimeEntry.self, Goal.self, ActivityCategory.self, ActivitySubcategory.self])
        let expanded = Schema([TimeEntry.self, Goal.self, ActivityCategory.self, ActivitySubcategory.self, ReflectionNote.self])
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        let day = calendar.date(from: DateComponents(year: 2026, month: 9, day: 30, hour: 12))!
        let start = TimePeriod.day.interval(containing: day).start
        let key = TimePeriod.day.reflectionKey(for: day)
        let weekKey = TimePeriod.week.reflectionKey(for: day)
        let monthKey = TimePeriod.month.reflectionKey(for: day)
        let otherKey = TimePeriod.day.reflectionKey(for: TimePeriod.day.moved(day, by: -1))
        let phase = CommandLine.arguments[1]
        let schema = phase == "seed" ? original : expanded
        let container = try ModelContainer(for: schema,
            configurations: ModelConfiguration(schema: schema, url: url))
        let context = ModelContext(container)
        context.autosaveEnabled = false
        switch phase {
        case "seed":
            context.insert(TimeEntry(title: "migration sentinel", kind: .work,
                startedAt: start, endedAt: start.addingTimeInterval(6 * 3600)))
            context.insert(Goal(title: "preserved goal", subtitle: "", color: .mint))
            try context.save()
            print("PASS original schema seeded")
        case "write":
            let entries = try context.fetch(FetchDescriptor<TimeEntry>())
            precondition(entries.count == 1 && entries[0].title == "migration sentinel")
            check(try context.fetch(FetchDescriptor<Goal>()).count == 1)
            let active = TimeEntry(title: "active", kind: .study, startedAt: start)
            let crossDay = TimeEntry(title: "cross-day", kind: .rest,
                startedAt: start.addingTimeInterval(-3600), endedAt: start.addingTimeInterval(1800))
            precondition(TimeMath.total(entries + [active], in: TimeMath.day(day)) == 6 * 3600)
            precondition(TimeMath.seconds(crossDay, in: TimeMath.day(day)) == 1800)
            precondition(TimeMath.percent(6 * 3600, period: .day, date: day) == 25)
            precondition(Set([key, weekKey, monthKey, otherKey]).count == 4)
            precondition(TimePeriod.day.reflectionKey(for: start.addingTimeInterval(1)) == key)
            precondition(TimePeriod.week.reflectionKey(for: TimePeriod.day.moved(day, by: -1)) == weekKey)
            try ReflectionNote.write("第一句", key: key, in: context)
            try ReflectionNote.write("上午阅读更专注。\n下周继续。", key: key, in: context)
            try ReflectionNote.write("周复盘", key: weekKey, in: context)
            try ReflectionNote.write("月复盘", key: monthKey, in: context)
            try ReflectionNote.write("前一天", key: otherKey, in: context)
            check(try context.fetch(FetchDescriptor<ReflectionNote>()).count == 4)
            print("PASS additive migration, statistics, period isolation and repeated edits")
        case "reopen":
            check(try ReflectionNote.find(key: key, in: context)?.text == "上午阅读更专注。\n下周继续。")
            check(try ReflectionNote.find(key: weekKey, in: context)?.text == "周复盘")
            check(try ReflectionNote.find(key: monthKey, in: context)?.text == "月复盘")
            check(try ReflectionNote.find(key: otherKey, in: context)?.text == "前一天")
            try ReflectionNote.write("", key: key, in: context)
            print("PASS persisted notes restored after process restart; clear saved")
        case "cleared":
            check(try ReflectionNote.find(key: key, in: context)?.text == "")
            check(try ReflectionNote.find(key: weekKey, in: context)?.text == "周复盘")
            check(try context.fetch(FetchDescriptor<TimeEntry>()).count == 1)
            print("PASS cleared note remains empty after restart; other notes and records preserved")
        default: fatalError("Unknown phase")
        }
    }
}
