import SwiftData
import SwiftUI

struct CategoryManagerView: View {
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query(sort: \ActivitySubcategory.title) private var children: [ActivitySubcategory]
    @State private var addingCategory = false

    var body: some View {
        let childrenByCategory = Dictionary(grouping: children, by: \.categoryID)
        List {
            Section {
                ForEach(categories, id: \.id) { category in
                    CategoryDisclosureRow(category: category,
                        children: childrenByCategory[category.id, default: []])
                }
            } footer: {
                Text("展开分类，查看或添加子类。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("分类")
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("添加分类", systemImage: "plus") { addingCategory = true }
            }
        }
        .sheet(isPresented: $addingCategory) { CategoryFormView() }
        #if DEBUG
        .task {
            if previewMode && ProcessInfo.processInfo.arguments.contains("--qa-category-form") {
                addingCategory = true
            }
        }
        #endif
    }
}

private struct CategoryDisclosureRow: View {
    @Environment(\.locale) private var locale
    let category: ActivityCategory
    let children: [ActivitySubcategory]
    @State private var isExpanded = false

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded) {
            ForEach(children, id: \.id) { child in
                Text(child.title)
                    .foregroundStyle(.secondary)
            }
            InlineSubcategoryField(categoryID: category.id, existingTitles: children.map(\.title))
        } label: {
            HStack(spacing: 12) {
                CategoryIcon(symbol: category.symbol, color: category.color)
                VStack(alignment: .leading, spacing: 3) {
                    Text(category.title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    if !isExpanded && !children.isEmpty {
                        Text(children.map(\.title).formatted(.list(type: .and).locale(locale)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .tint(.secondary)
        #if DEBUG
        .task {
            if previewMode && category.legacyKey == ActivityKind.work.rawValue &&
                ProcessInfo.processInfo.arguments.contains("--qa-category-expanded") {
                isExpanded = true
            }
        }
        #endif
    }
}

private struct CategoryIcon: View {
    let symbol: String
    let color: ColorValue

    var body: some View {
        Image(systemName: symbol)
            .font(.title3)
            .foregroundStyle(color.color)
            .frame(width: 40, height: 40)
            .background(color.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}

/// 在原列表连续添加，不再为一个名称打开第二层表单。
private struct InlineSubcategoryField: View {
    @Environment(\.modelContext) private var modelContext
    let categoryID: UUID
    let existingTitles: [String]
    @State private var title = ""
    @State private var saveFailed = false
    @FocusState private var isFocused: Bool

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var duplicate: Bool {
        existingTitles.contains { $0.localizedCaseInsensitiveCompare(trimmedTitle) == .orderedSame }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                TextField("添加子类", text: $title)
                    .focused($isFocused)
                    .submitLabel(.done)
                    .onSubmit(addSubcategory)
                Button("添加子类", systemImage: "plus.circle.fill", action: addSubcategory)
                    .labelStyle(.iconOnly)
                    .font(.title2)
                    .frame(minWidth: 44, minHeight: 44)
                    .buttonStyle(.borderless)
                    .tint(TimeRiverTheme.mint)
                    .disabled(trimmedTitle.isEmpty || duplicate)
            }
            if duplicate {
                Text("这个子类已存在")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .alert("未能保存子类", isPresented: $saveFailed) {
            Button("好", role: .cancel) { }
        } message: {
            Text("名称已保留，请稍后重试。")
        }
    }

    private func addSubcategory() {
        guard !trimmedTitle.isEmpty, !duplicate else { return }
        let child = ActivitySubcategory(categoryID: categoryID, title: trimmedTitle)
        modelContext.insert(child)
        do {
            try modelContext.save()
            title = ""
            isFocused = true
        } catch {
            modelContext.delete(child)
            saveFailed = true
        }
    }
}

private struct CategoryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var categories: [ActivityCategory]
    @State private var title = ""
    @State private var color: ColorValue = .mint
    @State private var symbol = "circle.grid.2x2.fill"
    @State private var saveFailed = false

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var duplicate: Bool {
        categories.contains { $0.title.localizedCaseInsensitiveCompare(trimmedTitle) == .orderedSame }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        CategoryIcon(symbol: symbol, color: color)
                        TextField("分类名称", text: $title)
                            .submitLabel(.done)
                            .onSubmit(saveCategory)
                    }
                    if duplicate {
                        Text("这个分类已存在").font(.caption).foregroundStyle(.red)
                    }
                }
                CategorySymbolPicker(selection: $symbol, color: color)
                CategoryColorPicker(selection: $color)
            }
            .navigationTitle("添加分类")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存", systemImage: "checkmark", action: saveCategory)
                        .disabled(trimmedTitle.isEmpty || duplicate)
                }
            }
            .alert("未能保存分类", isPresented: $saveFailed) {
                Button("好", role: .cancel) { }
            } message: {
                Text("已保留填写内容，请稍后重试。")
            }
        }
        .presentationDetents([.large])
    }

    private func saveCategory() {
        guard !trimmedTitle.isEmpty, !duplicate else { return }
        let category = ActivityCategory(title: trimmedTitle, symbol: symbol, color: color,
            sortOrder: (categories.map(\.sortOrder).max() ?? 0) + 1)
        modelContext.insert(category)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.delete(category)
            saveFailed = true
        }
    }
}

