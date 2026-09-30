import SwiftData
import SwiftUI

struct RecordRow: View {
    let entry: TimeEntry
    let interval: DateInterval
    let category: ActivityCategory?
    let subcategory: ActivitySubcategory?
    let goal: Goal?
    var showsBackground = true

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: category?.symbol ?? entry.kind.symbol)
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 15))
                .overlay {
                    if entry.isActive {
                        RoundedRectangle(cornerRadius: 15).stroke(TimeRiverTheme.mint.opacity(0.55), lineWidth: 1.5)
                    }
                }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(category?.title ?? entry.title).font(.subheadline.weight(.semibold))
                    if let subcategory { Text("· \(subcategory.title)").font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft) }
                }
                if entry.isActive {
                    HStack(spacing: 5) {
                        Circle().fill(TimeRiverTheme.mint).frame(width: 5, height: 5).accessibilityHidden(true)
                        Text(runningText).font(.caption.weight(.medium)).foregroundStyle(TimeRiverTheme.mint)
                    }
                } else {
                    Text(timeText).font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                }
                if let goal { Text(goal.title).font(.caption2).foregroundStyle(goal.color.color) }
            }
            Spacer(minLength: 4)
            durationText
            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(TimeRiverTheme.ink)
        .background(TimeRiverTheme.surface.opacity(showsBackground ? 1 : 0), in: RoundedRectangle(cornerRadius: 18))
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }

    private var tint: Color { category?.color.color ?? entry.kind.color.color }

    /// 只有进行中的行挂时钟：已结束的行不参与每秒重绘。
    @ViewBuilder private var durationText: some View {
        if entry.isActive {
            TimelineView(.periodic(from: .now, by: 1)) { clock in
                let running = TimeMath.runningSeconds(entry, in: interval, now: clock.date)
                Text(timerDuration(running))
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(TimeRiverTheme.mint)
                    .accessibilityLabel("已进行 \(durationLabel(running))")
            }
        } else {
            Text(durationLabel(TimeMath.seconds(entry, in: interval)))
                .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(TimeRiverTheme.ink)
        }
    }

    private var runningText: String {
        "正在计时 · \(entry.startedAt.formatted(date: .omitted, time: .shortened)) 开始"
    }

    private var timeText: String {
        guard let end = entry.endedAt else { return "正在计时" }
        if Calendar.current.isDate(entry.startedAt, inSameDayAs: end) {
            return "\(entry.startedAt.formatted(date: .omitted, time: .shortened)) – \(end.formatted(date: .omitted, time: .shortened))"
        }
        return "\(entry.startedAt.formatted(.dateTime.month().day().hour().minute())) – \(end.formatted(.dateTime.month().day().hour().minute()))"
    }
}

/// A menu can move between the tab action and the record panel when a display changes.
/// Keep its unsubmitted choices in the root, rather than in either presentation.
@MainActor @Observable
final class TimerStartDraft {
    var categoryID: UUID?
    var subcategoryID: UUID?
    var goalID: UUID?

    func reset() {
        categoryID = nil
        subcategoryID = nil
        goalID = nil
    }
}

