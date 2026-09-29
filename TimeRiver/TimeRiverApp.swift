import SwiftData
import SwiftUI

@main
struct TimeRiverApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(for: [TimeEntry.self, Goal.self, ActivityCategory.self, ActivitySubcategory.self],
                inMemory: previewMode)
    }
}

private var previewMode: Bool {
    #if DEBUG
    ProcessInfo.processInfo.arguments.contains("--preview-data")
    #else
    false
    #endif
}

enum AppTab: Hashable { case timeline, goals, insights, recordAction }

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var categories: [ActivityCategory]
    @Query private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    @State private var selection: AppTab = .timeline
    @State private var recordMenuPresented = false
    @State private var saved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var activeEntry: TimeEntry? { entries.first { $0.isActive } }

    private func setRecordMenu(_ expanded: Bool) {
        recordMenuPresented = expanded
    }

    private func performRecordAction() {
        if let activeEntry {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.25)) {
                activeEntry.endedAt = .now
                try? modelContext.save()
                saved.toggle()
            }
        } else { setRecordMenu(true) }
    }

    var body: some View {
        Group {
            if #available(iOS 27, *) {
                RiverProminentTabs(selection: $selection,
                    isPresented: $recordMenuPresented,
                    isRecording: activeEntry != nil,
                    onRecord: performRecordAction,
                    onStarted: {
                        setRecordMenu(false)
                        saved.toggle()
                    })
            } else {
                TabView(selection: $selection) {
                    TimelineHomeView(recordMenuPresented: recordMenuPresented).tabItem { Label("时间流", systemImage: "drop.fill") }.tag(AppTab.timeline)
                    GoalsView().tabItem { Label("目标", systemImage: "flag") }.tag(AppTab.goals)
                    InsightsView().tabItem { Label("回顾", systemImage: "chart.bar.xaxis") }.tag(AppTab.insights)
                }
                .modifier(RiverBottomAccessory(isEnabled: selection == .timeline,
                    accessory: RiverRecordAccessory(
                        activeEntry: activeEntry,
                        categoryTitle: activeEntry.flatMap { category(for: $0, in: categories)?.title },
                        isPresented: $recordMenuPresented,
                        onRecord: performRecordAction,
                        onStarted: {
                            setRecordMenu(false)
                            saved.toggle()
                        })))
            }
        }
        .sensoryFeedback(.success, trigger: saved)
        .sensoryFeedback(.selection, trigger: recordMenuPresented)
        .sensoryFeedback(.selection, trigger: selection)
        .onChange(of: selection) { _, newValue in
            if newValue != .timeline && recordMenuPresented { setRecordMenu(false) }
        }
        .tint(TimeRiverTheme.mint)
        .environment(\.locale, Locale(identifier: "zh_CN"))
        .background { AuroraBackground() }
        .task {
            prepareData()
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--qa-native-tabs") {
                try? await Task.sleep(for: .seconds(3))
                withAnimation(.smooth(duration: 0.55)) { selection = .goals }
                try? await Task.sleep(for: .seconds(3))
                withAnimation(.smooth(duration: 0.55)) { selection = .timeline }
            }
            if ProcessInfo.processInfo.arguments.contains("--qa-record-menu") {
                try? await Task.sleep(for: .seconds(3))
                setRecordMenu(true)
                try? await Task.sleep(for: .seconds(3))
                setRecordMenu(false)
            }
            #endif
        }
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
        #if DEBUG
        if previewMode && entries.isEmpty {
            let goal = Goal(title: "读完一本喜欢的书", subtitle: "为好奇心留一点时间", color: .mint)
            modelContext.insert(goal)
            let end = Date.now.addingTimeInterval(-600)
            for (index, minutes) in [40.0, 55, 30, 80, 45, 25].enumerated() {
                let item = defaultCategories[index]
                let finish = end.addingTimeInterval(-Double(index) * 5400)
                modelContext.insert(TimeEntry(title: item.kind.label, kind: item.kind,
                    startedAt: finish.addingTimeInterval(-minutes * 60), endedAt: finish,
                    categoryID: item.id, goalID: index == 1 ? goal.id : nil))
            }
        }
        #endif
        try? modelContext.save()
    }
}

