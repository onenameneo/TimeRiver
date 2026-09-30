import Foundation

enum TimePeriod: String, CaseIterable, Identifiable {
    case day = "日", week = "周", month = "月"
    var id: Self { self }

    var calendarComponent: Calendar.Component {
        switch self { case .day: .day; case .week: .weekOfYear; case .month: .month }
    }

    func reflectionKey(for date: Date) -> String {
        let start = interval(containing: date).start
        // A civil-date key stays stable when the UTC offset changes.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day], from: start)
        let kind: String
        switch self { case .day: kind = "day"; case .week: kind = "week"; case .month: kind = "month" }
        return "\(kind):\(parts.year!)-\(parts.month!)-\(parts.day!)"
    }

    func interval(containing date: Date) -> DateInterval {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar.dateInterval(of: calendarComponent, for: date)!
    }

    func moved(_ date: Date, by amount: Int) -> Date {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        return calendar.date(byAdding: calendarComponent, value: amount, to: date) ?? date
    }

    func label(for date: Date) -> String {
        let interval = interval(containing: date)
        switch self {
        case .day: return interval.start.formatted(.dateTime.year().month().day().locale(Locale(identifier: "zh_CN")))
        case .week:
            let end = interval.end.addingTimeInterval(-1)
            return "\(interval.start.formatted(.dateTime.month().day().locale(Locale(identifier: "zh_CN")))) – \(end.formatted(.dateTime.month().day().locale(Locale(identifier: "zh_CN"))))"
        case .month: return interval.start.formatted(.dateTime.year().month().locale(Locale(identifier: "zh_CN")))
        }
    }

    // The day denominator is confirmed; full week/month periods are the documented v1 choice.
    func denominator(for date: Date) -> TimeInterval {
        switch self {
        case .day: return 24 * 3600
        case .week: return 7 * 24 * 3600
        case .month:
            let days = Calendar.current.range(of: .day, in: .month, for: date)?.count ?? 30
            return Double(days) * 24 * 3600
        }
    }
}

enum TimeMath {
    /// 统计口径：只累计已结束的记录。进行中的记录停止后才计入。
    static func seconds(_ entry: TimeEntry, in interval: DateInterval) -> TimeInterval {
        guard let end = entry.endedAt else { return 0 }
        return max(0, min(end, interval.end).timeIntervalSince(max(entry.startedAt, interval.start)))
    }

    /// 展示口径：进行中的记录按「现在」裁切出的可见时长。
    ///
    /// 只用于把正在计时的记录显示在时间流里，不能用于任何汇总、
    /// 占比或水量计算 —— 那些仍然走 `seconds`／`total`。
    static func runningSeconds(_ entry: TimeEntry, in interval: DateInterval, now: Date = .now) -> TimeInterval {
        guard entry.isActive else { return 0 }
        return max(0, min(now, interval.end).timeIntervalSince(max(entry.startedAt, interval.start)))
    }

    static func total(_ entries: [TimeEntry], in interval: DateInterval) -> TimeInterval {
        entries.reduce(0) { $0 + seconds($1, in: interval) }
    }

    static func percent(_ seconds: TimeInterval, period: TimePeriod, date: Date) -> Double {
        seconds / period.denominator(for: date) * 100
    }

    static func conflict(start: Date, end: Date, entries: [TimeEntry], excluding id: UUID? = nil, at now: Date = .now) -> TimeEntry? {
        entries.first {
            $0.id != id && $0.startedAt < end && ($0.endedAt ?? now) > start
        }
    }

    static func day(_ date: Date) -> DateInterval { TimePeriod.day.interval(containing: date) }

    static func days(in interval: DateInterval) -> [DateInterval] {
        var days: [DateInterval] = []
        var cursor = interval.start
        while cursor < interval.end {
            guard let day = Calendar.current.dateInterval(of: .day, for: cursor) else { break }
            days.append(day)
            cursor = day.end
        }
        return days
    }
}

func category(for entry: TimeEntry, in categories: [ActivityCategory]) -> ActivityCategory? {
    if let id = entry.categoryID, let category = categories.first(where: { $0.id == id }) { return category }
    return categories.first { $0.legacyKey == entry.kindRawValue }
}

func goal(for entry: TimeEntry, in goals: [Goal]) -> Goal? {
    if let id = entry.goalID { return goals.first { $0.id == id } }
    return goals.first { $0.title == entry.goalTitle }
}

func durationLabel(_ seconds: TimeInterval) -> String {
    guard seconds >= 60 else { return seconds > 0 ? "少于 1 分钟" : "0 分钟" }
    let minutes = Int(seconds / 60)
    if minutes >= 60 { return "\(minutes / 60) 小时 \(minutes % 60) 分" }
    return "\(minutes) 分钟"
}

// Current water is a visual state. Historical recorded durations never evaporate.
func waterProgress(entries: [TimeEntry], day: DateInterval, now: Date, isToday: Bool) -> Double {
    let completed = TimeMath.total(entries, in: day) / 60
    let lastEnd = entries.compactMap(\.endedAt).filter { $0 >= day.start && $0 <= day.end }.max() ?? day.start
    let active = entries.contains { $0.endedAt == nil }
    let idleMinutes = isToday && !active ? max(0, now.timeIntervalSince(lastEnd) / 60 - 60) : 0
    let visibleMinutes = max(0, completed - idleMinutes * 0.08)
    let milestones = [0.0, 15, 45, 90, 180, 360]
    for stage in 0..<5 where visibleMinutes < milestones[stage + 1] {
        return Double(stage) + (visibleMinutes - milestones[stage]) / (milestones[stage + 1] - milestones[stage])
    }
    return 5
}
