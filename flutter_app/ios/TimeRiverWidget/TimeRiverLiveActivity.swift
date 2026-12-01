import ActivityKit
import SwiftUI
import WidgetKit

// Runner’s Stop action must carry the entry ID.
/// 计时由系统推进，App 进入后台后仍持续更新。
struct TimeRiverLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimeActivityAttributes.self) { context in
            ActivityCard(attributes: context.attributes)
                .padding(16)
                .activityBackgroundTint(TimeRiverTheme.activityBackground)
                .activitySystemActionForegroundColor(TimeRiverTheme.activityInk)
        } dynamicIsland: { context in
            let tint = activityTint(context.attributes.colorName)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.runningLabel ?? "正在计时",
                        systemImage: "record.circle")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(tint)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text("Time River")
                        .font(.caption)
                        .foregroundStyle(TimeRiverTheme.activitySecondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ActivityCard(attributes: context.attributes)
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
                    .foregroundStyle(tint)
                    .accessibilityLabel(Text(context.attributes.runningAccessibility
                        ?? "\(context.attributes.categoryTitle)，正在计时"))
            }
            .keylineTint(tint)
        }
    }
}

/// 上层说明正在记录什么，下层给时长和动作各自稳定的空间。
private struct ActivityCard: View {
    let attributes: TimeActivityAttributes

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ActivityHeading(categoryTitle: attributes.categoryTitle,
                goalTitle: attributes.goalTitle, symbol: attributes.symbol,
                runningLabel: attributes.runningLabel,
                tint: activityTint(attributes.colorName))
            HStack(spacing: 12) {
                ActivityTiming(
                    startedAt: attributes.startedAt,
                    startedLabel: attributes.startedLabel)
                Spacer(minLength: 0)
                StopButton(entryID: attributes.entryID,
                    stopLabel: attributes.stopLabel,
                    stopAccessibility: attributes.stopAccessibility)
            }
        }
    }
}

private struct ActivityTiming: View {
    let startedAt: Date
    let startedLabel: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ElapsedClock(startedAt: startedAt)
                .foregroundStyle(TimeRiverTheme.activityInk)
            Text(startedLabel
                ?? startedAt.formatted(date: .omitted, time: .shortened))
                .font(.caption2)
                .foregroundStyle(TimeRiverTheme.activitySecondary)
                .lineLimit(1)
        }
    }
}

private struct ActivityHeading: View {
    let categoryTitle: String
    let goalTitle: String?
    let symbol: String
    let runningLabel: String?
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.title3.weight(.medium))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.16), in: RoundedRectangle(cornerRadius: 13))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(categoryTitle)
                    .font(.headline)
                    .foregroundStyle(TimeRiverTheme.activityInk)
                    .lineLimit(1)
                if let goalTitle, !goalTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(goalTitle)
                        .font(.caption)
                        .foregroundStyle(TimeRiverTheme.activitySecondary)
                        .lineLimit(1)
                } else {
                    Text(runningLabel ?? "正在计时")
                        .font(.caption)
                        .foregroundStyle(tint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            Image(systemName: "waveform")
                .font(.subheadline)
                .foregroundStyle(tint)
                .accessibilityLabel(runningLabel ?? "正在计时")
        }
    }
}

private struct StopButton: View {
    let entryID: UUID
    let stopLabel: String?
    let stopAccessibility: String?

    var body: some View {
        Button(intent: FlutterStopRecordingIntent(entryID: entryID)) {
            Label(stopLabel ?? "结束", systemImage: "stop.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TimeRiverTheme.activityInk)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(TimeRiverTheme.activityControl, in: Capsule())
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
                : .system(.title, design: .rounded, weight: .medium))
            .monospacedDigit()
            .multilineTextAlignment(compact ? .trailing : .leading)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            // 系统计时 Text 会吃满提议宽度。显式限制避免挤掉标题、撑宽灵动岛。
            // 紧凑态预留累计分钟 1440:00 的宽度，不依赖创建视图时的时长。
            .frame(width: compact ? 52 : min(clockWidth, 210), alignment: .leading)
    }
}

private func activityTint(_ colorName: String) -> Color {
    (ColorValue(rawValue: colorName) ?? .mint).onDarkColor
}

#if DEBUG
private let previewActivity = TimeActivityAttributes(
    entryID: UUID(), categoryTitle: "阅读", symbol: "book.closed",
    colorName: "purple", startedAt: .now.addingTimeInterval(-223), goalTitle: nil)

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

#Preview("灵动岛 · 展开", as: .dynamicIsland(.expanded), using: previewActivity) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}

#Preview("锁屏 · 长标题与跨小时", as: .content, using: TimeActivityAttributes(
    entryID: UUID(), categoryTitle: "阅读与整理本周学习笔记", symbol: "book.closed",
    colorName: "purple", startedAt: .now.addingTimeInterval(-36123),
    goalTitle: "今年读完二十四本书并整理读书笔记")) {
    TimeRiverLiveActivity()
} contentStates: {
    TimeActivityAttributes.ContentState()
}
#endif
