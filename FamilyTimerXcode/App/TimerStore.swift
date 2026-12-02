import Foundation
import UserNotifications

/// The family countdown. While running, `endDate` is set; while paused, `pausedRemaining` is set.
struct TimerState: Codable, Equatable {
    var id: String = ""
    var label: String = "Timer"
    var duration: TimeInterval = 600
    var endDate: Date? = nil
    var pausedRemaining: TimeInterval? = nil
    var startedBy: String = ""
    /// When this timer was last started, paused, resumed or stopped. The newest change wins.
    var changedAt: Date = .distantPast
}

/// The stopwatch stays on this device only.
struct StopwatchState: Codable {
    var startDate: Date? = nil
    var accumulated: TimeInterval = 0
    var laps: [TimeInterval] = []
}

/// The single source of truth for the app and its Shortcuts actions.
@MainActor
final class TimerStore: ObservableObject {
    static let shared = TimerStore()

    /// Web page that shows a shared timer live for people who don't have the app.
    static let viewerURL = "https://claude.ai/artifact/VgK6Tjbw55Z5Gzxr5uMEvj"

    /// A finished timer stays on screen as "Time's up!" for this long, then the app goes back to idle.
    private static let finishedGrace: TimeInterval = 30 * 60

    @Published private(set) var timer: TimerState { didSet { save(timer, key: "timer") } }
    @Published private(set) var stopwatch: StopwatchState { didSet { save(stopwatch, key: "stopwatch") } }
    @Published private(set) var familyCode: String? {
        didSet { UserDefaults.standard.set(familyCode, forKey: "familyCode") }
    }
    /// The watch-only code to give kids. Known on parents' devices only.
    @Published private(set) var viewerCode: String {
        didSet { UserDefaults.standard.set(viewerCode, forKey: "viewerCode") }
    }
    /// True on a device that joined with the watch-only code: it can see timers but not change them.
    @Published private(set) var isViewer: Bool {
        didSet { UserDefaults.standard.set(isViewer, forKey: "isViewer") }
    }
    @Published var myName: String {
        didSet { UserDefaults.standard.set(myName, forKey: "myName") }
    }
    @Published private(set) var syncStatus = ""
    @Published private(set) var isWorking = false

    /// The most recent upload to iCloud. Shortcuts actions wait for it before finishing.
    private(set) var lastPublish: Task<Void, Never>?

    private let notificationID = "family-timer-done"

    private init() {
        timer = Self.load("timer") ?? TimerState()
        stopwatch = Self.load("stopwatch") ?? StopwatchState()
        familyCode = UserDefaults.standard.string(forKey: "familyCode")
        viewerCode = UserDefaults.standard.string(forKey: "viewerCode") ?? ""
        isViewer = UserDefaults.standard.bool(forKey: "isViewer")
        myName = UserDefaults.standard.string(forKey: "myName") ?? ""
    }

    private var who: String {
        let name = myName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Someone" : name
    }

    /// Whether this device may start, pause, resume or stop the family timer.
    var canControl: Bool { !isViewer }

    // MARK: Timer state

    var timerIsRunning: Bool {
        guard let end = timer.endDate else { return false }
        return end > Date.now.addingTimeInterval(-Self.finishedGrace)
    }
    var timerIsPaused: Bool { timer.pausedRemaining != nil }
    var timerIsActive: Bool { timerIsRunning || timerIsPaused }

    func timerRemaining(at now: Date = .now) -> TimeInterval {
        if let end = timer.endDate { return max(0, end.timeIntervalSince(now)) }
        if let paused = timer.pausedRemaining { return paused }
        return timer.duration
    }

    func timerIsFinished(at now: Date = .now) -> Bool {
        guard timerIsRunning, let end = timer.endDate else { return false }
        return end <= now
    }

    // MARK: Timer actions (shared with the family)

    func startTimer(duration: TimeInterval, label: String) {
        guard canControl else { return }
        let clean = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let length = max(1, duration)
        timer = TimerState(
            id: UUID().uuidString,
            label: clean.isEmpty ? "Timer" : clean,
            duration: length,
            endDate: Date.now.addingTimeInterval(length),
            pausedRemaining: nil,
            startedBy: who,
            changedAt: .now
        )
        requestNotificationPermission()
        timerChanged(message: "\(who) started \(timer.label) · \(Self.minutesText(length))")
    }

    func pauseTimer() {
        guard canControl, let end = timer.endDate, end > .now else { return }
        var next = timer
        next.pausedRemaining = end.timeIntervalSinceNow
        next.endDate = nil
        next.changedAt = .now
        timer = next
        timerChanged(message: "\(who) paused \(timer.label)")
    }

    func resumeTimer() {
        guard canControl, let remaining = timer.pausedRemaining else { return }
        var next = timer
        next.endDate = Date.now.addingTimeInterval(remaining)
        next.pausedRemaining = nil
        next.changedAt = .now
        timer = next
        timerChanged(message: "\(who) resumed \(timer.label) · \(Self.minutesText(remaining)) left")
    }

    func cancelTimer() {
        guard canControl, timerIsActive else { return }
        var next = timer
        next.endDate = nil
        next.pausedRemaining = nil
        next.changedAt = .now
        timer = next
        timerChanged(message: "\(who) stopped \(timer.label)")
    }

