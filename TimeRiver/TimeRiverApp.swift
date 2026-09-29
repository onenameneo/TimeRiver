import SwiftData
import SwiftUI

@main
struct TimeRiverApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(for: [TimeEntry.self, Goal.self, ActivityCategory.self, ActivitySubcategory.self])
    }
}

enum AppTab: Hashable { case timeline, goals, insights }

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var categories: [ActivityCategory]
    @Query private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    @State private var selection: AppTab = .timeline

    var body: some View {
        TabView(selection: $selection) {
            TimelineHomeView().tabItem { Label("时间流", systemImage: "drop.fill") }.tag(AppTab.timeline)
            GoalsView().tabItem { Label("目标", systemImage: "flag") }.tag(AppTab.goals)
            InsightsView().tabItem { Label("回顾", systemImage: "chart.bar.xaxis") }.tag(AppTab.insights)
        }
        .tint(TimeRiverTheme.mint)
        .background { AuroraBackground() }
        .task { prepareData() }
    }

    private func prepareData() {
        if categories.isEmpty {
            for (index, item) in defaultCategories.enumerated() {
                modelContext.insert(ActivityCategory(
                    id: item.id, title: item.kind.label, symbol: item.kind.symbol,
                    color: item.kind.color, legacyKey: item.kind.rawValue, sortOrder: index
                ))
                for child in item.children {
                    modelContext.insert(ActivitySubcategory(categoryID: item.id, title: child))
                }
            }
        }
        for entry in entries {
            if entry.categoryID == nil,
               let item = defaultCategories.first(where: { $0.kind.rawValue == entry.kindRawValue }) {
                entry.categoryID = item.id
            }
            if entry.goalID == nil, let title = entry.goalTitle,
               let goal = goals.first(where: { $0.title == title }) {
                entry.goalID = goal.id
            }
        }
        try? modelContext.save()
    }
}

