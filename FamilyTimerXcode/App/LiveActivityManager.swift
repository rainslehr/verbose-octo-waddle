import ActivityKit
import Foundation

/// Keeps the Live Activity (Lock Screen, Dynamic Island and Apple Watch Smart Stack)
/// in step with the family timer.
@MainActor
enum LiveActivityManager {
    static func sync(with timer: TimerState, isActive: Bool) async {
        let current = Activity<TimerActivityAttributes>.activities

        guard isActive else {
            for activity in current {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
            return
        }

        let state = TimerActivityAttributes.ContentState(
            endDate: timer.endDate,
            pausedRemaining: timer.pausedRemaining,
            duration: timer.duration
        )
        // After the end time the system marks it stale, and the widget shows "Time's up!".
        let content = ActivityContent(state: state, staleDate: timer.endDate)

        if let existing = current.first(where: { $0.attributes.timerID == timer.id }) {
            await existing.update(content)
            for other in current where other.id != existing.id {
                await other.end(nil, dismissalPolicy: .immediate)
            }
            return
        }

        for old in current {
            await old.end(nil, dismissalPolicy: .immediate)
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        let attributes = TimerActivityAttributes(timerID: timer.id, label: timer.label, startedBy: timer.startedBy)
        // iOS only allows this while the app is open, so on other family members' phones the
        // Live Activity appears the next time they open the app. Alerts still arrive either way.
        _ = try? Activity.request(attributes: attributes, content: content, pushType: nil)
    }
}
