import SwiftData
import SwiftUI

struct CategoryManagerView: View {
    @Query(sort: \ActivityCategory.sortOrder) private var categories: [ActivityCategory]
    @Query private var children: [ActivitySubcategory]
    @State private var addingCategory = false
    @State private var childParent: ActivityCategory?

    var body: some View {
        List {
            ForEach(categories, id: \.id) { category in
                Section {
                    ForEach(children.filter { $0.categoryID == category.id }.sorted { $0.title < $1.title }, id: \.id) { child in
                        Text(child.title)
                    }
                    Button("添加子类", systemImage: "plus") { childParent = category }
                } header: {
                    Label(category.title, systemImage: category.symbol)
                        .foregroundStyle(category.color.color)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(TimeRiverTheme.page)
        .navigationTitle("分类")
        .toolbar { Button("添加大类", systemImage: "plus") { addingCategory = true } }
        .sheet(isPresented: $addingCategory) { CategoryFormView() }
        .sheet(item: $childParent) { SubcategoryFormView(category: $0) }
    }
}

private struct CategoryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var categories: [ActivityCategory]
    @State private var title = ""
    @State private var color: ColorValue = .mint
    @State private var symbol = "circle.grid.2x2.fill"
    private let symbols = [
        ("通用", "circle.grid.2x2.fill"), ("工作", "briefcase"), ("学习", "book"),
        ("健康", "heart"), ("自然", "leaf"), ("创作", "paintbrush"),
        ("运动", "figure.walk"), ("音乐", "music.note")
    ]

    var body: some View {
        NavigationStack {
            Form {
                TextField("大类名称", text: $title)
                Picker("图标", selection: $symbol) {
                    ForEach(Array(symbols.enumerated()), id: \.offset) { _, item in
                        Label(item.0, systemImage: item.1).tag(item.1)
                    }
                }
                Picker("颜色", selection: $color) {
                    ForEach(ColorValue.allCases) { value in
                        HStack { Circle().fill(value.color).frame(width: 12, height: 12); Text(value.label) }.tag(value)
                    }
                }
                if categories.contains(where: { $0.title.localizedCaseInsensitiveCompare(title.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }) {
                    Text("这个大类已存在").font(.footnote).foregroundStyle(.red)
                }
            }
            .scrollContentBackground(.hidden)
            .background(TimeRiverTheme.page)
            .navigationTitle("添加大类")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        modelContext.insert(ActivityCategory(title: title.trimmingCharacters(in: .whitespacesAndNewlines), symbol: symbol,
                            color: color, sortOrder: (categories.map(\.sortOrder).max() ?? 0) + 1))
                        try? modelContext.save()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                        categories.contains { $0.title.localizedCaseInsensitiveCompare(title.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame })
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct SubcategoryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var children: [ActivitySubcategory]
    let category: ActivityCategory
    @State private var title = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("子类名称", text: $title)
                if duplicate { Text("这个子类已存在").font(.footnote).foregroundStyle(.red) }
            }
            .scrollContentBackground(.hidden)
            .background(TimeRiverTheme.page)
            .navigationTitle("\(category.title) · 添加子类")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        modelContext.insert(ActivitySubcategory(categoryID: category.id,
                            title: title.trimmingCharacters(in: .whitespacesAndNewlines)))
                        try? modelContext.save()
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || duplicate)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var duplicate: Bool {
        children.contains { $0.categoryID == category.id &&
            $0.title.localizedCaseInsensitiveCompare(title.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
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
