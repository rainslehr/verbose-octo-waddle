import ActivityKit
import Foundation

/// What a Live Activity knows about the family timer.
/// Used by the app (to start and update it) and by the widget (to draw it).
struct TimerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Set while the timer is running.
        var endDate: Date?
        /// Set while the timer is paused.
        var pausedRemaining: TimeInterval?
        var duration: TimeInterval
    }

    var timerID: String
    var label: String
    var startedBy: String
}
