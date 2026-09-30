import SwiftData
import SwiftUI

struct InsightsView: View {
    @Query private var entries: [TimeEntry]
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @State private var period: TimePeriod = .day
    @State private var anchor = Date.now
    @State private var showingGoals = false
    @State private var trendCategoryID: UUID?

    private var interval: DateInterval { period.interval(containing: anchor) }
    private var total: TimeInterval { TimeMath.total(entries, in: interval) }
    private var ranked: [ActivityCategory] {
        categories.filter { seconds(for: $0) > 0 }.sorted { seconds(for: $0) > seconds(for: $1) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("回顾").font(.system(.largeTitle, design: .rounded, weight: .bold)).foregroundStyle(TimeRiverTheme.ink)
                    Picker("范围", selection: $period) {
                        ForEach(TimePeriod.allCases) { item in Text(item.rawValue).tag(item) }
                    }
                    .pickerStyle(.segmented)
                    rangeSelector
                    HStack(spacing: 20) {
                        ZStack {
                            Circle().stroke(TimeRiverTheme.inset, lineWidth: 10)
                            Circle().trim(from: 0, to: min(1, total / period.denominator(for: anchor)))
                                .stroke(TimeRiverTheme.mint, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Image(systemName: "drop.fill").font(.title2).foregroundStyle(TimeRiverTheme.mint)
                        }.frame(width: 76, height: 76).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 7) {
                            Text("已记录").font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                            Text(durationLabel(total)).font(.system(.title2, design: .rounded, weight: .bold))
                                .foregroundStyle(TimeRiverTheme.ink).contentTransition(.numericText())
                            Text("占\(period == .day ? "全天" : "完整周期") \(percentText(TimeMath.percent(total, period: period, date: anchor)))")
                                .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(24).frame(maxWidth: .infinity, alignment: .leading)
                    .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 26))
                    if let active = entries.first(where: { $0.isActive }) {
                        Text("\(TimeRiver.category(for: active, in: categories)?.title ?? active.title)正在计时，停止后计入统计")
                            .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                    }
                    if !goals.isEmpty {
                        Picker("视角", selection: $showingGoals) {
                            Text("分类").tag(false)
                            Text("目标").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                    if showingGoals && !goals.isEmpty { goalBreakdown }
                    else { categoryBreakdown }
                    if period != .day { trend }
                    Text("时长仅来自已结束记录；剩余时间可能包含未记录、正在计时及未来时段。")
                        .font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
                        .padding(.top, 5)
                }
                .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
            .background { AuroraBackground() }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var rangeSelector: some View {
        HStack {
            Button { anchor = period.moved(anchor, by: -1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }.accessibilityLabel("上一个周期")
            Spacer()
            Text(period.label(for: anchor)).font(.subheadline.weight(.medium)).foregroundStyle(TimeRiverTheme.ink)
            Spacer()
            Button { anchor = period.moved(anchor, by: 1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }.accessibilityLabel("下一个周期")
                .disabled(period.interval(containing: anchor).start >= period.interval(containing: .now).start)
            if period.interval(containing: anchor).start != period.interval(containing: .now).start {
                Button("当前") { anchor = .now }.font(.caption.weight(.semibold))
            }
        }
        .buttonStyle(RiverPressStyle()).foregroundStyle(TimeRiverTheme.mintDeep)
    }

    private var categoryBreakdown: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("时间去了哪里").font(.headline).foregroundStyle(TimeRiverTheme.ink)
            if ranked.isEmpty { RiverEmptyState(symbol: "chart.bar.xaxis", title: "还没有完成的记录", subtitle: "结束计时后，时间分布会出现在这里") }
            ForEach(ranked, id: \.id) { category in
                NavigationLink {
                    CategoryDetailView(category: category, interval: interval, period: period, anchor: anchor)
                } label: {
                    StatRow(title: category.title, symbol: category.symbol, color: category.color.color,
                        seconds: seconds(for: category), denominator: period.denominator(for: anchor),
                        periodName: period == .day ? "全天" : "周期")
                }
                .buttonStyle(RiverPressStyle())
            }
        }
    }

    private var goalBreakdown: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("目标投入").font(.headline).foregroundStyle(TimeRiverTheme.ink)
            ForEach(goals.filter { goalSeconds(for: $0) > 0 }, id: \.id) { goal in
                NavigationLink {
                    GoalDetailView(goal: goal, interval: interval)
                } label: {
                    StatRow(title: goal.completedAt == nil ? goal.title : "\(goal.title) · 已完成",
                        symbol: "flag", color: goal.color.color,
                        seconds: goalSeconds(for: goal),
                        denominator: period.denominator(for: anchor), periodName: period == .day ? "全天" : "周期")
                }
                .buttonStyle(RiverPressStyle())
            }
            NavigationLink {
                PeriodRecordListView(title: "未关联目标", interval: interval, filter: .unlinked)
            } label: {
                StatRow(title: "未关联目标", symbol: "circle.dashed", color: TimeRiverTheme.inkSoft,
                    seconds: entries.filter { TimeRiver.goal(for: $0, in: goals) == nil }
                        .reduce(0) { $0 + TimeMath.seconds($1, in: interval) },
                    denominator: period.denominator(for: anchor), periodName: period == .day ? "全天" : "周期")
            }
            .buttonStyle(RiverPressStyle())
        }
    }

    private func goalSeconds(for goal: Goal) -> TimeInterval {
        entries.filter { TimeRiver.goal(for: $0, in: goals)?.id == goal.id }
            .reduce(0) { $0 + TimeMath.seconds($1, in: interval) }
    }

    private var trend: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("每日趋势").font(.headline).foregroundStyle(TimeRiverTheme.ink)
                Spacer()
                Menu {
                    Button("全部分类") { trendCategoryID = nil }
                    ForEach(categories, id: \.id) { item in
                        Button(item.title) { trendCategoryID = item.id }
                    }
                } label: {
                    Text(categories.first(where: { $0.id == trendCategoryID })?.title ?? "全部分类")
                        .font(.caption).foregroundStyle(TimeRiverTheme.mintDeep)
                }
            }
            let days = TimeMath.days(in: interval).filter { $0.start <= .now }
            let values = days.map { day in
                entries.filter { entry in
                    trendCategoryID == nil || TimeRiver.category(for: entry, in: categories)?.id == trendCategoryID
                }.reduce(0) { $0 + TimeMath.seconds($1, in: day) }
            }
            let maximum = max(3600, values.max() ?? 0)
            ScrollView(.horizontal) {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                        NavigationLink {
                            PeriodRecordListView(title: day.start.formatted(.dateTime.month().day()),
                                interval: day, filter: trendCategoryID.map(RecordFilter.category) ?? .all)
                        } label: {
                            VStack(spacing: 6) {
                                Text(values[index] > 0 ? formatDuration(values[index]) : "—")
                                    .font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.85)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(values[index] > 0 ? TimeRiverTheme.mint : Color.gray.opacity(0.16))
                                    .frame(width: 29, height: max(5, values[index] / maximum * 82))
                                    .frame(height: 82, alignment: .bottom)
                                Text(day.start.formatted(.dateTime.day()))
                                    .font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
                            }
                            .frame(width: 48)
                        }
                        .buttonStyle(RiverPressStyle())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(16)
        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func seconds(for item: ActivityCategory) -> TimeInterval {
        entries.filter { TimeRiver.category(for: $0, in: categories)?.id == item.id }
            .reduce(0) { $0 + TimeMath.seconds($1, in: interval) }
    }
}