private struct CategorySymbolPicker: View {
    @Binding var selection: String
    let color: ColorValue

    private static let symbols: [(title: LocalizedStringKey, symbol: String)] = [
        ("通用", "circle.grid.2x2.fill"), ("工作", "briefcase"), ("学习", "book"),
        ("健康", "heart"), ("自然", "leaf"), ("创作", "paintbrush"),
        ("运动", "figure.walk"), ("音乐", "music.note")
    ]

    var body: some View {
        Section("图标") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 56))], spacing: 8) {
                ForEach(Self.symbols, id: \.symbol) { item in
                    Button { selection = item.symbol } label: {
                        Image(systemName: item.symbol)
                            .font(.title2)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(selection == item.symbol ? color.color : .secondary)
                            .background(selection == item.symbol ? color.color.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: 12))
                            .overlay {
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(selection == item.symbol ? color.color : .clear, lineWidth: 2)
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(item.title))
                    .accessibilityAddTraits(selection == item.symbol ? .isSelected : [])
                }
            }
            .padding(.vertical, 4)
        }
    }
}

private struct CategoryColorPicker: View {
    @Binding var selection: ColorValue

    var body: some View {
        Section("颜色") {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 8) {
                ForEach(ColorValue.allCases) { color in
                    Button { selection = color } label: {
                        Circle()
                            .fill(color.color)
                            .frame(width: 28, height: 28)
                            .padding(6)
                            .overlay {
                                Circle().strokeBorder(selection == color ? Color.primary : Color.clear, lineWidth: 2)
                            }
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(color.label))
                    .accessibilityAddTraits(selection == color ? .isSelected : [])
                }
            }
        }
    }
}

private func belongsToGoal(_ entry: TimeEntry, goal: Goal) -> Bool {
    entry.goalID == goal.id || (entry.goalID == nil && entry.goalTitle == goal.title)
}

private func goalDuration(_ goal: Goal, entries: [TimeEntry]) -> TimeInterval {
    entries.filter { $0.endedAt != nil && belongsToGoal($0, goal: goal) }
        .reduce(0) { $0 + $1.duration(at: $1.endedAt ?? .now) }
}

private struct GoalRoute: Hashable {
    let id: UUID
}