/// A prominent tab supplies the system's detached trailing circle. Its selection
/// is routed to a command, so presenting/dismissing the popover keeps the page.
@available(iOS 27, *)
private struct RiverProminentTabs: View {
    @Binding var selection: AppTab
    @Binding var isPresented: Bool
    let isRecording: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var navigationSelection: Binding<AppTab> {
        Binding(get: { selection }, set: { destination in
            if destination == .recordAction {
                onRecord()
            } else {
                isPresented = false
                // 放慢页签切换事务：系统玻璃选中层和 prominent 圆钮的
                // 融合／分离动画会跟随该曲线；新页面的入场动效
                // (riverPageEnter) 也跟随同一事务，避免指示器在滑、
                // 页面却瞬时替换的割裂感。
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.55)) {
                    selection = destination
                }
            }
        })
    }

    var body: some View {
        TabView(selection: navigationSelection) {
            Tab("时间流", systemImage: "drop.fill", value: AppTab.timeline) {
                TimelineHomeView(recordMenuPresented: isPresented)
                    // iOS 27 上挂在 Tab 自身的 popover 无法呈现；改为锚定到
                    // 时间流内容底部靠右（开始圆钮位置），弹出、形变、点击
                    // 外部关闭仍全部由系统 popover 完成。
                    .popover(isPresented: $isPresented,
                        attachmentAnchor: .point(UnitPoint(x: 0.87, y: 0.985)),
                        arrowEdge: .bottom) {
                        TimerStartMenu(onClose: { isPresented = false },
                            onStarted: onStarted, maximumHeight: 570)
                            .frame(width: 320)
                            .presentationCompactAdaptation(.popover)
                    }
                    .riverPageEnter()
            }
            Tab("目标", systemImage: "flag", value: AppTab.goals) {
                GoalsView().riverPageEnter()
            }
            Tab("回顾", systemImage: "chart.bar.xaxis", value: AppTab.insights) {
                InsightsView().riverPageEnter()
            }
            if selection == .timeline {
                Tab(isRecording ? "结束并保存" : "开始记录",
                    systemImage: isRecording ? "stop.fill" : "play.fill",
                    value: AppTab.recordAction, role: .prominent) {
                    EmptyView()
                }
            }
        }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("--qa-record-action") {
                try? await Task.sleep(for: .seconds(3))
                navigationSelection.wrappedValue = .recordAction
                try? await Task.sleep(for: .seconds(3))
                isPresented = false
                try? await Task.sleep(for: .seconds(1))
                navigationSelection.wrappedValue = .recordAction
            }
        }
        #endif
    }
}

/// The system owns the tab bar and its interactive Liquid Glass selection.
/// Recording is an action, so it belongs in an accessory rather than a fake tab.
private struct RiverBottomAccessory<Accessory: View>: ViewModifier {
    let isEnabled: Bool
    let accessory: Accessory

    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: isEnabled) { accessory }
        } else if #available(iOS 26, *) {
            content.tabViewBottomAccessory {
                if isEnabled { accessory }
            }
        } else {
            content.safeAreaInset(edge: .bottom, spacing: 0) {
                if isEnabled {
                    accessory.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                        .padding(.horizontal, 20).padding(.bottom, 8)
                }
            }
        }
    }
}

private struct RiverRecordAccessory: View {
    let activeEntry: TimeEntry?
    let categoryTitle: String?
    @Binding var isPresented: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let activeEntry {
                TimelineView(.periodic(from: .now, by: 1)) { clock in
                    HStack(spacing: 8) {
                        Circle().fill(TimeRiverTheme.mint).frame(width: 6, height: 6)
                        Text(categoryTitle ?? activeEntry.title).lineLimit(1)
                        Text(timerDuration(activeEntry.duration(at: clock.date))).monospacedDigit()
                    }
                    .accessibilityLabel("正在记录，\(activeEntry.title)，\(durationLabel(activeEntry.duration(at: clock.date)))")
                }
            } else {
                Text("开始记录").fontWeight(.medium)
            }
            Spacer(minLength: 0)
            RiverRecordControl(isRecording: activeEntry != nil,
                isPresented: $isPresented, onRecord: onRecord, onStarted: onStarted)
        }
        .font(.subheadline)
        .foregroundStyle(TimeRiverTheme.ink)
        .padding(.horizontal, 16).padding(.vertical, 6)
    }
}

