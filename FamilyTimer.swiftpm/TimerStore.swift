import Foundation
import UserNotifications

/// Countdown state. While running, `endDate` is set; while paused, `pausedRemaining` is set.
struct TimerState: Codable {
    var label: String = "Timer"
    var duration: TimeInterval = 600
    var endDate: Date? = nil
    var pausedRemaining: TimeInterval? = nil
}

/// Stopwatch state. While running, `startDate` is set; `accumulated` holds time from earlier runs.
struct StopwatchState: Codable {
    var startDate: Date? = nil
    var accumulated: TimeInterval = 0
    var laps: [TimeInterval] = []
}

/// The single source of truth for the app and its Shortcuts actions.
/// Everything is kept on this device in UserDefaults; nothing is sent anywhere.
@MainActor
final class TimerStore: ObservableObject {
    static let shared = TimerStore()

    /// Web page that shows a shared timer live for people who don't have the app.
    static let viewerURL = "https://claude.ai/artifact/VgK6Tjbw55Z5Gzxr5uMEvj"

    @Published private(set) var timer: TimerState { didSet { save(timer, key: "timer") } }
    @Published private(set) var stopwatch: StopwatchState { didSet { save(stopwatch, key: "stopwatch") } }

    private let notificationID = "family-timer-done"

    private init() {
        timer = Self.load("timer") ?? TimerState()
        stopwatch = Self.load("stopwatch") ?? StopwatchState()
    }

    // MARK: Timer

    var timerIsRunning: Bool { timer.endDate != nil }
    var timerIsPaused: Bool { timer.pausedRemaining != nil }
    var timerIsActive: Bool { timerIsRunning || timerIsPaused }

    func timerRemaining(at now: Date = .now) -> TimeInterval {
        if let end = timer.endDate { return max(0, end.timeIntervalSince(now)) }
        if let paused = timer.pausedRemaining { return paused }
        return timer.duration
    }

    func timerIsFinished(at now: Date = .now) -> Bool {
        guard let end = timer.endDate else { return false }
        return end <= now
    }

    func startTimer(duration: TimeInterval, label: String) {
        let clean = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let length = max(1, duration)
        timer = TimerState(
            label: clean.isEmpty ? "Timer" : clean,
            duration: length,
            endDate: Date.now.addingTimeInterval(length),
            pausedRemaining: nil
        )
        requestNotificationPermission()
        scheduleNotification()
    }

    func pauseTimer() {
        guard let end = timer.endDate else { return }
        var next = timer
        next.pausedRemaining = max(0, end.timeIntervalSinceNow)
        next.endDate = nil
        timer = next
        cancelNotification()
    }

    func resumeTimer() {
        guard let remaining = timer.pausedRemaining else { return }
        var next = timer
        next.endDate = Date.now.addingTimeInterval(remaining)
        next.pausedRemaining = nil
        timer = next
        scheduleNotification()
    }

    func cancelTimer() {
        var next = timer
        next.endDate = nil
        next.pausedRemaining = nil
        timer = next
        cancelNotification()
    }

    /// A link to the live web viewer, e.g. …#t-1796091909-600-bath-time
    var timerShareURL: URL? {
        guard let end = timer.endDate else { return nil }
        let endSeconds = Int(end.timeIntervalSince1970.rounded())
        return URL(string: "\(Self.viewerURL)#t-\(endSeconds)-\(Int(timer.duration))-\(Self.slug(timer.label))")
    }

    // MARK: Stopwatch

    var stopwatchIsRunning: Bool { stopwatch.startDate != nil }

    func stopwatchElapsed(at now: Date = .now) -> TimeInterval {
        stopwatch.accumulated + (stopwatch.startDate.map { now.timeIntervalSince($0) } ?? 0)
    }

    func startStopwatch() {
        guard stopwatch.startDate == nil else { return }
        var next = stopwatch
        next.startDate = .now
        stopwatch = next
    }

    func pauseStopwatch() {
        guard let start = stopwatch.startDate else { return }
        var next = stopwatch
        next.accumulated += Date.now.timeIntervalSince(start)
        next.startDate = nil
        stopwatch = next
    }

    func lap() {
        guard stopwatchIsRunning else { return }
        var next = stopwatch
        next.laps.insert(stopwatchElapsed(), at: 0)
        stopwatch = next
    }

    func resetStopwatch() {
        stopwatch = StopwatchState()
    }

    /// A link to the live web viewer, e.g. …#s-1796091909-stopwatch
    var stopwatchShareURL: URL? {
        guard stopwatchIsRunning else { return nil }
        let startSeconds = Int((Date.now.timeIntervalSince1970 - stopwatchElapsed()).rounded())
        return URL(string: "\(Self.viewerURL)#s-\(startSeconds)-stopwatch")
    }

    // MARK: Notifications (local only)

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func scheduleNotification() {
        guard let end = timer.endDate else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])

        let content = UNMutableNotificationContent()
        content.title = "Time's up!"
        content.body = timer.label
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
        center.add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
    }

    private func cancelNotification() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [notificationID])
    }

    // MARK: Helpers

    /// Lowercase ASCII letters and digits joined by hyphens, so the label fits in a link.
    static func slug(_ text: String) -> String {
        let mapped = text.lowercased().map { ch -> String in
            ch.isASCII && (ch.isLetter || ch.isNumber) ? String(ch) : "-"
        }.joined()
        let joined = mapped.split(separator: "-").joined(separator: "-")
        let short = String(joined.prefix(40)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        return short.isEmpty ? "timer" : short
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func load<T: Decodable>(_ key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

/// 9:05, 1:02:03, or with hundredths 0:42.17
func formatClock(_ seconds: TimeInterval, hundredths: Bool = false) -> String {
    let value = hundredths ? max(0, seconds) : max(0, seconds).rounded(.up)
    let whole = Int(value)
    let h = whole / 3600, m = whole / 60 % 60, s = whole % 60
    var out = h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    if hundredths {
        out += String(format: ".%02d", Int(value * 100) % 100)
    }
    return out
}
