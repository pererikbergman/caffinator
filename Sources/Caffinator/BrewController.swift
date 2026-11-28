import AppKit
import Foundation

/// Runs a `BrewSession` for real: owns the `caffeinate` child process and the
/// ticker that notices when the session runs out.
@MainActor
final class BrewController: ObservableObject {
    /// What the UI shows. Changes at most once a minute while brewing.
    @Published private(set) var reading: BrewSession.Reading
    /// Which kinds of sleep to prevent. Saved between launches.
    @Published private(set) var keepAwake: KeepAwakeSettings

    private var session = BrewSession()
    private var process: Process?
    private var ticker: Timer?
    private var willTerminateObserver: NSObjectProtocol?

    init(keepAwake: KeepAwakeSettings = KeepAwakeSettings()) {
        self.keepAwake = keepAwake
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

    /// Turns one flag on or off (the last one can't be turned off). A running
    /// brew is restarted with the new flags and the time it has left.
    func setKeepAwake(_ flag: KeepAwake, _ on: Bool) {
        guard keepAwake.set(flag, on: on) else { return }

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
        proc.arguments = keepAwake.caffeinateArguments + [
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
