import AppIntents
import SwiftData
import SwiftUI
import UIKit

@main
struct TimeRiverApp: App {
    var body: some Scene {
        WindowGroup { RootView() }
            .modelContainer(TimeRiverStore.shared)
    }
}

/// 结束正在计时的记录，供灵动岛／锁屏上的 App Intent 调用。
@MainActor
func stopActiveEntry() async throws {
    let context = TimeRiverStore.shared.mainContext
    let descriptor = FetchDescriptor<TimeEntry>(predicate: #Predicate { $0.endedAt == nil })
    if let entry = try context.fetch(descriptor).first {
        entry.endedAt = .now
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
    await TimeActivityController.endAll()
}

enum AppTab: Hashable { case timeline, goals, insights, recordAction }

struct RootView: View {
    @AppStorage("riverAppearance") private var appearance = RiverAppearance.system
    @Environment(\.modelContext) private var modelContext
    @Query private var categories: [ActivityCategory]
    @Query private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    @State private var selection: AppTab = .timeline
    #if DEBUG
    @State private var previewWidth: CGFloat?
    @State private var previewHeight: CGFloat?
    @State private var previewSizeClass: UserInterfaceSizeClass?
    @State private var previewLeadingInset: CGFloat = 0
    @State private var previewTrailingInset: CGFloat = 0
    #endif
    @State private var recordMenuPresented = false
    @State private var recordDraft = TimerStartDraft()
    @State private var saved = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var activeEntry: TimeEntry? { entries.first { $0.isActive } }

    /// 实时活动只跟随「当前是否有进行中的记录」这一个状态。
    /// 开始、停止、编辑结束以及重装后重启都会收敛到同一条路径，
    /// 不必在每个按钮里单独埋点。
    private func syncLiveActivity() {
        TimeActivityController.sync(activeEntry: activeEntry,
            category: activeEntry.flatMap { category(for: $0, in: categories) },
            goal: activeEntry.flatMap { goal(for: $0, in: goals) })
    }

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
                    TimelineHomeView(recordMenuPresented: $recordMenuPresented,
                        isRecording: activeEntry != nil, onRecord: performRecordAction,
                        onStarted: { setRecordMenu(false); saved.toggle() }).tabItem { Label("时间流", systemImage: "drop.fill") }.tag(AppTab.timeline)
                    GoalsView().tabItem { Label("目标", systemImage: "flag") }.tag(AppTab.goals)
                    InsightsView().tabItem { Label("复盘", systemImage: "chart.pie") }.tag(AppTab.insights)
                }
                .modifier(RiverAdaptiveTabs())
                .modifier(RiverBottomAccessory(isEnabled: selection == .timeline && sizeClass != .regular,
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
        #if DEBUG
        .frame(maxWidth: previewWidth ?? .infinity, maxHeight: previewHeight ?? .infinity)
        .frame(maxWidth: .infinity)
        .environment(\.horizontalSizeClass, previewSizeClass ?? sizeClass)
        .background {
            if previewMode {
                RiverPreviewTraits(sizeClass: previewSizeClass,
                    insets: UIEdgeInsets(top: 0, left: previewLeadingInset, bottom: 0, right: previewTrailingInset))
            }
        }
        #endif
        #if DEBUG
        .task {
            guard previewMode, ProcessInfo.processInfo.arguments.contains("--qa-layout-resize") else { return }
            do {
                let checkDraft = ProcessInfo.processInfo.arguments.contains("--qa-record-draft-resize")
                try await Task.sleep(for: .seconds(2))
                let categoryID = defaultCategories[1].id
                let children = try modelContext.fetch(FetchDescriptor<ActivitySubcategory>())
                let childID = children.first { $0.categoryID == categoryID }?.id
                let goalID = goals.first?.id
                if checkDraft {
                    recordDraft.categoryID = categoryID
                    recordDraft.subcategoryID = childID
                    recordDraft.goalID = goalID
                }
                let sizes: [(CGFloat?, UserInterfaceSizeClass)] = [
                    (nil, .regular), (390, .compact), (740, .regular), (660, .compact), (nil, .regular)
                ]
                for (width, sizeClass) in sizes {
                    previewWidth = width
                    previewSizeClass = sizeClass
                    try await Task.sleep(for: .seconds(2))
                    if checkDraft { recordMenuPresented = true }
                    try await Task.sleep(for: .seconds(2))
                }
                if checkDraft {
                    recordMenuPresented = false
                    let preserved = recordDraft.categoryID == categoryID
                        && childID != nil && recordDraft.subcategoryID == childID
                        && goalID != nil && recordDraft.goalID == goalID
                    let path = FileManager.default.temporaryDirectory.appendingPathComponent("river-record-draft-layout.txt")
                    try "draftStatePreserved=\(preserved)".write(to: path, atomically: true, encoding: .utf8)
                }
            } catch { }
        }
        #endif
        .sensoryFeedback(.success, trigger: saved)
        .sensoryFeedback(.selection, trigger: recordMenuPresented)
        .sensoryFeedback(.selection, trigger: selection)
        .onChange(of: selection) { _, newValue in
            if newValue != .timeline && recordMenuPresented { setRecordMenu(false) }
        }
        .onChange(of: activeEntry?.id) { _, _ in syncLiveActivity() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { syncLiveActivity() }
        }
        .tint(TimeRiverTheme.mint)
        .environment(recordDraft)
        .preferredColorScheme(appearance.colorScheme)
        .environment(\.locale, Locale(identifier: "zh_CN"))
        .background { AuroraBackground() }
        .task {
            prepareData()
            syncLiveActivity()
            #if DEBUG
            let arguments = ProcessInfo.processInfo.arguments
            if previewMode {
                if let index = arguments.firstIndex(of: "--qa-size-class"), arguments.indices.contains(index + 1) {
                    previewSizeClass = arguments[index + 1] == "compact" ? .compact : .regular
                }
                for (flag, edge) in [("--qa-safe-area-leading", Edge.leading), ("--qa-safe-area-trailing", Edge.trailing)] {
                    if let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1),
                       let inset = Double(arguments[index + 1]), inset.isFinite, (0...200).contains(inset) {
                        if edge == .leading { previewLeadingInset = inset } else { previewTrailingInset = inset }
                    }
                }
            }
            if previewMode, let index = arguments.firstIndex(of: "--qa-window-width"),
               arguments.indices.contains(index + 1), let width = Double(arguments[index + 1]),
               width.isFinite, width >= 320 {
                previewWidth = CGFloat(width)
            }
            if previewMode, let index = arguments.firstIndex(of: "--qa-window-height"),
               arguments.indices.contains(index + 1), let height = Double(arguments[index + 1]),
               height.isFinite, height >= 320 {
                previewHeight = CGFloat(height)
            }
            if ProcessInfo.processInfo.arguments.contains("--qa-reflection") {
                selection = .insights
            }
            if ProcessInfo.processInfo.arguments.contains("--qa-goals") {
                selection = .goals
            }
            if ProcessInfo.processInfo.arguments.contains("--qa-active-record") {
                startActiveRecordForQA()
            }
            if ProcessInfo.processInfo.arguments.contains("--qa-stop-intent") {
                // 执行与锁屏按钮相同的 App Intent。
                try? await Task.sleep(for: .seconds(8))
                _ = try? await StopRecordingIntent().perform()
            }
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
            if ProcessInfo.processInfo.arguments.contains("--qa-all-goals-completed") {
                goal.completedAt = .now
            }
            modelContext.insert(goal)
            let completedGoal: Goal? = ProcessInfo.processInfo.arguments.contains("--qa-completed-goal")
                ? Goal(title: "完成第一版", subtitle: "把想法做出来", color: .purple) : nil
            if let completedGoal {
                completedGoal.completedAt = .now
                modelContext.insert(completedGoal)
            }
            let end = Date.now.addingTimeInterval(-600)
            for (index, minutes) in [40.0, 55, 30, 80, 45, 25].enumerated() {
                let item = defaultCategories[index]
                let finish = end.addingTimeInterval(-Double(index) * 5400)
                modelContext.insert(TimeEntry(title: item.kind.label, kind: item.kind,
                    startedAt: finish.addingTimeInterval(-minutes * 60), endedAt: finish,
                    categoryID: item.id,
                    goalID: index == 1 && !ProcessInfo.processInfo.arguments.contains("--qa-empty-goal")
                        ? goal.id : (index == 3 ? completedGoal?.id : nil)))
            }
        }
        #endif
        try? modelContext.save()
    }

    #if DEBUG
    /// QA：立刻创建一条已经跑了 22 分钟的进行中记录，用来检查时间流里
    /// 的进行中行与实时活动，不需要手动点开始。
    private func startActiveRecordForQA() {
        guard !entries.contains(where: { $0.isActive }) else { return }
        let item = defaultCategories[0]
        modelContext.insert(TimeEntry(title: item.kind.label, kind: item.kind,
            startedAt: .now.addingTimeInterval(-22 * 60), categoryID: item.id))
        try? modelContext.save()
    }
    #endif
}

/// Native tabs and presentation adapt without reading a bar's screen position.
@available(iOS 27, *)
private struct RiverProminentTabs: View {
    @Binding var selection: AppTab
    @Binding var isPresented: Bool
    let isRecording: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var menuHeight: CGFloat = 570
    @State private var menuWidth: CGFloat = 340
    @Environment(\.horizontalSizeClass) private var sizeClass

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
                TimelineHomeView(recordMenuPresented: $isPresented, isRecording: isRecording,
                    onRecord: onRecord, onStarted: onStarted)
            }
            Tab("目标", systemImage: "flag", value: AppTab.goals) {
                GoalsView().riverPageEnter()
            }
            Tab("复盘", systemImage: "chart.pie", value: AppTab.insights) {
                InsightsView().riverPageEnter()
            }
            if selection == .timeline && sizeClass != .regular {
                Tab(isRecording ? "结束并保存" : "开始记录",
                    systemImage: isRecording ? "stop.fill" : "play.fill",
                    value: AppTab.recordAction, role: .prominent) {
                    Color.clear
                }
            }
        }
        .modifier(RiverAdaptiveTabs())
        .onChange(of: sizeClass) { _, _ in isPresented = false }
        .sheet(isPresented: Binding(get: { isPresented && sizeClass != .regular },
            set: { isPresented = $0 })) {
            TimerStartMenu(onClose: { isPresented = false }, onStarted: onStarted,
                maximumHeight: menuHeight)
                .frame(width: menuWidth)
                .presentationDetents([.height(menuHeight)])
                .presentationDragIndicator(.visible)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            menuHeight = min(570, max(180, size.height - 32))
            menuWidth = min(340, max(0, size.width - 24))
        }
        #if DEBUG
        .task {
            if ProcessInfo.processInfo.arguments.contains("--qa-record-action") {
                do {
                    try await Task.sleep(for: .seconds(6))
                    navigationSelection.wrappedValue = .recordAction
                    try await Task.sleep(for: .seconds(4))
                    isPresented = false
                    try await Task.sleep(for: .seconds(4))
                    navigationSelection.wrappedValue = .recordAction
                } catch { }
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
    var maximumMenuHeight: CGFloat = 570
    @Environment(\.verticalSizeClass) private var verticalSizeClass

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
                maximumHeight: verticalSizeClass == .compact ? min(320, maximumMenuHeight) : maximumMenuHeight)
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

/// The regular-width recording action belongs with the records, not the page tools.
private struct RiverPanelRecordControl: View {
    let isRecording: Bool
    @Binding var isPresented: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void
    let maximumMenuHeight: CGFloat

    var body: some View {
        Button(action: onRecord) {
            Label(isRecording ? "结束并保存" : "开始记录",
                systemImage: isRecording ? "stop.fill" : "play.fill")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 12)
                .frame(minHeight: 44)
                .foregroundStyle(TimeRiverTheme.onButton)
                .background(TimeRiverTheme.button, in: Capsule())
        }
        .buttonStyle(RiverPressStyle())
        .accessibilityIdentifier("panel-record-control")
        .accessibilityHint(isRecording ? "保存当前正在计时的记录" : "展开活动分类菜单")
        .popover(isPresented: $isPresented, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
            TimerStartMenu(onClose: { isPresented = false }, onStarted: onStarted,
                maximumHeight: maximumMenuHeight)
                .frame(width: 320)
                .presentationCompactAdaptation(.popover)
        }
    }
}

