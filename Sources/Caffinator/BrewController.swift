import AppKit
import Foundation

/// The `caffeinate` assertion flags the user can switch on and off.
enum KeepAwake: String, CaseIterable, Identifiable {
    case display = "d"
    case idle = "i"
    case disk = "m"
    case system = "s"
    case user = "u"

    var id: String { rawValue }
    var flag: String { "-\(rawValue)" }

    var title: String {
        switch self {
        case .display: return "Display"
        case .idle: return "System Idle Sleep"
        case .disk: return "Hard Disk"
        case .system: return "System Sleep"
        case .user: return "Declare User Active"
        }
    }

    var shortTitle: String {
        switch self {
        case .display: return "Display"
        case .idle: return "Idle"
        case .disk: return "Disk"
        case .system: return "AC"
        case .user: return "User"
        }
    }

    var detail: String {
        switch self {
        case .display: return "Keep the screen on"
        case .idle: return "Don't sleep when nobody is typing"
        case .disk: return "Keep disks from idling"
        case .system: return "Never sleep while plugged in"
        case .user: return "Act as if someone is using the Mac"
        }
    }

    var symbol: String {
        switch self {
        case .display: return "display"
        case .idle: return "moon.zzz"
        case .disk: return "internaldrive"
        case .system: return "powerplug"
        case .user: return "person.fill"
        }
    }
}

/// Runs a `BrewSession` for real: owns the `caffeinate` child process and the
/// ticker that notices when the session runs out.
@MainActor
final class BrewController: ObservableObject {
    /// What the UI shows. Changes at most once a minute while brewing.
    @Published private(set) var reading: BrewSession.Reading
    /// Which kinds of sleep to prevent. Saved between launches.
    @Published private(set) var keepAwake: Set<KeepAwake>

    private static let keepAwakeKey = "keepAwakeFlags"
    private static let defaultKeepAwake: Set<KeepAwake> = [.display, .idle]

    private var session = BrewSession()
    private var process: Process?
    private var ticker: Timer?
    private var willTerminateObserver: NSObjectProtocol?

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.keepAwakeKey) ?? ""
        let flags = Set(saved.compactMap { KeepAwake(rawValue: String($0)) })
        keepAwake = flags.isEmpty ? Self.defaultKeepAwake : flags
        reading = session.reading(at: Date())

        // Don't leave an orphaned caffeinate behind when the app quits.
        willTerminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopProcess() }
        }
    }

    /// For design snapshots: shows a session without running caffeinate.
    convenience init(preview session: BrewSession) {
        self.init()
        self.session = session
        refresh(at: Date())
    }

    /// Adds 30 minutes on top of whatever is left.
    func brewCup() {
        let now = Date()
        guard session.brew(at: now) else { return }
        start(at: now)
    }

    func pourOutAll() {
        stopProcess()
        session.pourOut()
        refresh(at: Date())
    }

    /// Turns one flag on or off. At least one stays on. A running brew is
    /// restarted with the new flags and the time it has left.
    func setKeepAwake(_ option: KeepAwake, _ on: Bool) {
        var updated = keepAwake
        if on { updated.insert(option) } else { updated.remove(option) }
        guard !updated.isEmpty, updated != keepAwake else { return }

        keepAwake = updated
        let saved = KeepAwake.allCases.filter(updated.contains).map(\.rawValue).joined()
        UserDefaults.standard.set(saved, forKey: Self.keepAwakeKey)

        // Read the time now, not from the last tick, so a session that has
        // just run out is not restarted.
        let now = Date()
        if session.timeLeft(at: now) > 0 {
            start(at: now)
        }
    }

    // MARK: - Process handling

    private func start(at now: Date) {
        refresh(at: now)
        restartProcess(seconds: session.timeLeft(at: now))
        startTicker()
    }

    private func refresh(at now: Date) {
        let latest = session.reading(at: now)
        if latest != reading { reading = latest }
    }

    private func restartProcess(seconds: TimeInterval) {
        stopProcess()

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        // The chosen assertion flags, then -t for the length and -w to tie it
        // to this app so it also exits if the app crashes or is force-killed.
        let flags = KeepAwake.allCases.filter(keepAwake.contains).map(\.flag)
        proc.arguments = flags + [
            "-t", String(max(1, Int(seconds.rounded(.up)))),
            "-w", String(ProcessInfo.processInfo.processIdentifier),
        ]
        proc.terminationHandler = { [weak self, weak proc] _ in
            Task { @MainActor in self?.processExited(proc) }
        }

        do {
            try proc.run()
            process = proc
        } catch {
            session.pourOut()
            stopTicker()
            refresh(at: Date())
        }
    }

    private func processExited(_ exited: Process?) {
        guard let exited, exited === process else { return }
        process = nil
        session.pourOut()
        stopTicker()
        refresh(at: Date())
    }

    private func stopProcess() {
        if let process {
            process.terminationHandler = nil
            if process.isRunning { process.terminate() }
        }
        process = nil
        stopTicker()
    }

    // MARK: - Ticker

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        let now = Date()
        if session.expireIfDone(at: now) {
            stopProcess()
        }
        refresh(at: now)
    }
}
