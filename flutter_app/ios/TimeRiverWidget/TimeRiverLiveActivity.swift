import ActivityKit
import SwiftUI
import WidgetKit

// Runner’s Stop action must carry the entry ID.
/// 计时由系统推进，App 进入后台后仍持续更新。
struct TimeRiverLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimeActivityAttributes.self) { context in
            LockScreenActivityCard(attributes: context.attributes)
                .padding(16)
                .activityBackgroundTint(TimeRiverTheme.activityBackground)
                .activitySystemActionForegroundColor(TimeRiverTheme.activityInk)
        } dynamicIsland: { context in
            let tint = activityTint(context.attributes.colorName)
            let startedText = formattedStartedText(context.attributes)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    CategoryBadge(
                        symbol: context.attributes.symbol,
                        tint: tint,
                        size: 34,
                        cornerRadius: 11,
                        iconFont: .subheadline.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StartedAnchor(
                        startedText: startedText,
                        tint: tint,
                        runningLabel: context.attributes.runningLabel)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ExpandedActivityBody(attributes: context.attributes, tint: tint)
                        .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: context.attributes.symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .accessibilityLabel(Text(context.attributes.categoryTitle))
            } compactTrailing: {
                ElapsedClock(startedAt: context.attributes.startedAt, compact: true)
                    .foregroundStyle(tint)
            } minimal: {
                Image(systemName: context.attributes.symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 24, height: 24)
                    .background(tint.opacity(0.18), in: Circle())
                    .accessibilityLabel(Text(context.attributes.runningAccessibility
                        ?? "\(context.attributes.categoryTitle)，正在计时"))
            }
            .keylineTint(tint)
        }
    }
}

/// 灵动岛展开态主体：全宽展示分类与可选目标，底行左右分别是大号走秒与染色结束钮。
private struct ExpandedActivityBody: View {
    let attributes: TimeActivityAttributes
    let tint: Color

    var body: some View {
        let goal = trimmedGoal(attributes.goalTitle)
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text(attributes.categoryTitle)
                    .font(.headline)
                    .foregroundStyle(TimeRiverTheme.activityInk)
                    .lineLimit(1)
                if let goal {
                    GoalPill(title: goal)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            HStack(alignment: .center, spacing: 12) {
                ElapsedClock(startedAt: attributes.startedAt)
                    .foregroundStyle(TimeRiverTheme.activityInk)
                Spacer(minLength: 0)
                StopButton(
                    entryID: attributes.entryID,
                    tint: tint,
                    stopLabel: attributes.stopLabel,
                    stopAccessibility: attributes.stopAccessibility)
            }
        }
    }
}

/// 锁屏卡片：上层清晰说明分类、目标与状态，下层为走秒读数与染色结束钮。
private struct LockScreenActivityCard: View {
    let attributes: TimeActivityAttributes

    var body: some View {
        let tint = activityTint(attributes.colorName)
        let goal = trimmedGoal(attributes.goalTitle)
        let startedText = formattedStartedText(attributes)

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                CategoryBadge(
                    symbol: attributes.symbol,
                    tint: tint,
                    size: 40,
                    cornerRadius: 13,
                    iconFont: .title3.weight(.medium))
                VStack(alignment: .leading, spacing: 3) {
                    Text(attributes.categoryTitle)
                        .font(.headline)
                        .foregroundStyle(TimeRiverTheme.activityInk)
                        .lineLimit(1)
                    Text(goal ?? startedText)
                        .font(.caption)
                        .foregroundStyle(TimeRiverTheme.activitySecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)

                RunningBadge(
                    label: attributes.runningLabel ?? "正在计时",
                    tint: tint)
            }

            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    ElapsedClock(startedAt: attributes.startedAt)
                        .foregroundStyle(TimeRiverTheme.activityInk)
                    if goal != nil {
                        Text(startedText)
                            .font(.caption2)
                            .foregroundStyle(TimeRiverTheme.activitySecondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                StopButton(
                    entryID: attributes.entryID,
                    tint: tint,
                    stopLabel: attributes.stopLabel,
                    stopAccessibility: attributes.stopAccessibility)
            }
        }
    }
}