private struct StatRow: View {
    let title: String
    let symbol: String
    let color: Color
    let seconds: TimeInterval
    let denominator: TimeInterval
    let periodName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: symbol).foregroundStyle(color).frame(width: 22)
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(TimeRiverTheme.ink)
                Spacer()
                Text(durationLabel(seconds)).font(.caption).foregroundStyle(TimeRiverTheme.ink)
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
            }
            GeometryReader { proxy in
                Capsule().fill(color.opacity(0.12))
                    .overlay(alignment: .leading) {
                        Capsule().fill(color).frame(width: proxy.size.width * min(1, seconds / denominator))
                    }
            }
            .frame(height: 7)
            Text("占\(periodName) \(percentText(seconds / denominator * 100))")
                .font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
        }
        .padding(15)
        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 18))
    }
}

struct CategoryDetailView: View {
    let category: ActivityCategory
    let interval: DateInterval
    let period: TimePeriod
    let anchor: Date
    @Query private var entries: [TimeEntry]
    @Query private var categories: [ActivityCategory]
    @Query private var children: [ActivitySubcategory]
    @State private var editingEntry: TimeEntry?

    private var matching: [TimeEntry] {
        entries.filter { TimeMath.seconds($0, in: interval) > 0 &&
            TimeRiver.category(for: $0, in: categories)?.id == category.id }
            .sorted { $0.startedAt > $1.startedAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("已记录 \(durationLabel(TimeMath.total(matching, in: interval)))")
                    .font(.title3.bold()).foregroundStyle(TimeRiverTheme.ink)
                Text("占\(period == .day ? "全天" : "周期") \(percentText(TimeMath.percent(TimeMath.total(matching, in: interval), period: period, date: anchor)))")
                    .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                ForEach(children.filter { $0.categoryID == category.id }, id: \.id) { child in
                    NavigationLink {
                        PeriodRecordListView(title: child.title, interval: interval, filter: .subcategory(child.id))
                    } label: {
                        StatRow(title: child.title, symbol: category.symbol, color: category.color.color,
                            seconds: TimeMath.total(matching.filter { $0.subcategoryID == child.id }, in: interval),
                            denominator: period.denominator(for: anchor), periodName: period == .day ? "全天" : "周期")
                    }
                    .buttonStyle(RiverPressStyle())
                }
                if matching.contains(where: { $0.subcategoryID == nil }) {
                    NavigationLink {
                        PeriodRecordListView(title: "未细分", interval: interval, filter: .unsubcategorized(category.id))
                    } label: {
                        StatRow(title: "未细分", symbol: category.symbol, color: category.color.color,
                            seconds: TimeMath.total(matching.filter { $0.subcategoryID == nil }, in: interval),
                            denominator: period.denominator(for: anchor), periodName: period == .day ? "全天" : "周期")
                    }
                    .buttonStyle(RiverPressStyle())
                }
                Text("记录明细").font(.headline).foregroundStyle(TimeRiverTheme.ink).padding(.top, 10)
                ForEach(matching, id: \.id) { entry in
                    Button { editingEntry = entry } label: {
                        RecordRow(entry: entry, interval: interval, category: category,
                            subcategory: children.first { $0.id == entry.subcategoryID }, goal: nil)
                    }
                    .buttonStyle(RiverPressStyle())
                }
            }
            .padding(20)
        }
        .background(TimeRiverTheme.page)
        .navigationTitle(category.title)
        .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
    }
}