struct TimerStartMenu: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var onClose: () -> Void
    var onStarted: () -> Void
    var maximumHeight: CGFloat
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    @Environment(TimerStartDraft.self) private var draft

    private var selectedCategory: ActivityCategory? { categories.first { $0.id == draft.categoryID } }

    var body: some View {
        @Bindable var draft = draft
        VStack(spacing: 16) {
            HStack {
                Text("开始记录").font(.headline).foregroundStyle(TimeRiverTheme.ink)
                Spacer()
                Button { draft.reset(); onClose() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(TimeRiverTheme.inkSoft)
                        .frame(width: 44, height: 44).contentShape(Circle())
                }.buttonStyle(.plain).accessibilityLabel("关闭记录菜单")
            }
            ScrollView {
                VStack(spacing: 16) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], spacing: 8) {
                        ForEach(categories, id: \.id) { category in
                            let selected = draft.categoryID == category.id
                            Button {
                                draft.categoryID = category.id
                                draft.subcategoryID = nil
                            } label: {
                                VStack(spacing: 8) {
                                    Image(systemName: category.symbol).font(.system(size: 23))
                                        .foregroundStyle(category.color.color)
                                    Text(category.title).font(.subheadline.weight(.medium))
                                        .foregroundStyle(TimeRiverTheme.ink)
                                }
                                .frame(maxWidth: .infinity).frame(minHeight: 76)
                                .background(selected ? TimeRiverTheme.accentSurface : TimeRiverTheme.surface.opacity(0.65),
                                    in: RoundedRectangle(cornerRadius: 18))
                                .overlay(alignment: .topTrailing) {
                                    if selected {
                                        Image(systemName: "checkmark.circle.fill").font(.caption2)
                                            .foregroundStyle(TimeRiverTheme.mintDeep).padding(6)
                                    }
                                }
                            }.buttonStyle(RiverPressStyle()).accessibilityAddTraits(selected ? .isSelected : [])
                        }
                    }
                    if let categoryID = draft.categoryID {
                        VStack(spacing: 0) {
                            HStack {
                                Text("细分活动")
                                Spacer()
                                Picker("细分活动", selection: $draft.subcategoryID) {
                                    Text("不细分").tag(UUID?.none)
                                    ForEach(subcategories.filter { $0.categoryID == categoryID }, id: \.id) { child in
                                        Text(child.title).tag(Optional(child.id))
                                    }
                                }.labelsHidden()
                            }.frame(minHeight: 44)
                            if goals.contains(where: { $0.completedAt == nil }) {
                                Divider()
                                HStack {
                                    Text("关联目标")
                                    Spacer()
                                    Picker("关联目标", selection: $draft.goalID) {
                                        Text("不关联").tag(UUID?.none)
                                        ForEach(goals.filter { $0.completedAt == nil }, id: \.id) { goal in
                                            Text(goal.title).tag(Optional(goal.id))
                                        }
                                    }.labelsHidden()
                                }.frame(minHeight: 44)
                            }
                        }.font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                    }
                }
            }.scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
                .frame(maxHeight: .infinity)
            Button { start() } label: {
                Label("开始计时", systemImage: "play.fill").font(.body.weight(.semibold))
                    .foregroundStyle(TimeRiverTheme.onButton).frame(maxWidth: .infinity).frame(height: 48)
                    .background(TimeRiverTheme.button, in: Capsule())
            }
            .disabled(selectedCategory == nil || entries.contains { $0.isActive })
            .buttonStyle(RiverPressStyle())
        }
        .padding(20).frame(maxHeight: min(selectedCategory == nil ? 500 : 540, maximumHeight), alignment: .top)
        .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: draft.categoryID)
        .sensoryFeedback(.selection, trigger: draft.categoryID)

    }

    private func start() {
        guard let category = selectedCategory, !entries.contains(where: { $0.isActive }) else { return }
        let legacy = ActivityKind(rawValue: category.legacyKey ?? "") ?? .life
        let selectedGoal = goals.first { $0.id == draft.goalID && $0.completedAt == nil }
        let entry = TimeEntry(title: category.title, kind: legacy,
            categoryID: category.id, subcategoryID: draft.subcategoryID, goalID: selectedGoal?.id)
        entry.kindRawValue = category.legacyKey ?? "custom"
        entry.goalTitle = selectedGoal?.title
        modelContext.insert(entry)
        try? modelContext.save()
        draft.reset()
        onStarted()
    }
}