struct GoalsView: View {
    @Query(sort: \Goal.createdAt, order: .reverse) private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    @State private var addingGoal = false
    @State private var navigationPath: [GoalRoute] = []
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var activeGoals: [Goal] { goals.filter { $0.completedAt == nil } }
    private var completedGoals: [Goal] { goals.filter { $0.completedAt != nil } }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if activeGoals.isEmpty {
                        ContentUnavailableView(goals.isEmpty ? "一件在意的事" : "暂时没有待完成的目标", systemImage: "flag",
                            description: Text(goals.isEmpty ? "关联记录，慢慢看见投入的时间" : "已完成的目标和投入记录仍可查看"))
                        Button(goals.isEmpty ? "添加第一个目标" : "添加目标") { addingGoal = true }
                            .buttonStyle(.borderedProminent)
                    } else {
                        LazyVGrid(columns: dynamicTypeSize.isAccessibilitySize ? [GridItem(.flexible())]
                            : [GridItem(.adaptive(minimum: 280), spacing: 20)], spacing: 20) {
                            ForEach(activeGoals, id: \.id) { goal in
                                NavigationLink(value: GoalRoute(id: goal.id)) {
                                    GoalListRow(goal: goal, seconds: goalDuration(goal, entries: entries))
                                        .padding(20).frame(maxWidth: .infinity, minHeight: 112)
                                        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 24))
                                }
                                .buttonStyle(RiverPressStyle())
                            }
                        }
                    }
                    if !completedGoals.isEmpty {
                        NavigationLink {
                            CompletedGoalsView()
                        } label: {
                            HStack {
                                Label("已完成目标", systemImage: "checkmark.circle")
                                Spacer()
                                Text(completedGoals.count, format: .number)
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .foregroundStyle(TimeRiverTheme.inkSoft)
                            .padding(20)
                            .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 20))
                        }
                        .buttonStyle(RiverPressStyle())
                    }
                }
                .padding(20).riverReadableWidth(RiverLayout.maximumWidth)
            }
            .scrollContentBackground(.hidden)
            .background { AuroraBackground() }
            .navigationTitle("目标")
            .navigationBarTitleDisplayMode(.large)
            .navigationDestination(for: GoalRoute.self) { route in
                if let goal = goals.first(where: { $0.id == route.id }) {
                    GoalDetailView(goal: goal)
                }
            }
            .toolbar(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("添加目标", systemImage: "plus") { addingGoal = true }
                }
            }
            .sheet(isPresented: $addingGoal) { GoalFormView() }
            #if DEBUG
            .task(id: goals.count) {
                guard previewMode,
                      ProcessInfo.processInfo.arguments.contains("--qa-goal-detail"),
                      navigationPath.isEmpty else { return }
                let completed = ProcessInfo.processInfo.arguments.contains("--qa-completed-detail")
                if let goal = goals.first(where: { ($0.completedAt != nil) == completed }) {
                    navigationPath.append(GoalRoute(id: goal.id))
                }
            }
            #endif
        }
    }
}

private struct CompletedGoalsView: View {
    @Query(sort: \Goal.createdAt, order: .reverse) private var goals: [Goal]
    @Query private var entries: [TimeEntry]

    private var completedGoals: [Goal] {
        goals.filter { $0.completedAt != nil }
            .sorted {
                if $0.completedAt == $1.completedAt { return $0.createdAt > $1.createdAt }
                return ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
            }
    }