    /// Clears a finished timer on this device only, without alerting the family.
    func dismissFinished() {
        var next = timer
        next.endDate = nil
        next.pausedRemaining = nil
        timer = next
        applyLocally()
    }

    /// Updates this device's alerts and Live Activity, then sends the change to the family.
    private func timerChanged(message: String) {
        applyLocally()
        guard let code = familyCode, canControl else { return }
        let snapshot = timer
        let viewer = viewerCode
        lastPublish = Task {
            do {
                try await FamilySync.save(snapshot, code: code, viewerCode: viewer, message: message)
                syncStatus = "Shared with your family"
            } catch {
                syncStatus = "Couldn't share with your family: \(error.localizedDescription)"
            }
        }
    }

    private func applyLocally() {
        scheduleNotification()
        let snapshot = timer
        let active = timerIsActive
        Task { await LiveActivityManager.sync(with: snapshot, isActive: active) }
    }

    /// Fetches the family timer from iCloud and uses it if it's newer than what this device has.
    func refreshFromCloud() async {
        guard let code = familyCode else { return }
        do {
            let remote = try await FamilySync.fetch(code: code)
            if !isViewer, let remoteViewerCode = remote?.viewerCode, !remoteViewerCode.isEmpty {
                viewerCode = remoteViewerCode
            }
            if let remote, remote.timer.changedAt > timer.changedAt {
                timer = remote.timer
                applyLocally()
            } else {
                // Make sure the Live Activity exists now that the app is open.
                applyLocally()
            }
            syncStatus = "Up to date"
        } catch {
            syncStatus = "Couldn't reach iCloud: \(error.localizedDescription)"
        }
    }

    var timerShareURL: URL? {
        guard let end = timer.endDate, timerIsRunning else { return nil }
        let endSeconds = Int(end.timeIntervalSince1970.rounded())
        return URL(string: "\(Self.viewerURL)#t-\(endSeconds)-\(Int(timer.duration))-\(Self.slug(timer.label))")
    }

    // MARK: Family

    /// Makes a new family with a parent code and a watch-only code.
    func createFamily() async {
        isWorking = true
        defer { isWorking = false }
        let code = Self.makeCode()
        let watchOnly = Self.makeCode()
        var start = timer
        start.changedAt = .now
        do {
            try await FamilySync.save(start, code: code, viewerCode: watchOnly, message: "\(who) created the family timer")
            try await FamilySync.saveViewer(viewerCode: watchOnly, familyCode: code)
            try await FamilySync.subscribe(code: code)
            timer = start
            familyCode = code
            viewerCode = watchOnly
            isViewer = false
            requestNotificationPermission()
            syncStatus = "Family created. Share the code with your family."
        } catch {
            syncStatus = "Couldn't create the family: \(error.localizedDescription)"
        }
    }

    func joinFamily(code raw: String) async {
        let code = raw.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        guard !code.isEmpty else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            // A parent code finds the family directly. A watch-only code points to it.
            var familyCode = code
            var joiningAsViewer = false
            var found = try await FamilySync.fetch(code: code)
            if found == nil, let parentCode = try await FamilySync.familyCode(forViewerCode: code) {
                familyCode = parentCode
                joiningAsViewer = true
                found = try await FamilySync.fetch(code: parentCode)
            }
            guard let family = found else {
                syncStatus = "No family found with the code \(code). Check it and try again."
                return
            }
            try await FamilySync.subscribe(code: familyCode)
            self.familyCode = familyCode
            isViewer = joiningAsViewer
            viewerCode = joiningAsViewer ? "" : family.viewerCode
            timer = family.timer
            applyLocally()
            requestNotificationPermission()
            syncStatus = joiningAsViewer
                ? "You joined the family timer. You'll see every timer and get its alerts."
                : "You joined the family timer as a parent."
        } catch {
            syncStatus = "Couldn't join: \(error.localizedDescription)"
        }
    }

    func leaveFamily() {
        guard let code = familyCode else { return }
        familyCode = nil
        viewerCode = ""
        isViewer = false
        syncStatus = ""
        Task { await FamilySync.unsubscribe(code: code) }
    }

    // MARK: Stopwatch (this device only)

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

    var stopwatchShareURL: URL? {
        guard stopwatchIsRunning else { return nil }
        let startSeconds = Int((Date.now.timeIntervalSince1970 - stopwatchElapsed()).rounded())
        return URL(string: "\(Self.viewerURL)#s-\(startSeconds)-stopwatch")
    }

    // MARK: Notifications (set on each device)

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func scheduleNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [notificationID])
        guard let end = timer.endDate, end > .now else { return }

        let content = UNMutableNotificationContent()
        content.title = "Time's up!"
        content.body = timer.startedBy.isEmpty ? timer.label : "\(timer.label) (set by \(timer.startedBy))"
        content.sound = .default
        content.interruptionLevel = .timeSensitive

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false)
        center.add(UNNotificationRequest(identifier: notificationID, content: content, trigger: trigger))
    }

    // MARK: Helpers

    static func minutesText(_ seconds: TimeInterval) -> String {
        let minutes = Int((seconds / 60).rounded())
        return minutes < 1 ? "\(Int(seconds)) sec" : "\(minutes) min"
    }

    /// Six letters and digits that are easy to read aloud (no 0/O or 1/I).
    static func makeCode() -> String {
        let characters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<6).map { _ in characters.randomElement()! })
    }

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
