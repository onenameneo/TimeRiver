import SwiftData
import SwiftUI

struct InsightsView: View {
    @Query private var entries: [TimeEntry]
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @State private var period: TimePeriod = .day
    @State private var anchor = Date.now
    @State private var contentWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            ScrollView {
                let width = min(RiverLayout.maximumWidth, max(0, contentWidth - 40))
                let expanded = RiverLayout.usesColumns(sizeClass: sizeClass, dynamicType: dynamicTypeSize)
                VStack(alignment: .leading, spacing: 20) {
                    Text("复盘")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(TimeRiverTheme.ink)
                    ReflectionPeriodPicker(period: $period, anchor: $anchor)
                        .frame(maxWidth: expanded ? 420 : .infinity)
                    RiverColumns(expanded: expanded, leadingFraction: 0.52, width: width) {
                        ReflectionDistribution(entries: entries, categories: categories,
                            period: period, anchor: anchor)
                    } trailing: {
                        ReflectionCompanionSections(entries: entries, categories: categories,
                            goals: goals, period: period, anchor: anchor)
                    }
                }
                .frame(maxWidth: RiverLayout.maximumWidth, alignment: .leading)
                .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 40)
                .frame(maxWidth: .infinity, alignment: .top)

            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background { AuroraBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .task {
                #if DEBUG
                guard previewMode else { return }
                let arguments = ProcessInfo.processInfo.arguments
                if arguments.contains("--qa-reflection-week") { period = .week }
                if arguments.contains("--qa-reflection-month") { period = .month }
                if arguments.contains("--qa-reflection-empty") { anchor = period.moved(anchor, by: -1) }
                if arguments.contains("--qa-reflection-note") {
                    // Let the new period's layout settle before scrolling to its editor.
                    try? await Task.sleep(for: .milliseconds(200))
                    proxy.scrollTo(period.reflectionKey(for: anchor), anchor: .top)
                }
                #endif
            }
            }
        }
    }
}

