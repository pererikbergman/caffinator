import AppKit
import Foundation

/// Keeps the Mac awake with the lid closed by holding `pmset disablesleep`.
///
/// The seam between the brew and root. The app uses `AdminSleepGuard`; tests
/// use a fake that records what it was asked.
@MainActor
protocol SleepGuard: AnyObject {
    /// Asks for the admin password and keeps sleep disabled until `until`.
    /// `done` gets nil once it holds, or the reason it couldn't.
    func start(until: Date, done: @escaping @MainActor (String?) -> Void)

    /// Changes what a started guard does, and until when.
    func update(_ action: LidWatch.Action, until: Date)

    /// Lets the Mac sleep normally again. Safe to call when not started.
    func stop()

    /// True when sleep is still disabled by a session that never finished,
    /// for example because the Mac restarted mid-brew. Clears what is left
    /// of a session that did finish. Only ask while not started.
    func findLeftover() -> Bool

    /// Asks for the admin password and turns sleep back on.
    func restoreSleep(done: @escaping @MainActor (String?) -> Void)
}

/// Holds `disablesleep` through a small root script started with the admin
/// password.
///
/// The script is passed inline, never read from a file the user could edit.
/// It only reads a control file the app writes (what to do, and until when),
/// and it turns sleep back on by itself when that time passes, when the
/// control file goes away, or when the app quits, crashes or is killed.
@MainActor
final class AdminSleepGuard: SleepGuard {
    private let controlFile: URL
    private var sleepToken = 0
    /// Keeps App Nap from slowing the app's tick while the lid is closed,
    /// without keeping the Mac awake by itself.
    private var activity: NSObjectProtocol?
    private var willTerminateObserver: NSObjectProtocol?

    init(controlFile: URL = AdminSleepGuard.defaultControlFile) {
        self.controlFile = controlFile
        willTerminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    nonisolated static var defaultControlFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Caffinator", isDirectory: true)
            .appendingPathComponent("lid-guard")
    }

    func start(until: Date, done: @escaping @MainActor (String?) -> Void) {
        do {
            try writeControl(.keepAwake, until: until)
        } catch {
            done("Couldn't prepare lid-closed mode.")
            return
        }
        let script = Self.watcherScript(
            controlFile: controlFile.path,
            appPID: ProcessInfo.processInfo.processIdentifier
        )
        runAsAdmin(
            Self.backgroundCommand(script),
            prompt: "Caffinator needs your password to keep your Mac awake with the lid closed."
        ) { [weak self] error in
            if error != nil {
                self?.removeControl()
            } else {
                self?.beginActivity()
            }
            done(error)
        }
    }

    func update(_ action: LidWatch.Action, until: Date) {
        guard FileManager.default.fileExists(atPath: controlFile.path) else { return }
        try? writeControl(action, until: until)
    }

    func stop() {
        removeControl()
        if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }

    private func beginActivity() {
        guard activity == nil else { return }
        activity = ProcessInfo.processInfo.beginActivity(
            options: .userInitiatedAllowingIdleSystemSleep,
            reason: "Watching the lid while keeping the Mac awake with it closed"
        )
    }

    func findLeftover() -> Bool {
        guard FileManager.default.fileExists(atPath: controlFile.path) else { return false }
        if Self.isSleepDisabled() { return true }
        // The script turned sleep back on, but as root it leaves our file be.
        removeControl()
        return false
    }

    func restoreSleep(done: @escaping @MainActor (String?) -> Void) {
        runAsAdmin(
            "/usr/bin/pmset -a disablesleep 0",
            prompt: "Caffinator needs your password to let your Mac sleep again."
        ) { [weak self] error in
            if error == nil { self?.removeControl() }
            done(error)
        }
    }

    // MARK: - Control file

    private func writeControl(_ action: LidWatch.Action, until: Date) throws {
        if action == .sleep { sleepToken += 1 }
        try FileManager.default.createDirectory(
            at: controlFile.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let line = Self.controlLine(action, until: until, token: sleepToken)
        try Data(line.utf8).write(to: controlFile, options: .atomic)
    }

    private func removeControl() {
        try? FileManager.default.removeItem(at: controlFile)
    }

    /// "hold <until> <token>" or "sleep <until> <token>". A new token asks
    /// the script to put the Mac to sleep once more.
    nonisolated static func controlLine(_ action: LidWatch.Action, until: Date, token: Int) -> String {
        let mode = action == .sleep ? "sleep" : "hold"
        return "\(mode) \(Int(until.timeIntervalSince1970.rounded(.up))) \(token)\n"
    }

    // MARK: - The root script

    /// The script that runs as root. `pmset` and the poll interval can be
    /// changed so tests can run it without root against a fake pmset.
    nonisolated static func watcherScript(
        controlFile: String,
        appPID: Int32,
        pmset: String = "/usr/bin/pmset",
        interval: Double = 2
    ) -> String {
        """
        ctl=\(shellQuote(controlFile)); app=\(appPID); pmset=\(shellQuote(pmset)); interval=\(interval)
        cur=; slept=
        apply() { [ "$1" = "$cur" ] && return; "$pmset" -a disablesleep "$1"; cur=$1; }
        finish() { "$pmset" -a disablesleep 0; exit 0; }
        trap finish HUP INT TERM
        while kill -0 "$app" 2>/dev/null; do
          mode=stop; deadline=0; token=
          [ -f "$ctl" ] && read -r mode deadline token < "$ctl"
          case "$deadline" in ''|*[!0-9]*) deadline=0 ;; esac
          [ "$(date +%s)" -lt "$deadline" ] || break
          case "$mode" in
            hold) apply 1 ;;
            sleep) apply 0; if [ "$token" != "$slept" ]; then slept=$token; "$pmset" sleepnow; fi ;;
            *) break ;;
          esac
          sleep "$interval"
        done
        finish
        """
    }

    /// Runs the script in the background, so the password prompt returns as
    /// soon as it has started.
    nonisolated static func backgroundCommand(_ script: String) -> String {
        "/bin/sh -c \(shellQuote(script)) >/dev/null 2>&1 &"
    }

    nonisolated static func shellQuote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    // MARK: - Running things

    /// Runs a shell command as root, asking for the admin password. The
    /// command and prompt go in as arguments, so nothing needs AppleScript
    /// quoting.
    private func runAsAdmin(_ command: String, prompt: String, done: @escaping @MainActor (String?) -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = [
            "-e", "on run argv",
            "-e", "do shell script (item 1 of argv) with prompt (item 2 of argv) with administrator privileges",
            "-e", "end run",
            command, prompt,
        ]
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice
        process.terminationHandler = { process in
            let status = process.terminationStatus
            let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            Task { @MainActor in
                if status == 0 {
                    done(nil)
                } else if message.contains("-128") {
                    done("Lid-closed mode needs your password, so it's off for this brew.")
                } else {
                    done("Couldn't keep your Mac awake with the lid closed.")
                }
            }
        }
        do {
            try process.run()
        } catch {
            done("Couldn't ask for your password.")
        }
    }

    /// `pmset -g` lists SleepDisabled only when it is set.
    nonisolated static func isSleepDisabled() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        process.arguments = ["-g"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return sleepDisabled(inPmsetOutput: String(decoding: data, as: UTF8.self))
    }

    nonisolated static func sleepDisabled(inPmsetOutput output: String) -> Bool {
        output.split(separator: "\n").contains { line in
            let words = line.split(whereSeparator: \.isWhitespace)
            return words.count >= 2 && words[0] == "SleepDisabled" && words[1] == "1"
        }
    }
}