struct TimelineHomeView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \TimeEntry.startedAt, order: .reverse) private var entries: [TimeEntry]
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @Query private var goals: [Goal]
    @State private var selectedDate = Date.now
    @State private var showingTimer = false
    @State private var showingManual = false
    @State private var editingEntry: TimeEntry?
    @State private var scrollOffset: CGFloat = 0

    private var selectedDay: DateInterval { TimeMath.day(selectedDate) }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }
    private var dayEntries: [TimeEntry] {
        entries.filter { TimeMath.seconds($0, in: selectedDay) > 0 }.sorted { $0.startedAt > $1.startedAt }
    }
    private var activeEntry: TimeEntry? { entries.first { $0.isActive } }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                TimelineView(.periodic(from: .now, by: 30)) { clock in
                    let motion = reduceMotion ? 0 : min(scrollOffset / 300, 1)
                    RiverSceneView(progress: waterProgress(entries: entries, day: selectedDay, now: clock.date, isToday: isToday))
                        .frame(height: 325)
                        .scaleEffect(1 - motion * 0.45)
                        .rotation3DEffect(.degrees(Double(motion) * 30), axis: (x: 0.22, y: 1, z: 0), perspective: 0.55)
                        .rotationEffect(.degrees(Double(motion) * -5))
                        .opacity(1 - min(scrollOffset / 450, 1) * 0.67)
                        .offset(y: 48 - motion * 95)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        GeometryReader { proxy in
                            Color.clear.preference(key: TimelineScrollOffsetKey.self,
                                value: proxy.frame(in: .named("timelineScroll")).minY)
                        }
                        .frame(height: 0)
                        HStack {
                            Text(isToday ? "今天" : selectedDate.formatted(.dateTime.month().day()))
                                .font(.title2.bold()).foregroundStyle(TimeRiverTheme.ink)
                            Spacer()
                            NavigationLink {
                                CategoryManagerView()
                            } label: {
                                Image(systemName: "square.grid.2x2")
                                    .font(.body.weight(.medium))
                                    .frame(width: 42, height: 42)
                                    .background(.white.opacity(0.7), in: Circle())
                            }
                            .accessibilityLabel("管理分类")
                        }
                        Color.clear.frame(height: 295).accessibilityHidden(true)
                        if isToday, let activeEntry {
                            TimelineView(.periodic(from: .now, by: 1)) { clock in
                                HStack {
                                    Circle().fill(TimeRiverTheme.mint).frame(width: 7, height: 7)
                                    Text("\(category(for: activeEntry, in: categories)?.title ?? activeEntry.title) · \(activeEntry.startedAt.formatted(date: .omitted, time: .shortened)) 开始")
                                    Spacer()
                                    Text(durationLabel(activeEntry.duration(at: clock.date)))
                                        .monospacedDigit()
                                }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(TimeRiverTheme.ink)
                                .accessibilityLabel("正在记录 \(activeEntry.title)，\(durationLabel(activeEntry.duration(at: clock.date)))")
                                .padding(.horizontal, 5)
                                .padding(.bottom, 10)
                            }
                        }
                        if isToday { recordButton.padding(.bottom, 22) }
                        daySelector
                        HStack {
                            Text("记录").font(.headline).foregroundStyle(TimeRiverTheme.ink)
                            Spacer()
                            Text(durationLabel(TimeMath.total(entries, in: selectedDay)))
                                .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                            Button("补记", systemImage: "plus") { showingManual = true }
                                .font(.subheadline.weight(.semibold))
                                .padding(.leading, 9)
                        }
                        .padding(.top, 23)
                        .padding(.bottom, 12)
                        if dayEntries.isEmpty {
                            Text("这一天还没有记录")
                                .font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                                .frame(maxWidth: .infinity).padding(.vertical, 26)
                        } else {
                            LazyVStack(spacing: 9) {
                                ForEach(dayEntries, id: \.id) { entry in
                                    Button { editingEntry = entry } label: {
                                        RecordRow(entry: entry, interval: selectedDay,
                                            category: category(for: entry, in: categories),
                                            subcategory: subcategories.first { $0.id == entry.subcategoryID },
                                            goal: goal(for: entry, in: goals))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.top, 18).padding(.bottom, 110)
                }
                .coordinateSpace(name: "timelineScroll")
                .onPreferenceChange(TimelineScrollOffsetKey.self) { scrollOffset = max(0, -$0) }
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingTimer) { TimerStartSheet() }
            .sheet(isPresented: $showingManual) { EntryFormView(suggestedDate: selectedDate) }
            .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
        }
    }

    private var recordButton: some View {
        Button {
            if let activeEntry {
                activeEntry.endedAt = .now
                try? modelContext.save()
            } else {
                showingTimer = true
            }
        } label: {
            HStack {
                Image(systemName: activeEntry == nil ? "play.fill" : "stop.fill")
                Text(activeEntry == nil ? "开始记录" : "停止记录")
                Spacer()
                Image(systemName: activeEntry == nil ? "arrow.up.right" : "checkmark")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 20).frame(height: 54)
            .background(TimeRiverTheme.mint, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var daySelector: some View {
        HStack(spacing: 16) {
            Button { selectedDate = TimePeriod.day.moved(selectedDate, by: -1) } label: {
                Image(systemName: "chevron.left").frame(width: 30, height: 30)
            }
            Spacer()
            DatePicker("日期", selection: $selectedDate, in: ...Date.now, displayedComponents: .date)
                .labelsHidden()
                .datePickerStyle(.compact)
            Spacer()
            Button { selectedDate = TimePeriod.day.moved(selectedDate, by: 1) } label: {
                Image(systemName: "chevron.right").frame(width: 30, height: 30)
            }
            .disabled(Calendar.current.isDateInToday(selectedDate))
            if !isToday { Button("今天") { selectedDate = .now }.font(.caption.weight(.semibold)) }
        }
        .buttonStyle(.plain)
        .foregroundStyle(TimeRiverTheme.mintDeep)
    }
}

private struct TimelineScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