private struct ReflectionCompanionSections: View {
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let goals: [Goal]
    let period: TimePeriod
    let anchor: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            ReflectionNoteEditor(periodKey: period.reflectionKey(for: anchor))
                .id(period.reflectionKey(for: anchor))
            if period != .day || !goals.isEmpty {
                ReflectionMoreStatistics(entries: entries, categories: categories,
                    goals: goals, period: period, interval: period.interval(containing: anchor), anchor: anchor)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ReflectionPeriodPicker: View {
    @Binding var period: TimePeriod
    @Binding var anchor: Date

    var body: some View {
        VStack(spacing: 6) {
            Picker("范围", selection: $period) {
                ForEach(TimePeriod.allCases) { item in Text(item.rawValue).tag(item) }
            }
            .pickerStyle(.segmented)
            HStack(spacing: 4) {
                Button { anchor = period.moved(anchor, by: -1) } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }.accessibilityLabel("上一个周期")
                Spacer(minLength: 0)
                Text(period.label(for: anchor))
                    .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                    .foregroundStyle(TimeRiverTheme.ink)
                Spacer(minLength: 0)
                Button { anchor = period.moved(anchor, by: 1) } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .accessibilityLabel("下一个周期")
                .disabled(period.interval(containing: anchor).start >= period.interval(containing: .now).start)
                if period.interval(containing: anchor).start != period.interval(containing: .now).start {
                    Button("当前") { anchor = .now }.font(.caption.weight(.semibold))
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .buttonStyle(RiverPressStyle()).foregroundStyle(TimeRiverTheme.mintDeep)
        }
    }
}

private struct ReflectionSlice: Identifiable {
    let category: ActivityCategory?
    let seconds: TimeInterval
    let start: Double
    let end: Double
    var id: String { category?.id.uuidString ?? "unclassified" }
    var title: String { category?.title ?? "其他记录" }
    var color: Color { category?.color.chartColor ?? TimeRiverTheme.inkSoft }
}

private struct ReflectionDistribution: View {
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let period: TimePeriod
    let anchor: Date
    private var interval: DateInterval { period.interval(containing: anchor) }
    private var denominator: TimeInterval { period.denominator(for: anchor) }
    private var total: TimeInterval { TimeMath.total(entries, in: interval) }
    private var slices: [ReflectionSlice] {
        var amounts: [UUID: TimeInterval] = [:]
        var other: TimeInterval = 0
        for entry in entries {
            let seconds = TimeMath.seconds(entry, in: interval)
            if let category = TimeRiver.category(for: entry, in: categories) {
                amounts[category.id, default: 0] += seconds
            } else { other += seconds }
        }
        let ranked = categories.filter { amounts[$0.id, default: 0] > 0 }.sorted {
            let lhs = amounts[$0.id, default: 0], rhs = amounts[$1.id, default: 0]
            return lhs == rhs ? $0.id.uuidString < $1.id.uuidString : lhs > rhs
        }
        var cursor = 0.0
        var result: [ReflectionSlice] = []
        for category in ranked {
            let seconds = amounts[category.id, default: 0]
            let end = min(1, cursor + seconds / denominator)
            result.append(ReflectionSlice(category: category, seconds: seconds, start: cursor, end: end))
            cursor = end
        }
        if other > 0 {
            result.append(ReflectionSlice(category: nil, seconds: other, start: cursor,
                end: min(1, cursor + other / denominator)))
        }
        return result
    }

    var body: some View {
        let distribution = slices
        VStack(alignment: .leading, spacing: 12) {
            Text("时间分布").font(.headline).foregroundStyle(TimeRiverTheme.ink)
            ReflectionRing(slices: distribution, total: total, denominator: denominator,
                periodName: period == .day ? "全天" : "完整周期")
                .frame(maxWidth: .infinity).padding(.vertical, 12)
            if distribution.isEmpty {
                Text("还没有已结束的记录，也可以先写下此刻的想法。")
                    .font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center)
                    .padding(.bottom, 8)
            }
            VStack(spacing: 0) {
                ForEach(distribution) { slice in
                    NavigationLink {
                        if let category = slice.category {
                            CategoryDetailView(category: category, interval: interval, period: period, anchor: anchor)
                        } else {
                            PeriodRecordListView(title: "其他记录", interval: interval, filter: .unclassified)
                        }
                    } label: {
                        ReflectionCategoryRow(slice: slice, denominator: denominator)
                    }
                    .buttonStyle(RiverPressStyle())
                    if slice.id != distribution.last?.id { Divider().overlay(TimeRiverTheme.border.opacity(0.4)) }
                }
            }
            if let active = entries.first(where: {
                $0.isActive && $0.startedAt < interval.end && Date.now > interval.start
            }) {
                Text("\(TimeRiver.category(for: active, in: categories)?.title ?? active.title)正在计时，停止后计入统计")
                    .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
            }
            Text(total > denominator
                 ? "累计记录超过完整周期，环形图最多显示一圈；请查看明细中的重叠记录。"
                 : "仅统计已结束记录。灰色部分可能包含未记录、正在计时及未来时段。")
                .font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 24))
    }
}

private struct ReflectionRing: View {
    let slices: [ReflectionSlice]
    let total: TimeInterval
    let denominator: TimeInterval
    let periodName: String
    @ScaledMetric(relativeTo: .title2) private var diameter: CGFloat = 192

    var body: some View {
        ZStack {
            Circle().stroke(TimeRiverTheme.inset, lineWidth: 16)
            ForEach(slices) { slice in
                Circle().trim(from: slice.start, to: slice.end)
                    .stroke(slice.color, style: StrokeStyle(lineWidth: 16, lineCap: .butt))
                    .rotationEffect(.degrees(-90))
            }
            VStack(spacing: 8) {
                Text("已记录").font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                Text(durationLabel(total))
                    .font(.system(.title2, design: .rounded, weight: .semibold))
                    .foregroundStyle(TimeRiverTheme.ink)
                    .multilineTextAlignment(.center)
                Text("占\(periodName) \(percentText(total / denominator * 100))")
                    .font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .padding(28)
        }
        .frame(width: min(diameter, 270), height: min(diameter, 270))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("已记录 \(durationLabel(total))，占\(periodName) \(percentText(total / denominator * 100))，各分类详见下方列表")
    }
}

private struct ReflectionCategoryRow: View {
    let slice: ReflectionSlice
    let denominator: TimeInterval
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(slice.color).frame(width: 8, height: 8).accessibilityHidden(true)
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(slice.title).font(.subheadline.weight(.medium))
                    Text("\(durationLabel(slice.seconds)) · \(percentText(slice.seconds / denominator * 100))")
                        .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                }
                Spacer(minLength: 0)
            } else {
                Text(slice.title).font(.subheadline.weight(.medium))
                Spacer(minLength: 6)
                Text(durationLabel(slice.seconds)).font(.subheadline).monospacedDigit()
                Text(percentText(slice.seconds / denominator * 100))
                    .font(.caption).monospacedDigit().foregroundStyle(TimeRiverTheme.inkSoft)
                    .frame(minWidth: 46, alignment: .trailing)
            }
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
        }
        .foregroundStyle(TimeRiverTheme.ink)
        .padding(.vertical, 12).frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

