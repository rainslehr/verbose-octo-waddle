import AppIntents
import Foundation

// Actions that show up in the Shortcuts app under "Family Timer".

enum TimerIntentError: Error, CustomLocalizedStringResourceConvertible {
    case noTimer
    case noStopwatch

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .noTimer: return "No timer is running."
        case .noStopwatch: return "The stopwatch isn't running."
        }
    }
}

struct StartTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Timer"
    static var description = IntentDescription("Starts a countdown and returns a link you can text to family so they can watch it.")

    @Parameter(title: "Minutes", default: 10, inclusiveRange: (1, 240))
    var minutes: Int

    @Parameter(title: "Label", default: "Timer")
    var label: String

    static var parameterSummary: some ParameterSummary {
        Summary("Start a \(\.$minutes) minute timer called \(\.$label)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<URL> & ProvidesDialog {
        let store = TimerStore.shared
        store.startTimer(duration: TimeInterval(minutes * 60), label: label)
        guard let url = store.timerShareURL else { throw TimerIntentError.noTimer }
        return .result(value: url, dialog: "Started a \(minutes) minute timer.")
    }
}

struct PauseTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Pause Timer"

    @MainActor
    func perform() async throws -> some IntentResult {
        guard TimerStore.shared.timerIsRunning else { throw TimerIntentError.noTimer }
        TimerStore.shared.pauseTimer()
        return .result()
    }
}

struct ResumeTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Resume Timer"
    static var description = IntentDescription("Resumes a paused timer and returns a fresh link with the new end time.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<URL> {
        let store = TimerStore.shared
        store.resumeTimer()
        guard let url = store.timerShareURL else { throw TimerIntentError.noTimer }
        return .result(value: url)
    }
}

struct CancelTimerIntent: AppIntent {
    static var title: LocalizedStringResource = "Cancel Timer"

    @MainActor
    func perform() async throws -> some IntentResult {
        TimerStore.shared.cancelTimer()
        return .result()
    }
}

struct GetTimerLinkIntent: AppIntent {
    static var title: LocalizedStringResource = "Get Timer Link"
    static var description = IntentDescription("Returns the share link for the running timer.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<URL> {
        guard let url = TimerStore.shared.timerShareURL else { throw TimerIntentError.noTimer }
        return .result(value: url)
    }
}

struct StartStopwatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Start Stopwatch"
    static var description = IntentDescription("Starts the stopwatch and returns a link family can watch.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<URL> {
        let store = TimerStore.shared
        store.startStopwatch()
        guard let url = store.stopwatchShareURL else { throw TimerIntentError.noStopwatch }
        return .result(value: url)
    }
}

struct StopStopwatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Stop Stopwatch"
    static var description = IntentDescription("Stops the stopwatch and returns the elapsed time in seconds.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Double> {
        let store = TimerStore.shared
        store.pauseStopwatch()
        return .result(value: store.stopwatchElapsed())
    }
}

struct ResetStopwatchIntent: AppIntent {
    static var title: LocalizedStringResource = "Reset Stopwatch"

    @MainActor
    func perform() async throws -> some IntentResult {
        TimerStore.shared.resetStopwatch()
        return .result()
    }
}

struct FamilyTimerShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartTimerIntent(),
            phrases: ["Start a timer in \(.applicationName)"],
            shortTitle: "Start Timer",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: StartStopwatchIntent(),
            phrases: ["Start the stopwatch in \(.applicationName)"],
            shortTitle: "Start Stopwatch",
            systemImageName: "stopwatch"
        )
        AppShortcut(
            intent: CancelTimerIntent(),
            phrases: ["Cancel the timer in \(.applicationName)"],
            shortTitle: "Cancel Timer",
            systemImageName: "xmark.circle"
        )
    }
}
