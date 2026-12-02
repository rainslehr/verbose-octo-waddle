import SwiftUI

@MainActor
struct ContentView: View {
    @ObservedObject private var store = TimerStore.shared

    var body: some View {
        TabView {
            TimerScreen(store: store)
                .tabItem { Label("Timer", systemImage: "timer") }
            StopwatchScreen(store: store)
                .tabItem { Label("Stopwatch", systemImage: "stopwatch") }
            FamilyScreen(store: store)
                .tabItem { Label("Family", systemImage: "person.3.fill") }
        }
    }
}

// MARK: - Timer

struct TimerScreen: View {
    @ObservedObject var store: TimerStore
    @State private var minutes = 10
    @State private var label = ""

    private let presets = [1, 5, 10, 15, 20, 30, 45, 60]

    var body: some View {
        NavigationStack {
            ScrollView {
                TimelineView(.periodic(from: .now, by: 0.25)) { context in
                    let now = context.date
                    let active = store.timerIsActive
                    let finished = store.timerIsFinished(at: now)
                    let total = active ? store.timer.duration : TimeInterval(minutes * 60)
                    let remaining = active ? store.timerRemaining(at: now) : total
                    let icon = TimerIcon.match(active ? store.timer.label : label)

                    VStack(spacing: 28) {
                        ZStack {
                            Ring(progress: total > 0 ? remaining / total : 0,
                                 color: finished ? .pink : icon.color)
                            VStack(spacing: 6) {
                                Image(systemName: icon.symbol)
                                    .font(.system(size: 60, weight: .semibold))
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(finished ? Color.pink : icon.color)
                                    .accessibilityHidden(true)
                                Text(finished ? "Time's up!" : formatClock(remaining))
                                    .font(.system(size: 56, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.4)
                                Text(active ? store.timer.label : "Ready")
                                    .font(.title3)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                                if active && !store.timer.startedBy.isEmpty {
                                    Text((store.timerIsPaused ? "Paused · set by " : "Set by ") + store.timer.startedBy)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(44)
                        }
                        .frame(maxWidth: 380)
                        .aspectRatio(1, contentMode: .fit)

                        if store.canControl {
                            if !active {
                                setup
                            }
                            controls(finished: finished)
                        } else if finished {
                            Button("Done") { store.dismissFinished() }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                        } else if !active {
                            Text("No timer right now. When a parent starts one, it shows up here.")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 420)
                        }

                        if store.familyCode == nil {
                            Text("Only on this device. Set up your family in the Family tab to share timers.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        } else if !store.syncStatus.isEmpty {
                            Text(store.syncStatus)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle("Timer")
            .toolbar {
                if let url = store.timerShareURL {
                    ShareLink(item: url,
                              subject: Text(store.timer.label),
                              message: Text("\(store.timer.label): watch the countdown here")) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }

    private var setup: some View {
        VStack(spacing: 16) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 10)], spacing: 10) {
                ForEach(presets, id: \.self) { value in
                    Button("\(value) min") { minutes = value }
                        .buttonStyle(.bordered)
                        .tint(value == minutes ? Color.teal : Color.gray)
                }
            }
            Stepper("\(minutes) minute\(minutes == 1 ? "" : "s")", value: $minutes, in: 1...240)
            TextField("What's it for? (optional)", text: $label)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.done)
        }
        .frame(maxWidth: 480)
    }

    @ViewBuilder
    private func controls(finished: Bool) -> some View {
        HStack(spacing: 14) {
            if finished {
                Button("Done") { store.dismissFinished() }
                    .buttonStyle(.bordered)
                Button("Again") {
                    store.startTimer(duration: store.timer.duration, label: store.timer.label)
                }
                .buttonStyle(.borderedProminent)
            } else if store.timerIsRunning {
                Button("Cancel", role: .destructive) { store.cancelTimer() }
                    .buttonStyle(.bordered)
                Button("Pause") { store.pauseTimer() }
                    .buttonStyle(.borderedProminent)
            } else if store.timerIsPaused {
                Button("Cancel", role: .destructive) { store.cancelTimer() }
                    .buttonStyle(.bordered)
                Button("Resume") { store.resumeTimer() }
                    .buttonStyle(.borderedProminent)
            } else {
                Button("Start") {
                    store.startTimer(duration: TimeInterval(minutes * 60), label: label)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .controlSize(.large)
        .font(.title3.weight(.semibold))
    }
}

// MARK: - Stopwatch

struct StopwatchScreen: View {
    @ObservedObject var store: TimerStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TimelineView(.periodic(from: .now, by: 0.05)) { context in
                        let elapsed = store.stopwatchElapsed(at: context.date)
                        ZStack {
                            Ring(progress: elapsed.truncatingRemainder(dividingBy: 60) / 60, color: .teal)
                            Text(formatClock(elapsed, hundredths: true))
                                .font(.system(size: 56, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.4)
                                .padding(44)
                        }
                        .frame(maxWidth: 380)
                        .aspectRatio(1, contentMode: .fit)
                        .frame(maxWidth: .infinity)
                    }
                    .listRowBackground(Color.clear)

                    HStack(spacing: 14) {
                        if store.stopwatchIsRunning {
                            Button("Lap") { store.lap() }
                                .buttonStyle(.bordered)
                            Button("Stop") { store.pauseStopwatch() }
                                .buttonStyle(.borderedProminent)
                                .tint(.pink)
                        } else {
                            Button("Reset") { store.resetStopwatch() }
                                .buttonStyle(.bordered)
                                .disabled(store.stopwatchElapsed() == 0)
                            Button("Start") { store.startStopwatch() }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    .controlSize(.large)
                    .font(.title3.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                if !store.stopwatch.laps.isEmpty {
                    Section("Laps") {
                        ForEach(Array(store.stopwatch.laps.enumerated()), id: \.offset) { index, time in
                            HStack {
                                Text("Lap \(store.stopwatch.laps.count - index)")
                                Spacer()
                                Text(formatClock(time, hundredths: true))
                                    .monospacedDigit()
                            }
                        }
                    }
                }
            }
            .navigationTitle("Stopwatch")
            .toolbar {
                if let url = store.stopwatchShareURL {
                    ShareLink(item: url, message: Text("Watch my stopwatch here")) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
    }
}

// MARK: - Family

struct FamilyScreen: View {
    @ObservedObject var store: TimerStore
    @State private var joinCode = ""
    @State private var confirmLeave = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("For example Mom, Dad or Quinlan", text: $store.myName)
                        .textInputAutocapitalization(.words)
                } header: {
                    Text("Your name")
                } footer: {
                    Text("Shown to your family, as in \"Mom started Bath time\".")
                }

                if store.familyCode != nil && store.isViewer {
                    Section {
                        Label("You can see the family's timers and get their alerts.", systemImage: "eye.fill")
                    } header: {
                        Text("Watching")
                    }
                } else if let code = store.familyCode {
                    Section {
                        Text(code)
                            .font(.system(size: 44, weight: .bold, design: .monospaced))
                            .frame(maxWidth: .infinity)
                            .textSelection(.enabled)
                        ShareLink(item: "Join our Family Timer as a parent: open the app, go to Family, and enter the code \(code)") {
                            Label("Send to a parent", systemImage: "square.and.arrow.up")
                        }
                    } header: {
                        Text("Parent code")
                    } footer: {
                        Text("Can start, pause and stop timers. Only give this to grown-ups.")
                    }
                    if !store.viewerCode.isEmpty {
                        Section {
                            Text(store.viewerCode)
                                .font(.system(size: 44, weight: .bold, design: .monospaced))
                                .frame(maxWidth: .infinity)
                                .textSelection(.enabled)
                            ShareLink(item: "Join our Family Timer: open the app, go to Family, and enter the code \(store.viewerCode)") {
                                Label("Send to a kid", systemImage: "square.and.arrow.up")
                            }
                        } header: {
                            Text("Watch-only code")
                        } footer: {
                            Text("Sees every timer and gets every alert, but can't change anything.")
                        }
                    }
                }
                if store.familyCode != nil {
                    Section {
                        Button("Leave this family", role: .destructive) { confirmLeave = true }
                    } footer: {
                        Text("Everyone with this code sees the same timer and gets its alerts.")
                    }
                } else {
                    Section {
                        Button {
                            Task { await store.createFamily() }
                        } label: {
                            Label("Create a family", systemImage: "plus.circle.fill")
                        }
                        .disabled(store.isWorking)
                    } header: {
                        Text("First person")
                    } footer: {
                        Text("Do this on one phone only. You'll get a code to send to everyone else.")
                    }
                    Section {
                        TextField("Family code", text: $joinCode)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .font(.system(.title3, design: .monospaced))
                        Button("Join") {
                            Task { await store.joinFamily(code: joinCode) }
                        }
                        .disabled(joinCode.count < 6 || store.isWorking)
                    } header: {
                        Text("Everyone else")
                    }
                }

                if store.isWorking {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                }

                if !store.syncStatus.isEmpty {
                    Section {
                        Text(store.syncStatus)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Family")
            .confirmationDialog("Leave this family?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("Leave", role: .destructive) { store.leaveFamily() }
            } message: {
                Text("You'll stop seeing the family's timers until you join again with the code.")
            }
        }
    }
}

// MARK: - Ring

struct Ring: View {
    var progress: Double
    var color: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.18), lineWidth: 22)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: 22, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(11)
    }
}
