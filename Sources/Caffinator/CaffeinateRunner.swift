import AppKit
import Foundation

/// Keeps the Mac awake by holding `caffeinate` assertions.
///
/// The seam between a brew and the real `caffeinate` process. The app uses
/// `ProcessCaffeinateRunner`; tests use a fake that records what it was asked.
@MainActor
protocol CaffeinateRunner: AnyObject {
    /// Holds the given flags (e.g. ["-d", "-i"]) for `seconds`, replacing any
    /// current hold. Throws, and holds nothing, if it can't start.
    ///
    /// `onEnd` is called if the hold ends by itself (time up, or the process
    /// was killed), but not after `release()` or a replacing `hold`.
    func hold(_ flags: [String], for seconds: Int, onEnd: @escaping @MainActor () -> Void) throws

    /// Stops holding. Safe to call when nothing is held.
    func release()
}

/// Runs `/usr/bin/caffeinate` as a child process.
@MainActor
final class ProcessCaffeinateRunner: CaffeinateRunner {
    private var process: Process?
    private var willTerminateObserver: NSObjectProtocol?

    init() {
        // Stop caffeinate on a normal quit. If the app is killed instead,
        // the -w flag makes caffeinate exit by itself.
        willTerminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.release() }
        }
    }

    /// The full caffeinate command line: the flags, -t for the length, and -w
    /// so caffeinate also exits if the app crashes or is force-killed.
    nonisolated static func arguments(flags: [String], seconds: Int, appPID: Int32) -> [String] {
        flags + ["-t", String(max(1, seconds)), "-w", String(appPID)]
    }

    func hold(_ flags: [String], for seconds: Int, onEnd: @escaping @MainActor () -> Void) throws {
        release()

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
        proc.arguments = Self.arguments(
            flags: flags, seconds: seconds,
            appPID: ProcessInfo.processInfo.processIdentifier
        )
        proc.terminationHandler = { [weak self, weak proc] _ in
            Task { @MainActor in
                // Only report the process we are still holding, not one that
                // was replaced or released.
                guard let self, let proc, proc === self.process else { return }
                self.process = nil
                onEnd()
            }
        }
        try proc.run()
        process = proc
    }

    func release() {
        guard let process else { return }
        process.terminationHandler = nil
        if process.isRunning { process.terminate() }
        self.process = nil
    }
}
