import ActivityKit
import SwiftUI
import WidgetKit

/// The live countdown on the iPhone Lock Screen, in the Dynamic Island,
/// and in the Apple Watch Smart Stack.
struct TimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TimerActivityAttributes.self) { context in
            TimerActivityView(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: TimerIcon.match(context.attributes.label).symbol)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(TimerIcon.match(context.attributes.label).color)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountdownText(state: context.state, isStale: context.isStale)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .frame(maxWidth: 130, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.label)
                        .font(.headline)
                        .lineLimit(1)
                }
            } compactLeading: {
                Image(systemName: TimerIcon.match(context.attributes.label).symbol)
                    .foregroundStyle(TimerIcon.match(context.attributes.label).color)
            } compactTrailing: {
                CountdownText(state: context.state, isStale: context.isStale)
                    .monospacedDigit()
                    .frame(maxWidth: 56)
            } minimal: {
                Image(systemName: TimerIcon.match(context.attributes.label).symbol)
                    .foregroundStyle(TimerIcon.match(context.attributes.label).color)
            }
        }
        // .small is the Apple Watch Smart Stack.
        .supplementalActivityFamilies([.small])
    }
}

struct TimerActivityView: View {
    let context: ActivityViewContext<TimerActivityAttributes>
    @Environment(\.activityFamily) private var family

    var body: some View {
        switch family {
        case .small:
            WatchCountdownView(context: context)
        default:
            LockScreenCountdownView(context: context)
        }
    }
}

/// Apple Watch: the picture large, the countdown on top of it in bold white.
struct WatchCountdownView: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        let icon = TimerIcon.match(context.attributes.label)
        ZStack {
            Image(systemName: icon.symbol)
                .resizable()
                .scaledToFit()
                .foregroundStyle(icon.color)
                .opacity(0.5)
                .padding(4)
            CountdownText(state: context.state, isStale: context.isStale)
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 2)
                .shadow(color: .black, radius: 4)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .activityBackgroundTint(Color.black)
    }
}

/// iPhone Lock Screen banner.
struct LockScreenCountdownView: View {
    let context: ActivityViewContext<TimerActivityAttributes>

    var body: some View {
        let icon = TimerIcon.match(context.attributes.label)
        let state = context.state
        HStack(spacing: 14) {
            Image(systemName: icon.symbol)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(icon.color)
                .frame(width: 52)

            VStack(alignment: .leading, spacing: 6) {
                Text(context.attributes.label)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text((state.endDate == nil ? "Paused · set by " : "Set by ") + context.attributes.startedBy)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
                if let end = state.endDate, !context.isStale, end > .now {
                    ProgressView(timerInterval: end.addingTimeInterval(-state.duration)...end, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .tint(icon.color)
                } else if let paused = state.pausedRemaining {
                    ProgressView(value: max(0, min(1, paused / max(1, state.duration))))
                        .tint(icon.color)
                }
            }

            Spacer(minLength: 8)

            CountdownText(state: state, isStale: context.isStale)
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 130, alignment: .trailing)
        }
        .padding(16)
        .activityBackgroundTint(Color.black.opacity(0.8))
        .activitySystemActionForegroundColor(.white)
    }
}

/// Counts down by itself (the system updates it every second), or shows the paused time.
struct CountdownText: View {
    let state: TimerActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if let end = state.endDate {
            if isStale || end <= Date() {
                Text("Time's up!")
            } else {
                Text(timerInterval: Date()...end, countsDown: true)
            }
        } else {
            Text(formatClock(state.pausedRemaining ?? state.duration))
        }
    }
}