struct TimelineHomeView: View {
    @Binding var recordMenuPresented: Bool
    let isRecording: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \TimeEntry.startedAt, order: .reverse) private var entries: [TimeEntry]
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @Query private var goals: [Goal]
    #if DEBUG
    @State private var showingCategoriesForQA = false
    #endif
    @State private var selectedDate = Date.now
    @State private var showingManual = false
    @State private var editingEntry: TimeEntry?
    @State private var scrollOffset: CGFloat = 0
    @State private var visible = false
    @Environment(\.scenePhase) private var scenePhase

    private func collapseProgress(height: CGFloat) -> CGFloat {
        let fraction = min(max(scrollOffset / (height * 0.88), 0), 1)
        return fraction * fraction * (3 - 2 * fraction)
    }

    private var selectedDay: DateInterval { TimeMath.day(selectedDate) }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }
    /// 进行中的记录也要出现在列表里，否则开始计时后界面上什么都看不到。
    /// 时长本身仍走统计口径，只有这里的可见性放宽。
    private var dayEntries: [TimeEntry] {
        entries.filter {
            TimeMath.seconds($0, in: selectedDay) > 0 || TimeMath.runningSeconds($0, in: selectedDay) > 0
        }
        .sorted { $0.startedAt > $1.startedAt }
    }
    private var activeEntry: TimeEntry? { entries.first { $0.isActive } }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let contentWidth = min(RiverLayout.maximumWidth, max(0, geometry.size.width - 40))
                let expanded = RiverLayout.usesColumns(sizeClass: sizeClass, dynamicType: dynamicTypeSize)
                let heroHeight = expanded ? min(560, contentWidth * 0.46 * 0.9)
                    : min(360, max(200, geometry.size.height * 0.43))
                let collapse = expanded ? 0 : collapseProgress(height: heroHeight)
                let pull = reduceMotion || expanded ? 0 : min(max(-scrollOffset, 0), 120)
                ZStack(alignment: .top) {
                    AuroraBackground()
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: expanded ? 20 : 0) {
                                TimelineDateHeader(selectedDate: selectedDate)
                                    .id("riverTop")
                                RiverColumns(expanded: expanded, leadingFraction: 0.46, width: contentWidth) {
                                    TimelineView(.periodic(from: .now, by: 30)) { clock in
                                        RiverSceneView(progress: waterProgress(entries: entries, day: selectedDay, now: clock.date, isToday: isToday),
                                            scrollProgress: reduceMotion ? 0 : Double(collapse),
                                            active: visible && scenePhase == .active && (expanded || scrollOffset < heroHeight) && !recordMenuPresented && !showingManual && editingEntry == nil,
                                            reducedMotion: reduceMotion)
                                            .frame(height: expanded ? heroHeight : max(160, heroHeight - 24))
                                            .scaleEffect(reduceMotion ? 1 : 1 - collapse * 0.16 + pull / 2400, anchor: .top)
                                            .opacity(1 - Double(collapse))
                                            .offset(y: expanded ? 0 : max(scrollOffset, 0) * (reduceMotion ? 0 : 0.58) + pull * 0.24)
                                            .allowsHitTesting(false).accessibilityHidden(true)
                                    }
                                } trailing: {
                                    TimelineRecordPanel(selectedDate: $selectedDate,
                                        entries: dayEntries, categories: categories, subcategories: subcategories,
                                        goals: goals, total: TimeMath.total(entries, in: selectedDay),
                                        onManual: { showingManual = true }, onEdit: { editingEntry = $0 },
                                        showsRecordControl: sizeClass == .regular, isRecording: isRecording,
                                        isPresented: $recordMenuPresented, onRecord: onRecord, onStarted: onStarted,
                                        maximumMenuHeight: min(570, max(260, geometry.size.height - 100)))
                                        .frame(minHeight: expanded ? 500 : max(360, geometry.size.height - 40), alignment: .top)
                                        .padding(20)
                                        .background { RiverRecordPanelSurface() }
                                        .id("records")
                                }
                            }
                            .frame(maxWidth: RiverLayout.maximumWidth)
                            .padding(.horizontal, 20).padding(.top, 16)
                            .frame(maxWidth: .infinity)
                            .background {
                                GeometryReader { proxy in
                                    Color.clear.preference(key: TimelineScrollOffsetKey.self,
                                        value: proxy.frame(in: .named("timelineScroll")).minY)
                                }
                            }
                            .padding(.bottom, expanded ? 40 : activeEntry == nil ? 100 : 144)
                        }
                        .coordinateSpace(name: "timelineScroll")
                        .modifier(RiverScrollObserver(offset: $scrollOffset))
                        .scrollIndicators(.hidden)
                        #if DEBUG
                        .task {
                            guard ProcessInfo.processInfo.arguments.contains("--qa-previous-day") else { return }
                            try? await Task.sleep(for: .seconds(6))
                            moveDay(-1)
                        }
                        .task {
                            guard ProcessInfo.processInfo.arguments.contains("--qa-river-scroll") else { return }
                            do {
                                try await Task.sleep(for: .seconds(4))
                                withAnimation(.easeInOut(duration: 1.2)) { proxy.scrollTo("records", anchor: .top) }
                                try await Task.sleep(for: .seconds(6))
                                withAnimation(.easeInOut(duration: 1.2)) { proxy.scrollTo("riverTop", anchor: .top) }
                            } catch { }
                        }
                        #endif
                    }
                }
            }
            .navigationTitle(isToday ? "今天" : selectedDate.formatted(.dateTime.month().day()))
            .navigationBarTitleDisplayMode(.large)
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    RiverAppearanceMenu()
                    NavigationLink { CategoryManagerView() } label: {
                        Label("管理分类", systemImage: "square.grid.2x2")
                            .labelStyle(.iconOnly)
                    }
                }
            }
            #if DEBUG
            .navigationDestination(isPresented: $showingCategoriesForQA) { CategoryManagerView() }
            .task {
                if previewMode && ProcessInfo.processInfo.arguments.contains("--qa-categories") {
                    showingCategoriesForQA = true
                }
            }
            #endif
            .onAppear {
                visible = true
            }
            .onDisappear { visible = false }
            .sheet(isPresented: $showingManual) { EntryFormView(suggestedDate: selectedDate) }
            .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
        }
    }

    private func moveDay(_ direction: Int) {
        selectedDate = TimePeriod.day.moved(selectedDate, by: direction)
    }
}