private struct RiverRecordControl: View {
    let isRecording: Bool
    @Binding var isPresented: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void

    var body: some View {
        Button(action: onRecord) {
            Label(isRecording ? "结束并保存" : "开始记录",
                systemImage: isRecording ? "stop.fill" : "play.fill")
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(minWidth: 28, minHeight: 28)
        }
        .modifier(RiverRecordButtonStyle())
        .accessibilityHint(isRecording ? "保存当前正在计时的记录" : "展开活动分类菜单")
        // Anchor the native presentation to the real button. The system supplies
        // the glass surface, morph, dismissal and accessibility focus handling.
        .popover(isPresented: $isPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .bottom) {
            TimerStartMenu(onClose: { isPresented = false }, onStarted: onStarted,
                maximumHeight: 570)
                .frame(width: 320)
                .presentationCompactAdaptation(.popover)
        }
    }
}

private struct RiverRecordButtonStyle: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .controlSize(.large)
        } else {
            content.buttonStyle(.bordered)
                .buttonBorderShape(.circle)
                .controlSize(.large)
        }
    }
}

struct TimelineHomeView: View {
    var recordMenuPresented = false
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \TimeEntry.startedAt, order: .reverse) private var entries: [TimeEntry]
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @Query private var goals: [Goal]
    @State private var selectedDate = Date.now
    @State private var showingManual = false
    @State private var editingEntry: TimeEntry?
    @State private var scrollOffset: CGFloat = 0
    @State private var visible = false
    @Environment(\.scenePhase) private var scenePhase

    private var motion: CGFloat { reduceMotion ? 0 : min(max(scrollOffset / 310, 0), 1) }

    private var selectedDay: DateInterval { TimeMath.day(selectedDate) }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }
    private var dayEntries: [TimeEntry] {
        entries.filter { TimeMath.seconds($0, in: selectedDay) > 0 }.sorted { $0.startedAt > $1.startedAt }
    }
    private var activeEntry: TimeEntry? { entries.first { $0.isActive } }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ZStack(alignment: .top) {
                    AuroraBackground()
                    TimelineView(.periodic(from: .now, by: 30)) { clock in
                        RiverSceneView(progress: waterProgress(entries: entries, day: selectedDay, now: clock.date, isToday: isToday),
                            scrollProgress: Double(motion), active: visible && scenePhase == .active && scrollOffset < 540 && !recordMenuPresented && !showingManual && editingEntry == nil,
                            reducedMotion: reduceMotion)
                            .frame(height: 310)
                            .scaleEffect(1 - motion * 0.38)
                            .opacity(1 - motion * 0.55)
                            .offset(y: 88 - motion * 118)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                    ScrollView {
                            VStack(spacing: 0) {
                                header.padding(.horizontal, 24).padding(.top, 16)
                                Color.clear.frame(height: 276).accessibilityHidden(true)
                                recordPanel
                                    .frame(minHeight: max(360, geometry.size.height - 170), alignment: .top)
                                    .padding(20)
                                    .background {
                                        RoundedRectangle(cornerRadius: 32, style: .continuous)
                                            .fill(TimeRiverTheme.surface.opacity(0.96))
                                            .shadow(color: .black.opacity(0.035), radius: 20, y: -6)
                                    }
                                    .padding(.horizontal, 10)
                                    .id("records")
                            }
                            .background {
                                GeometryReader { proxy in
                                    Color.clear.preference(key: TimelineScrollOffsetKey.self,
                                        value: proxy.frame(in: .named("timelineScroll")).minY)
                                }
                            }
                            .padding(.bottom, activeEntry == nil ? 100 : 144)
                        }
                        .coordinateSpace(name: "timelineScroll")
                        .modifier(RiverScrollObserver(offset: $scrollOffset))
                        .scrollIndicators(.hidden)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                visible = true
            }
            .onDisappear { visible = false }
            .sheet(isPresented: $showingManual) { EntryFormView(suggestedDate: selectedDate) }
            .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(isToday ? "今天" : selectedDate.formatted(.dateTime.month().day()))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(TimeRiverTheme.ink)
                Text(selectedDate.formatted(.dateTime.month().day().weekday(.wide).locale(Locale(identifier: "zh_CN"))))
                    .font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
            }
            Spacer()
            NavigationLink { CategoryManagerView() } label: {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 18, weight: .medium))
                    .frame(width: 46, height: 46)
                    .background(TimeRiverTheme.surface.opacity(0.8), in: Circle())
            }.accessibilityLabel("管理分类")
        }
    }

    private var recordPanel: some View {
        VStack(alignment: .leading, spacing: 18) {
            Capsule().fill(TimeRiverTheme.inkSoft.opacity(0.20))
                .frame(width: 30, height: 4).frame(maxWidth: .infinity).accessibilityHidden(true)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("已记录").font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                    Text(durationLabel(TimeMath.total(entries, in: selectedDay)))
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .foregroundStyle(TimeRiverTheme.ink).contentTransition(.numericText())
                }
                Spacer()
                Button { showingManual = true } label: {
                    Label("补记", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(TimeRiverTheme.mintDeep)
                        .padding(.horizontal, 16).frame(minHeight: 44)
                        .background(TimeRiverTheme.inset, in: Capsule())
                }.buttonStyle(RiverPressStyle())
            }
            daySelector
            if dayEntries.isEmpty {
                RiverEmptyState(symbol: "leaf", title: "留下一点时间", subtitle: isToday ? "开始记录，或补记已经做过的事" : "这一天还没有记录，可以补记")
            } else {
                LazyVStack(spacing: 2) {
                    ForEach(dayEntries, id: \.id) { entry in
                        Button { editingEntry = entry } label: {
                            RecordRow(entry: entry, interval: selectedDay,
                                category: category(for: entry, in: categories),
                                subcategory: subcategories.first { $0.id == entry.subcategoryID },
                                goal: goal(for: entry, in: goals))
                        }.buttonStyle(RiverPressStyle())
                        if entry.id != dayEntries.last?.id {
                            Divider().overlay(TimeRiverTheme.inset).padding(.leading, 66)
                        }
                    }
                }
            }
        }
    }

    private var daySelector: some View {
        HStack(spacing: 0) {
            Button { moveDay(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }.accessibilityLabel("前一天")
            Spacer(minLength: 4)
            DatePicker("记录日期", selection: $selectedDate, in: ...Date.now, displayedComponents: .date)
                .labelsHidden().datePickerStyle(.compact)
            Spacer(minLength: 4)
            if !isToday {
                Button("今天") { selectedDate = .now }.font(.caption.weight(.semibold)).frame(minWidth: 44, minHeight: 44)
            }
            Button { moveDay(1) } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }.disabled(isToday).accessibilityLabel("后一天")
        }
        .font(.system(size: 13, weight: .semibold))
        .background(TimeRiverTheme.page, in: RoundedRectangle(cornerRadius: 16))
    }

    private func moveDay(_ direction: Int) {
        selectedDate = TimePeriod.day.moved(selectedDate, by: direction)
    }
}

private struct TimelineScrollOffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

private struct RiverScrollObserver: ViewModifier {
    @Binding var offset: CGFloat
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.onScrollGeometryChange(for: CGFloat.self) { geometry in
                max(0, geometry.contentOffset.y + geometry.contentInsets.top)
            } action: { _, value in offset = value }
        } else {
            content.onPreferenceChange(TimelineScrollOffsetKey.self) { offset = max(0, -$0) }
        }
    }
}