struct EntryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @Query private var entries: [TimeEntry]

    let entry: TimeEntry?
    @State private var categoryID: UUID?
    @State private var subcategoryID: UUID?
    @State private var goalID: UUID?
    @State private var startedAt: Date
    @State private var endedAt: Date

    init(entry: TimeEntry? = nil, suggestedDate: Date = .now) {
        self.entry = entry
        let proposedEnd = Calendar.current.isDateInToday(suggestedDate) ? Date.now :
            (Calendar.current.date(bySettingHour: 13, minute: 0, second: 0, of: suggestedDate) ?? suggestedDate)
        _startedAt = State(initialValue: entry?.startedAt ?? proposedEnd.addingTimeInterval(-3600))
        _endedAt = State(initialValue: entry?.endedAt ?? proposedEnd)
        _categoryID = State(initialValue: entry?.categoryID ?? defaultCategories.first(where: { $0.kind.rawValue == entry?.kindRawValue })?.id)
        _subcategoryID = State(initialValue: entry?.subcategoryID)
        _goalID = State(initialValue: entry?.goalID)
    }

    private var selectedCategory: ActivityCategory? { categories.first { $0.id == categoryID } }
    private var conflict: TimeEntry? {
        guard endedAt > startedAt else { return nil }
        return TimeMath.conflict(start: startedAt, end: endedAt, entries: entries, excluding: entry?.id)
    }
    private var error: String? {
        if selectedCategory == nil { return "请选择大类" }
        if endedAt <= startedAt { return "结束时间必须晚于开始时间" }
        if endedAt > .now { return "结束时间不能在未来" }
        if let conflict {
            let start = conflict.startedAt.formatted(.dateTime.month().day().hour().minute())
            let end = (conflict.endedAt ?? .now).formatted(.dateTime.month().day().hour().minute())
            return "与“\(conflict.title)”（\(start) – \(end)）重叠"
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("活动") {
                    Picker("大类", selection: $categoryID) {
                        Text("选择分类").tag(UUID?.none)
                        ForEach(categories, id: \.id) { category in
                            Label(category.title, systemImage: category.symbol).tag(Optional(category.id))
                        }
                    }
                    .onChange(of: categoryID) { _, _ in subcategoryID = nil }
                    if let categoryID {
                        Picker("子类（可选）", selection: $subcategoryID) {
                            Text("不细分").tag(UUID?.none)
                            ForEach(subcategories.filter { $0.categoryID == categoryID }, id: \.id) { child in
                                Text(child.title).tag(Optional(child.id))
                            }
                        }
                    }
                }
                Section("时间") {
                    DatePicker("开始", selection: $startedAt, displayedComponents: [.date, .hourAndMinute])
                    DatePicker("结束", selection: $endedAt, displayedComponents: [.date, .hourAndMinute])
                    if endedAt > startedAt {
                        LabeledContent("时长", value: durationLabel(endedAt.timeIntervalSince(startedAt)))
                    }
                }
                if !goals.isEmpty {
                    Section("目标（可选）") {
                        Picker("关联目标", selection: $goalID) {
                            Text("不关联").tag(UUID?.none)
                            Section("可关联目标") {
                                ForEach(goals.filter { $0.completedAt == nil }, id: \.id) { goal in
                                    Text(goal.title).tag(Optional(goal.id))
                                }
                            }
                            Section("已完成目标") {
                                ForEach(goals.filter { $0.completedAt != nil }, id: \.id) { goal in
                                    Text(goal.title).tag(Optional(goal.id))
                                }
                            }
                        }
                    }
                }
                if let error {
                    Section { Text(error).font(.footnote).foregroundStyle(.red) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(TimeRiverTheme.page)
            .navigationTitle(entry == nil ? "补记" : "编辑记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }.disabled(error != nil)
                }
            }
        }
    }

    private func save() {
        guard error == nil, let category = selectedCategory else { return }
        let legacy = ActivityKind(rawValue: category.legacyKey ?? "") ?? .life
        let target = entry ?? TimeEntry(title: category.title, kind: legacy)
        target.title = category.title
        target.kindRawValue = category.legacyKey ?? "custom"
        target.categoryID = category.id
        target.subcategoryID = subcategoryID
        target.goalID = goalID
        target.goalTitle = goals.first { $0.id == goalID }?.title
        target.startedAt = startedAt
        target.endedAt = endedAt
        if entry == nil { modelContext.insert(target) }
        try? modelContext.save()
        dismiss()
    }
}