private struct CategoryBadge: View {
    let symbol: String
    let tint: Color
    let size: CGFloat
    let cornerRadius: CGFloat
    let iconFont: Font

    var body: some View {
        Image(systemName: symbol)
            .font(iconFont)
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .accessibilityHidden(true)
    }
}

private struct StartedAnchor: View {
    let startedText: String
    let tint: Color
    let runningLabel: String?

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
            Text(startedText)
                .font(.caption2.weight(.medium))
                .foregroundStyle(TimeRiverTheme.activitySecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(runningLabel ?? "正在计时")，\(startedText)"))
    }
}

private struct RunningBadge: View {
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tint)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(tint)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.14), in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }
}

private struct GoalPill: View {
    let title: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "target")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(TimeRiverTheme.activitySecondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.caption2)
                .foregroundStyle(TimeRiverTheme.activityInk.opacity(0.88))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(TimeRiverTheme.activityInk.opacity(0.09), in: Capsule())
    }
}

private struct StopButton: View {
    let entryID: UUID
    let tint: Color
    let stopLabel: String?
    let stopAccessibility: String?

    var body: some View {
        Button(intent: FlutterStopRecordingIntent(entryID: entryID)) {
            Label(stopLabel ?? "结束", systemImage: "stop.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(tint.opacity(0.20), in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(tint.opacity(0.36), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel(stopAccessibility ?? "结束计时并保存")
    }
}

private struct ElapsedClock: View {
    let startedAt: Date
    var compact = false

    @ScaledMetric(relativeTo: .title) private var clockWidth = 176

    var body: some View {
        Text(timerInterval: startedAt...startedAt.addingTimeInterval(24 * 3600),
            countsDown: false, showsHours: !compact)
            .font(compact
                ? .system(.caption2, design: .rounded, weight: .semibold)
                : .system(.title, design: .rounded, weight: .semibold))
            .monospacedDigit()
            .multilineTextAlignment(compact ? .trailing : .leading)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            // 系统计时 Text 会吃满提议宽度。显式限制避免挤掉标题、撑宽灵动岛。
            // 紧凑态预留累计分钟 1440:00 的宽度，不依赖创建视图时的时长。
            .frame(
                width: compact ? 52 : min(clockWidth, 210),
                alignment: compact ? .trailing : .leading)
    }
}

private func trimmedGoal(_ goalTitle: String?) -> String? {
    guard let trimmed = goalTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
          !trimmed.isEmpty else {
        return nil
    }
    return trimmed
}

private func formattedStartedText(_ attributes: TimeActivityAttributes) -> String {
    if let startedLabel = attributes.startedLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
       !startedLabel.isEmpty {
        return startedLabel
    }
    return attributes.startedAt.formatted(date: .omitted, time: .shortened)
}

private func activityTint(_ colorName: String) -> Color {
    (ColorValue(rawValue: colorName) ?? .mint).onDarkColor
}

#if DEBUG
private let previewActivity = TimeActivityAttributes(
    entryID: UUID(), categoryTitle: "阅读", symbol: "book.closed",
    colorName: "purple", startedAt: .now.addingTimeInterval(-1603), goalTitle: nil,
    startedLabel: "14:20 开始")

private let previewActivityWithGoal = TimeActivityAttributes(
    entryID: UUID(), categoryTitle: "阅读与整理本周学习笔记", symbol: "book.closed",
    colorName: "mint", startedAt: .now.addingTimeInterval(-36123),
    goalTitle: "今年读完二十四本书并整理读书笔记",
    startedLabel: "04:18 开始")

#Preview("锁屏 · 阅读", as: .content, using: previewActivity) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}

#Preview("灵动岛 · 紧凑", as: .dynamicIsland(.compact), using: previewActivity) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}

#Preview("灵动岛 · 最小", as: .dynamicIsland(.minimal), using: previewActivity) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}

#Preview("灵动岛 · 展开", as: .dynamicIsland(.expanded), using: previewActivity) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}

#Preview("灵动岛 · 展开（长标题与目标）", as: .dynamicIsland(.expanded), using: previewActivityWithGoal) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}

#Preview("锁屏 · 长标题与跨小时", as: .content, using: previewActivityWithGoal) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}
#endif