    var body: some View {
        List {
            if completedGoals.isEmpty {
                ContentUnavailableView("还没有已完成目标", systemImage: "checkmark.circle")
                    .listRowBackground(Color.clear)
            }
            ForEach(completedGoals, id: \.id) { goal in
                NavigationLink(value: GoalRoute(id: goal.id)) {
                    GoalListRow(goal: goal, seconds: goalDuration(goal, entries: entries))
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(TimeRiverTheme.page)
        .navigationTitle("已完成目标")
        .navigationBarTitleDisplayMode(.large)
        .toolbar(.visible, for: .navigationBar)
    }
}

private struct GoalListRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let goal: Goal
    let seconds: TimeInterval

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: goal.completedAt == nil ? "flag.fill" : "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(goal.color.color)
                .frame(width: 44, height: 44)
                .background(goal.color.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(goal.title)
                    .font(.headline)
                    .lineLimit(2)
                if let completedAt = goal.completedAt {
                    Text("完成于 \(completedAt, format: .dateTime.year().month().day())")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if !goal.subtitle.isEmpty {
                    Text(goal.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if dynamicTypeSize.isAccessibilitySize {
                    Text("累计投入 \(durationLabel(seconds))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            if !dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(durationLabel(seconds))
                        .font(.subheadline.weight(.semibold))
                    Text("累计投入")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let status = goal.completedAt.map {
            "已完成，完成于 \($0.formatted(date: .abbreviated, time: .omitted))"
        } ?? "未完成"
        return "\(goal.title)，\(status)，累计投入 \(durationLabel(seconds))"
    }
}

struct GoalDetailView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.modelContext) private var modelContext
    let goal: Goal
    var interval: DateInterval? = nil
    @Query private var entries: [TimeEntry]
    @Query private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @State private var editingGoal = false
    @State private var showingSaveError = false
    @State private var contentWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var allMatches: [TimeEntry] {
        entries.filter { $0.endedAt != nil && belongsToGoal($0, goal: goal) }
    }

    private var matching: [TimeEntry] {
        allMatches.filter { entry in
            guard let interval else { return true }
            return TimeMath.seconds(entry, in: interval) > 0
        }.sorted { $0.startedAt > $1.startedAt }
    }

    private var periodSeconds: TimeInterval {
        matching.reduce(0) { result, entry in
            result + (interval.map { TimeMath.seconds(entry, in: $0) }
                ?? entry.duration(at: entry.endedAt ?? .now))
        }
    }

    var body: some View {
        ScrollView {
            RiverColumns(expanded: RiverLayout.usesColumns(sizeClass: sizeClass, dynamicType: dynamicTypeSize),
                leadingFraction: 0.42, width: min(RiverLayout.maximumWidth, max(0, contentWidth - 40))) {
                GoalSummarySection(
                    goal: goal,
                    hasInterval: interval != nil,
                    periodSeconds: periodSeconds,
                    allSeconds: goalDuration(goal, entries: entries),
                    recordCount: allMatches.count,
                    hasActiveEntry: entries.contains { $0.isActive && belongsToGoal($0, goal: goal) },
                    onStatusTap: toggleCompletion
                )
            } trailing: {
                GoalDetailRecordsSection(entries: matching, categories: categories,
                    subcategories: subcategories, goal: goal, interval: interval)
            }
            .frame(maxWidth: RiverLayout.maximumWidth)
            .padding(20).frame(maxWidth: .infinity)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { contentWidth = $0 }

        .background(TimeRiverTheme.page)
        .navigationTitle("目标详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("编辑") { editingGoal = true }
            }
        }
        .sheet(isPresented: $editingGoal) { GoalFormView(goal: goal) }
        .alert("无法更新目标", isPresented: $showingSaveError) {
            Button("好", role: .cancel) {}
        } message: {
            Text("请稍后重试。")
        }
    }

    private func toggleCompletion() {
        let previous = goal.completedAt
        goal.completedAt = previous == nil ? .now : nil
        do {
            try modelContext.save()
        } catch {
            goal.completedAt = previous
            showingSaveError = true
        }
    }
}

private struct GoalDetailRecordsSection: View {
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let subcategories: [ActivitySubcategory]
    let goal: Goal
    let interval: DateInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            if entries.isEmpty {
                GoalEmptyRecordsSection(hasInterval: interval != nil)
            } else {
                GoalActivityBreakdownSection(entries: entries, categories: categories, interval: interval)
                GoalRelatedRecordsSection(entries: entries, categories: categories,
                    subcategories: subcategories, goal: goal, interval: interval)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GoalSummarySection: View {
    @State private var availableWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let goal: Goal
    let hasInterval: Bool
    let periodSeconds: TimeInterval
    let allSeconds: TimeInterval
    let recordCount: Int
    let hasActiveEntry: Bool
    let onStatusTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: goal.completedAt == nil ? "flag.fill" : "checkmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(goal.color.color)
                        .frame(width: 52, height: 52)
                        .background(goal.color.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 17))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 7) {
                        Text(goal.title)
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .foregroundStyle(TimeRiverTheme.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        if !goal.subtitle.isEmpty {
                            Text(goal.subtitle)
                                .font(.subheadline)
                                .foregroundStyle(TimeRiverTheme.inkSoft)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }
                if let completedAt = goal.completedAt {
                    Label {
                        Text("已完成 · \(completedAt, format: .dateTime.year().month().day())")
                    } icon: {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(goal.color.color)
                }
                Rectangle()
                    .fill(TimeRiverTheme.ink.opacity(0.08))
                    .frame(height: 1)
                    .accessibilityHidden(true)
                let metricsLayout = dynamicTypeSize.isAccessibilitySize || availableWidth < 360
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
                    : AnyLayout(HStackLayout(alignment: .bottom, spacing: 20))
                metricsLayout {
                    GoalMetric(label: hasInterval ? "本期投入" : "累计投入",
                        value: durationLabel(periodSeconds), isPrimary: true)
                    GoalMetric(label: "关联记录", value: "\(recordCount) 条", isPrimary: false)
                }
                if hasInterval {
                    Text("累计投入 \(durationLabel(allSeconds))")
                        .font(.subheadline)
                        .foregroundStyle(TimeRiverTheme.inkSoft)
                }
                if hasActiveEntry {
                    Label("正在计时，停止后计入累计投入", systemImage: "circle.dotted")
                        .font(.caption)
                        .foregroundStyle(TimeRiverTheme.inkSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
            .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(goal.color.color.opacity(0.14), lineWidth: 1)
            }
            if goal.completedAt == nil {
                Button(action: onStatusTap) {
                    Label("标记完成", systemImage: "checkmark")
                        .frame(maxWidth: .infinity)
                }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .tint(TimeRiverTheme.button)
            } else {
                Button(action: onStatusTap) {
                    Label("撤销完成", systemImage: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity)
                }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .tint(TimeRiverTheme.mintDeep)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
    }
}

private struct GoalMetric: View {
    let label: String
    let value: String
    let isPrimary: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(TimeRiverTheme.inkSoft)
            Text(value)
                .font(isPrimary ? .system(.largeTitle, design: .rounded, weight: .bold) : .title3.weight(.semibold))
                .foregroundStyle(TimeRiverTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct GoalEmptyRecordsSection: View {
    let hasInterval: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("相关记录")
                .font(.headline)
                .foregroundStyle(TimeRiverTheme.ink)
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.title3)
                    .foregroundStyle(TimeRiverTheme.mintDeep)
                    .frame(width: 44, height: 44)
                    .background(TimeRiverTheme.mint.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(hasInterval ? "本期还没有记录" : "还没有关联记录")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(TimeRiverTheme.ink)
                    Text(hasInterval
                        ? "这个时间范围内还没有投入，累计记录仍会保留。"
                        : "下次计时或补记时选择这个目标，投入的时间就会出现在这里。")
                        .font(.subheadline)
                        .foregroundStyle(TimeRiverTheme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 20))
        }
    }
}

private struct GoalActivityBreakdownSection: View {
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let interval: DateInterval?

    private var usedCategories: [ActivityCategory] {
        categories.filter { category in
            entries.contains { TimeRiver.category(for: $0, in: categories)?.id == category.id }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("活动构成").font(.headline).foregroundStyle(TimeRiverTheme.ink)
            ForEach(usedCategories, id: \.id) { category in
                HStack {
                    Image(systemName: category.symbol).foregroundStyle(category.color.color)
                    Text(category.title)
                    Spacer()
                    Text(durationLabel(seconds(for: category)))
                }
                .font(.subheadline)
                .padding(14)
                .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func seconds(for category: ActivityCategory) -> TimeInterval {
        entries.filter { TimeRiver.category(for: $0, in: categories)?.id == category.id }
            .reduce(0) { result, entry in
                result + (interval.map { TimeMath.seconds(entry, in: $0) }
                    ?? entry.duration(at: entry.endedAt ?? .now))
            }
    }
}

private struct GoalRelatedRecordsSection: View {
    let entries: [TimeEntry]
    let categories: [ActivityCategory]
    let subcategories: [ActivitySubcategory]
    let goal: Goal
    let interval: DateInterval?
    @State private var editingEntry: TimeEntry?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("相关记录").font(.headline).foregroundStyle(TimeRiverTheme.ink)
            ForEach(entries, id: \.id) { entry in
                Button { editingEntry = entry } label: {
                    RecordRow(entry: entry,
                        interval: interval ?? DateInterval(
                            start: entry.startedAt, end: entry.endedAt ?? entry.startedAt),
                        category: category(for: entry, in: categories),
                        subcategory: subcategories.first { $0.id == entry.subcategoryID },
                        goal: goal)
                }
                .buttonStyle(RiverPressStyle())
            }
        }
        .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
    }
}

private struct GoalFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    let goal: Goal?
    @State private var title: String
    @State private var subtitle: String
    @State private var color: ColorValue
    @State private var showingSaveError = false

    init(goal: Goal? = nil) {
        self.goal = goal
        _title = State(initialValue: goal?.title ?? "")
        _subtitle = State(initialValue: goal?.subtitle ?? "")
        _color = State(initialValue: goal?.color ?? .mint)
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var hasDuplicateTitle: Bool {
        goals.contains {
            $0.id != goal?.id &&
            $0.title.trimmingCharacters(in: .whitespacesAndNewlines)
                .localizedCaseInsensitiveCompare(trimmedTitle) == .orderedSame
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("目标名称", text: $title)
                    TextField("简短说明（可选）", text: $subtitle)
                } footer: {
                    if hasDuplicateTitle {
                        Text("已有同名目标，请换一个名称。")
                            .foregroundStyle(.red)
                    }
                }
                Picker("颜色", selection: $color) {
                    ForEach(ColorValue.allCases) { value in
                        HStack {
                            Circle().fill(value.color).frame(width: 12, height: 12)
                            Text(value.label)
                        }
                        .tag(value)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(TimeRiverTheme.page)
            .navigationTitle(goal == nil ? "添加目标" : "编辑目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(trimmedTitle.isEmpty || hasDuplicateTitle)
                }
            }
            .alert("无法保存目标", isPresented: $showingSaveError) {
                Button("好", role: .cancel) {}
            } message: {
                Text("请稍后重试。")
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        guard !trimmedTitle.isEmpty, !hasDuplicateTitle else { return }
        if let goal {
            let previousTitle = goal.title
            let previousSubtitle = goal.subtitle
            let previousColor = goal.colorRawValue
            let uniqueLegacyTitle = goals.filter { $0.title == previousTitle }.count == 1
            let linked = entries.filter {
                $0.goalID == goal.id ||
                (uniqueLegacyTitle && $0.goalID == nil && $0.goalTitle == previousTitle)
            }
            let previousLinks = linked.map { ($0, $0.goalID, $0.goalTitle) }
            goal.title = trimmedTitle
            goal.subtitle = subtitle
            goal.colorRawValue = color.rawValue
            for entry in linked {
                entry.goalID = goal.id
                entry.goalTitle = trimmedTitle
            }
            do {
                try modelContext.save()
                dismiss()
            } catch {
                goal.title = previousTitle
                goal.subtitle = previousSubtitle
                goal.colorRawValue = previousColor
                for (entry, id, oldTitle) in previousLinks {
                    entry.goalID = id
                    entry.goalTitle = oldTitle
                }
                showingSaveError = true
            }
        } else {
            let created = Goal(title: trimmedTitle, subtitle: subtitle, color: color)
            modelContext.insert(created)
            do {
                try modelContext.save()
                dismiss()
            } catch {
                modelContext.delete(created)
                showingSaveError = true
            }
        }
    }
}
