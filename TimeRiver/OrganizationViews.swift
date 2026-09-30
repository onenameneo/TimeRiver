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

struct GoalsView: View {
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @Query private var entries: [TimeEntry]
    @State private var addingGoal = false
    @State private var editingGoal: Goal?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    HStack {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("目标").font(.system(.largeTitle, design: .rounded, weight: .bold)).foregroundStyle(TimeRiverTheme.ink)
                            Text("让时间，流向在意的事").font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                        }
                        Spacer()
                        Button { addingGoal = true } label: {
                            Image(systemName: "plus").font(.title3).frame(width: 46, height: 46)
                                .background(TimeRiverTheme.surface, in: Circle())
                        }.accessibilityLabel("添加目标")
                    }.padding(.bottom, 16)
                    if goals.isEmpty {
                        RiverEmptyState(symbol: "flag", title: "一件在意的事", subtitle: "关联记录，慢慢看见投入的时间")
                        Button { addingGoal = true } label: {
                            Text("添加第一个目标").font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity).frame(height: 50)
                                .background(TimeRiverTheme.inset, in: Capsule())
                        }.buttonStyle(RiverPressStyle())
                    }
                    ForEach(goals, id: \.id) { goal in
                        NavigationLink {
                            GoalDetailView(goal: goal)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "flag.fill").font(.system(size: 20))
                                    .foregroundStyle(goal.color.color).frame(width: 48, height: 48)
                                    .background(goal.color.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 17))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(goal.title).font(.headline).foregroundStyle(TimeRiverTheme.ink)
                                    if !goal.subtitle.isEmpty {
                                        Text(goal.subtitle).font(.caption).foregroundStyle(TimeRiverTheme.inkSoft)
                                    }
                                }
                                Spacer()
                                VStack(alignment: .trailing, spacing: 5) {
                                    Text(durationLabel(totalSeconds(for: goal))).font(.subheadline.weight(.semibold)).foregroundStyle(TimeRiverTheme.ink)
                                    Text("累计投入").font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
                                }
                                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(TimeRiverTheme.inkSoft)
                            }
                            .padding(18)
                            .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                        }
                        .buttonStyle(RiverPressStyle())
                    }
                }
                .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 110)
            }
            .scrollIndicators(.hidden)
            .background { AuroraBackground() }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $addingGoal) { GoalFormView() }
        }
    }

    private func totalSeconds(for goal: Goal) -> TimeInterval {
        entries.filter { $0.endedAt != nil &&
            ($0.goalID == goal.id || ($0.goalID == nil && $0.goalTitle == goal.title)) }
            .reduce(0) { $0 + $1.duration(at: $1.endedAt ?? .now) }
    }
}

struct GoalDetailView: View {
    let goal: Goal
    var interval: DateInterval? = nil
    @Query private var entries: [TimeEntry]
    @Query private var categories: [ActivityCategory]
    @Query private var subcategories: [ActivitySubcategory]
    @State private var editingGoal = false
    @State private var editingEntry: TimeEntry?

    private var matching: [TimeEntry] {
        entries.filter { entry in
            guard entry.endedAt != nil,
                  entry.goalID == goal.id || (entry.goalID == nil && entry.goalTitle == goal.title)
            else { return false }
            if let interval { return TimeMath.seconds(entry, in: interval) > 0 }
            return true
        }.sorted { $0.startedAt > $1.startedAt }
    }

    private var allTime: TimeInterval {
        entries.filter { $0.endedAt != nil &&
            ($0.goalID == goal.id || ($0.goalID == nil && $0.goalTitle == goal.title)) }
            .reduce(0) { $0 + $1.duration(at: $1.endedAt ?? .now) }
    }

    private func counted(_ entry: TimeEntry) -> TimeInterval {
        if let interval { return TimeMath.seconds(entry, in: interval) }
        return entry.duration(at: entry.endedAt ?? .now)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(interval == nil ? "累计投入" : "本期投入") \(durationLabel(matching.reduce(0) { $0 + counted($1) }))")
                    .font(.title3.bold()).foregroundStyle(TimeRiverTheme.ink)
                if interval != nil {
                    Text("累计投入 \(durationLabel(allTime))")
                        .font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                }
                if matching.isEmpty { Text("尚无关联记录").foregroundStyle(TimeRiverTheme.inkSoft) }
                if !matching.isEmpty {
                    Text("活动构成").font(.headline).foregroundStyle(TimeRiverTheme.ink).padding(.top, 8)
                    ForEach(categories.filter { category in
                        matching.contains { TimeRiver.category(for: $0, in: categories)?.id == category.id }
                    }, id: \.id) { category in
                        HStack {
                            Image(systemName: category.symbol).foregroundStyle(category.color.color)
                            Text(category.title)
                            Spacer()
                            Text(durationLabel(matching.filter {
                                TimeRiver.category(for: $0, in: categories)?.id == category.id
                            }.reduce(0) { $0 + counted($1) }))
                        }
                        .font(.subheadline).padding(14)
                        .background(TimeRiverTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                    }
                    Text("相关记录").font(.headline).foregroundStyle(TimeRiverTheme.ink).padding(.top, 8)
                }
                ForEach(matching, id: \.id) { entry in
                    Button { editingEntry = entry } label: {
                        RecordRow(entry: entry, interval: interval ?? DateInterval(start: entry.startedAt, end: entry.endedAt ?? entry.startedAt),
                            category: category(for: entry, in: categories),
                            subcategory: subcategories.first { $0.id == entry.subcategoryID }, goal: goal)
                    }
                    .buttonStyle(RiverPressStyle())
                }
            }
            .padding(20)
        }
        .background(TimeRiverTheme.page)
        .navigationTitle(goal.title)
        .toolbar { Button("编辑") { editingGoal = true } }
        .sheet(isPresented: $editingGoal) { GoalFormView(goal: goal) }
        .sheet(item: $editingEntry) { EntryFormView(entry: $0) }
    }
}

private struct GoalFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    let goal: Goal?
    @State private var title: String
    @State private var subtitle: String
    @State private var color: ColorValue

    init(goal: Goal? = nil) {
        self.goal = goal
        _title = State(initialValue: goal?.title ?? "")
        _subtitle = State(initialValue: goal?.subtitle ?? "")
        _color = State(initialValue: goal?.color ?? .mint)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("目标名称", text: $title)
                TextField("简短说明（可选）", text: $subtitle)
                Picker("颜色", selection: $color) {
                    ForEach(ColorValue.allCases) { value in
                        HStack { Circle().fill(value.color).frame(width: 12, height: 12); Text(value.label) }.tag(value)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(TimeRiverTheme.page)
            .navigationTitle(goal == nil ? "添加目标" : "编辑目标")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let goal {
                            goal.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
                            goal.subtitle = subtitle
                            goal.colorRawValue = color.rawValue
                        } else {
                            modelContext.insert(Goal(title: title.trimmingCharacters(in: .whitespacesAndNewlines),
                                subtitle: subtitle, color: color))
                        }
                        try? modelContext.save()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