enum RecordFilter {
    case all, category(UUID), subcategory(UUID), unsubcategorized(UUID), goal(UUID), unlinked
}

struct PeriodRecordListView: View {
    let title: String
    let interval: DateInterval
    let filter: RecordFilter
    @Query private var entries: [TimeEntry]
    @Query private var categories: [ActivityCategory]
    @Query private var children: [ActivitySubcategory]
    @Query private var goals: [Goal]
    @State private var editingEntry: TimeEntry?

    private var matching: [TimeEntry] {
        entries.filter { entry in
            guard TimeMath.seconds(entry, in: interval) > 0 else { return false }
            switch filter {
            case .all: return true
            case .category(let id): return TimeRiver.category(for: entry, in: categories)?.id == id
            case .subcategory(let id): return entry.subcategoryID == id
            case .unsubcategorized(let id): return TimeRiver.category(for: entry, in: categories)?.id == id && entry.subcategoryID == nil
            case .goal(let id): return TimeRiver.goal(for: entry, in: goals)?.id == id
            case .unlinked: return TimeRiver.goal(for: entry, in: goals) == nil
            }
        }.sorted { $0.startedAt > $1.startedAt }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("已记录 \(durationLabel(TimeMath.total(matching, in: interval)))")
                    .font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                    .padding(.bottom, 7)
                if matching.isEmpty { Text("此范围没有匹配记录").foregroundStyle(TimeRiverTheme.inkSoft) }
                ForEach(matching, id: \.id) { entry in
                    Button { editingEntry = entry } label: {
                        RecordRow(entry: entry, interval: interval, category: TimeRiver.category(for: entry, in: categories),
                            subcategory: children.first { $0.id == entry.subcategoryID }, goal: TimeRiver.goal(for: entry, in: goals))
                    }
                    .buttonStyle(RiverPressStyle())
                }
            }
            .padding(20)
        }
        .background(TimeRiverTheme.page)
        .navigationTitle(title)
        .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
    }
}

private func percentText(_ number: Double) -> String { String(format: "%.1f%%", number) }
