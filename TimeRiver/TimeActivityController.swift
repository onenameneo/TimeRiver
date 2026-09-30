import ActivityKit
import Foundation

/// App 侧唯一的实时活动同步点。
///
/// 以「当前是否有进行中的记录」为准做收敛：结束所有不对应这条记录的
/// 活动，缺少时再开一个。开始、停止、编辑结束、重装后重启都走这里，
/// 界面各处不需要各自维护活动状态。
@MainActor
enum TimeActivityController {
    /// 上一次还没跑完的同步。新的同步先取消它。
    ///
    /// 不这样做会有个很难查的竞态：App 冷启动时还没有进行中的记录，
    /// 于是排队一次 `endAll()`；用户紧接着点「开始记录」，活动被建出来，
    /// 而那条按旧状态排队的 `endAll()` 这时才轮到执行，把刚建好的活动
    /// 一起关掉 —— 表现就是「第一次计时的实时活动不出现」。
    private static var pending: Task<Void, Never>?

    static func sync(activeEntry: TimeEntry?, category: ActivityCategory?, goal: Goal?) {
        pending?.cancel()
        pending = Task { await reconcile(activeEntry: activeEntry, category: category, goal: goal) }
    }

    /// 结束全部活动。停止按钮走这条路，不需要先判断哪条是当前记录。
    static func endAll() async {
        pending?.cancel()
        pending = nil
        await end(Activity<TimeActivityAttributes>.activities)
    }

    private static func reconcile(activeEntry: TimeEntry?, category: ActivityCategory?, goal: Goal?) async {
        let activities = Activity<TimeActivityAttributes>.activities

        guard let activeEntry, ActivityAuthorizationInfo().areActivitiesEnabled else {
            await end(activities)
            return
        }
        // 结束时换记录或重复启动遗留的活动，避免同时挂着两条。
        await end(activities.filter {
            $0.attributes.entryID != activeEntry.id ||
                $0.attributes.interactionVersion != TimeActivityAttributes.currentInteractionVersion
        })
        guard !Task.isCancelled else { return }
        guard !Activity<TimeActivityAttributes>.activities.contains(where: {
            $0.attributes.entryID == activeEntry.id &&
                $0.attributes.interactionVersion == TimeActivityAttributes.currentInteractionVersion
        })
        else { return }

        let attributes = TimeActivityAttributes(
            entryID: activeEntry.id,
            categoryTitle: category?.title ?? activeEntry.title,
            symbol: category?.symbol ?? activeEntry.kind.symbol,
            colorName: (category?.color ?? activeEntry.kind.color).rawValue,
            startedAt: activeEntry.startedAt,
            goalTitle: goal?.title ?? activeEntry.goalTitle)
        do {
            _ = try Activity.request(attributes: attributes,
                content: ActivityContent(state: .init(), staleDate: nil))
        } catch {
            // 用户在系统设置里关掉了实时活动，或系统限制了数量。
            // 这只是少了一个入口，记录本身不受影响。
        }
    }

    /// 逐个结束，每轮都看一眼有没有新同步插进来；被取消就立刻停手，
    /// 把剩下的活动留给新一轮决定。
    private static func end(_ activities: [Activity<TimeActivityAttributes>]) async {
        for activity in activities {
            if Task.isCancelled { return }
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