private struct TimelineDateHeader: View {
    let selectedDate: Date

    var body: some View {
        Text(selectedDate.formatted(.dateTime.month().day().weekday(.wide).locale(Locale(identifier: "zh_CN"))))
            .font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct TimelineRecordPanel: View {
    @Binding var selectedDate: Date
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let subcategories: [ActivitySubcategory]
    let goals: [Goal]
    let total: TimeInterval
    let onManual: () -> Void
    let onEdit: (TimeEntry) -> Void
    let showsRecordControl: Bool
    let isRecording: Bool
    @Binding var isPresented: Bool
    let onRecord: () -> Void
    let onStarted: () -> Void
    let maximumMenuHeight: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private var selectedDay: DateInterval { TimeMath.day(selectedDate) }
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }
    private var runningEntry: TimeEntry? { entries.first { $0.isActive } }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Capsule().fill(TimeRiverTheme.inkSoft.opacity(0.20))
                .frame(width: 30, height: 4).frame(maxWidth: .infinity).accessibilityHidden(true)
            let headerLayout = showsRecordControl || dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            headerLayout {
                VStack(alignment: .leading, spacing: 5) {
                    Text("已记录").font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                    Text(durationLabel(total))
                        .font(.system(.title2, design: .rounded, weight: .semibold))
                        .foregroundStyle(TimeRiverTheme.ink).contentTransition(.numericText())
                        .lineLimit(1).minimumScaleFactor(0.75)
                    // 说明上面这个数字为什么不动：进行中的记录停止后才计入。
                    if let runningEntry {
                        HStack(spacing: 5) {
                            Circle().fill(TimeRiverTheme.mint).frame(width: 5, height: 5).accessibilityHidden(true)
                            Text("\(category(for: runningEntry, in: categories)?.title ?? runningEntry.title)正在计时，停止后计入统计")
                                .font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                        }
                    }
                }
                let actionLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
                actionLayout {
                    if showsRecordControl {
                        RiverPanelRecordControl(isRecording: isRecording, isPresented: $isPresented,
                            onRecord: onRecord, onStarted: onStarted, maximumMenuHeight: maximumMenuHeight)
                    }
                    Button { onManual() } label: {
                        Label("补记", systemImage: "plus").font(.subheadline.weight(.semibold)).foregroundStyle(TimeRiverTheme.mintDeep)
                            .padding(.horizontal, 16).padding(.vertical, 12).frame(minHeight: 44)
                            .background(TimeRiverTheme.accentSurface, in: Capsule())
                    }.buttonStyle(RiverPressStyle())
                }
                .frame(maxWidth: .infinity, alignment: showsRecordControl ? .leading : .trailing)
            }
            TimelineDaySelector(selectedDate: $selectedDate)
            if entries.isEmpty {
                RiverEmptyState(symbol: "leaf", title: "留下一点时间", subtitle: isToday ? "开始记录，或补记已经做过的事" : "这一天还没有记录，可以补记")
            } else {
                LazyVStack(spacing: 2) {
                    ForEach(entries, id: \.id) { entry in
                        Button { onEdit(entry) } label: {
                            RecordRow(entry: entry, interval: selectedDay,
                                category: category(for: entry, in: categories),
                                subcategory: subcategories.first { $0.id == entry.subcategoryID },
                                goal: goal(for: entry, in: goals), showsBackground: false)
                        }.buttonStyle(RiverPressStyle())
                        if entry.id != entries.last?.id {
                            Divider().overlay(TimeRiverTheme.inset).padding(.leading, 66)
                        }
                    }
                }
            }
        }
    }

}

private struct TimelineDaySelector: View {
    @Binding var selectedDate: Date
    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }
    var body: some View {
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
                (min(700, max(-140, geometry.contentOffset.y + geometry.contentInsets.top)) * 2).rounded() / 2
            } action: { _, value in offset = value }
        } else {
            content.onPreferenceChange(TimelineScrollOffsetKey.self) { offset = (min(700, max(-140, -$0)) * 2).rounded() / 2 }
        }
    }
}