private struct ReflectionNoteEditor: View {
    let periodKey: String
    @Environment(\.modelContext) private var context
    @State private var text = ""
    @State private var loaded = false
    @State private var saveFailed = false
    @State private var loadFailed = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("随手复盘").font(.headline).foregroundStyle(TimeRiverTheme.ink)
                Spacer()
                if isFocused {
                    Button("完成") { isFocused = false }
                        .font(.subheadline).foregroundStyle(TimeRiverTheme.mintDeep)
                        .frame(minHeight: 44)
                } else if loaded && !saveFailed && !text.isEmpty {
                    Text("已保存").font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                }
            }
            TextField("随手复盘", text: Binding(
                get: { text },
                set: { value in text = value; save() }
            ), prompt: Text("有什么发现？下次想怎么安排？").foregroundStyle(TimeRiverTheme.inkSoft), axis: .vertical)
            .lineLimit(4...12)
            .font(.body).foregroundStyle(TimeRiverTheme.ink)
            .tint(TimeRiverTheme.mintDeep)
            .focused($isFocused)
            .disabled(!loaded)
            .accessibilityLabel("随手复盘笔记")
            .accessibilityIdentifier("reflection-note")
            if loadFailed || saveFailed {
                HStack {
                    Text(loadFailed ? "暂时无法读取笔记" : "尚未保存，请重试")
                        .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                    Button("重试") { if loadFailed { load() } else { save() } }
                        .font(.caption.weight(.semibold)).foregroundStyle(TimeRiverTheme.mintDeep)
                        .frame(minHeight: 44)
                }
            }
        }
        .padding(20)
        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .onAppear { if !loaded { load() } }
        #if DEBUG
        .task {
            guard previewMode, ProcessInfo.processInfo.arguments.contains("--qa-layout-resize") else { return }
            if !loaded { load() }
            text = "窗口缩放后，仍保留这段复盘笔记。"
            save()
            do {
                try await Task.sleep(for: .seconds(21))
                let savedText = try ReflectionNote.find(key: periodKey, in: context)?.text
                let preserved = text == "窗口缩放后，仍保留这段复盘笔记。" && savedText == text
                try "noteStatePreserved=\(preserved)".write(
                    toFile: NSTemporaryDirectory() + "river-note-layout.txt", atomically: true, encoding: .utf8)
            } catch { }
        }
        #endif
    }

    private func load() {
        do {
            text = try ReflectionNote.find(key: periodKey, in: context)?.text ?? ""
            loaded = true
            loadFailed = false
        } catch { loadFailed = true }
    }

    private func save() {
        do {
            try ReflectionNote.write(text, key: periodKey, in: context)
            saveFailed = false
        } catch { saveFailed = true }
    }
}

private struct ReflectionMoreStatistics: View {
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let goals: [Goal]
    let period: TimePeriod
    let interval: DateInterval
    let anchor: Date
    @State private var trendCategoryID: UUID?

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 20) {
                if period != .day { trend }
                if !goals.isEmpty { goalBreakdown }
            }.padding(.top, 16)
        } label: {
            Text("更多统计").font(.subheadline.weight(.medium)).foregroundStyle(TimeRiverTheme.ink)
                .frame(minHeight: 44)
        }
        .tint(TimeRiverTheme.mintDeep)
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 20))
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
                                    .fill(values[index] > 0 ? TimeRiverTheme.mint : TimeRiverTheme.inset)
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
            .padding(20).riverReadableWidth()
        }
        .background(TimeRiverTheme.page)
        .navigationTitle(category.title)
        .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
    }
}

enum RecordFilter {
    case all, unclassified, category(UUID), subcategory(UUID), unsubcategorized(UUID), goal(UUID), unlinked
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
            case .unclassified: return TimeRiver.category(for: entry, in: categories) == nil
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
            .padding(20).riverReadableWidth()
        }
        .background(TimeRiverTheme.page)
        .navigationTitle(title)
        .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
    }
}

private func percentText(_ number: Double) -> String { String(format: "%.1f%%", number) }
