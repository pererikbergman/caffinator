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

/// Owns the `caffeinate` child process and the brewing session.
/// Every cup is 30 minutes; the session ends when the time runs out.
@MainActor
final class BrewController: ObservableObject {
    static let minutesPerCup = 30
    static let maxCups = 16
    private static let cupSeconds = TimeInterval(minutesPerCup * 60)

    /// When the current session ends. nil when nothing is brewing.
    @Published private(set) var endDate: Date?
    /// Updated once a second while brewing so the UI counts down.
    @Published private(set) var now = Date()
    /// Which kinds of sleep to prevent. Saved between launches.
    @Published private(set) var keepAwake: Set<KeepAwake>

    private static let keepAwakeKey = "keepAwakeFlags"
    private static let defaultKeepAwake: Set<KeepAwake> = [.display, .idle]

    private var process: Process?
    private var ticker: Timer?
    private var willTerminateObserver: NSObjectProtocol?

    init() {
        let saved = UserDefaults.standard.string(forKey: Self.keepAwakeKey) ?? ""
        let flags = Set(saved.compactMap { KeepAwake(rawValue: String($0)) })
        keepAwake = flags.isEmpty ? Self.defaultKeepAwake : flags

        // Don't leave an orphaned caffeinate behind when the app quits.
        willTerminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopProcess() }
        }
    }

    /// For design snapshots: a session with time left but no real process.
    convenience init(previewRemaining: TimeInterval) {
        self.init()
        if previewRemaining > 0 {
            now = Date()
            endDate = now.addingTimeInterval(previewRemaining)
        }
    }

    var remaining: TimeInterval {
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(now))
    }

    var isBrewing: Bool { remaining > 0 }

    /// Cups in the carafe, rounded up so any time left shows at least one cup.
    var cups: Int {
        guard isBrewing else { return 0 }
        return min(Self.maxCups, Int((remaining / Self.cupSeconds).rounded(.up)))
    }

    var canBrewMore: Bool {
        remaining + Self.cupSeconds <= Self.cupSeconds * Double(Self.maxCups)
    }

    /// Adds 30 minutes on top of whatever is left.
    func brewCup() {
        guard canBrewMore else { return }
        let base = max(endDate ?? Date(), Date())
        start(until: base.addingTimeInterval(Self.cupSeconds))
    }

    func pourOutAll() {
        stopProcess()
        endDate = nil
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

        if isBrewing, let endDate {
            start(until: endDate)
        }
    }

    static func quip(cups: Int) -> String {
        switch cups {
        case 0: return "Sleepy Mac. Brew something."
        case 1: return "A half hour of pure focus."
        case 2: return "One hour of pure productivity."
        case 3...4: return "Your Mac is awake and slightly caffeinated. Proud of it."
        case 5...7: return "Your Mac has seen things. It will not sleep."
        case 8...11: return "Your laptop now runs on pure espresso energy."
        case 12...15: return "Medical advice not included."
        default: return "Maximum brew reached. Your Mac is never going to sleep again."
        }
    }

    // MARK: - Process handling

    private func start(until end: Date) {
        endDate = end
        now = Date()
        restartProcess(seconds: end.timeIntervalSinceNow)
        startTicker()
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
            endDate = nil
            stopTicker()
        }
    }

    private func processExited(_ exited: Process?) {
        guard let exited, exited === process else { return }
        process = nil
        endDate = nil
        stopTicker()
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
        now = Date()
        if let endDate, now >= endDate {
            stopProcess()
            self.endDate = nil
        }
    }
}
