import Foundation
import Testing
@testable import Caffinator

/// Runs the real root script, without root, against a fake pmset that
/// writes down every call.
@Suite("Sleep guard script", .serialized)
struct SleepGuardScriptTests {
    let dir: URL
    let control: URL
    let log: URL
    let pmset: URL

    init() throws {
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("caffinator-guard-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        control = dir.appendingPathComponent("lid guard") // a space, to test quoting
        log = dir.appendingPathComponent("pmset.log")
        pmset = dir.appendingPathComponent("pmset")
        try "#!/bin/sh\necho \"$*\" >> '\(log.path)'\n".write(to: pmset, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pmset.path)
    }

    /// A stand-in for the app: the script watches its process ID.
    func startApp() throws -> Process {
        let app = Process()
        app.executableURL = URL(fileURLWithPath: "/bin/sleep")
        app.arguments = ["60"]
        try app.run()
        return app
    }

    func startScript(appPID: Int32) throws -> Process {
        let script = AdminSleepGuard.watcherScript(
            controlFile: control.path, appPID: appPID, pmset: pmset.path, interval: 0.05
        )
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", script]
        try process.run()
        return process
    }

    func writeControl(_ action: LidWatch.Action, secondsLeft: Double = 60, token: Int = 0) throws {
        let line = AdminSleepGuard.controlLine(action, until: Date().addingTimeInterval(secondsLeft), token: token)
        try Data(line.utf8).write(to: control, options: .atomic)
    }

    var calls: [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    func waitUntil(_ condition: () -> Bool, timeout: Double = 5) async {
        let end = Date().addingTimeInterval(timeout)
        while !condition() && Date() < end { try? await Task.sleep(nanoseconds: 20_000_000) }
    }

    @Test func holdsSleepUntilTheControlFileGoesAway() async throws {
        let app = try startApp()
        defer { app.terminate() }
        try writeControl(.keepAwake)
        let script = try startScript(appPID: app.processIdentifier)

        await waitUntil { calls == ["-a disablesleep 1"] }
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(calls == ["-a disablesleep 1"]) // set once, not on every poll

        try FileManager.default.removeItem(at: control)
        await waitUntil { !script.isRunning }
        #expect(!script.isRunning)
        #expect(calls == ["-a disablesleep 1", "-a disablesleep 0"])
    }

    @Test func sleepsOncePerTokenAndCanBeHeldAgain() async throws {
        let app = try startApp()
        defer { app.terminate() }
        try writeControl(.keepAwake)
        let script = try startScript(appPID: app.processIdentifier)
        defer { script.terminate() }
        await waitUntil { calls.count == 1 }

        try writeControl(.sleep, token: 1)
        await waitUntil { calls.count == 3 }
        try await Task.sleep(nanoseconds: 300_000_000)
        #expect(calls == ["-a disablesleep 1", "-a disablesleep 0", "sleepnow"])

        try writeControl(.keepAwake, token: 1)
        await waitUntil { calls.count == 4 }
        #expect(calls.last == "-a disablesleep 1")

        try writeControl(.sleep, token: 2)
        await waitUntil { calls.count == 6 }
        #expect(Array(calls.suffix(2)) == ["-a disablesleep 0", "sleepnow"])
    }

    @Test func turnsSleepBackOnWhenTheAppDies() async throws {
        let app = try startApp()
        try writeControl(.keepAwake)
        let script = try startScript(appPID: app.processIdentifier)
        await waitUntil { calls.count == 1 }

        app.terminate()
        await waitUntil { !script.isRunning }
        #expect(!script.isRunning)
        #expect(calls.last == "-a disablesleep 0")
    }

    @Test func turnsSleepBackOnWhenTheBrewEnds() async throws {
        let app = try startApp()
        defer { app.terminate() }
        try writeControl(.keepAwake, secondsLeft: 1)
        let script = try startScript(appPID: app.processIdentifier)

        await waitUntil({ !script.isRunning }, timeout: 4)
        #expect(!script.isRunning)
        #expect(calls.last == "-a disablesleep 0")
    }

    @Test func ignoresAControlFileItCannotRead() async throws {
        let app = try startApp()
        defer { app.terminate() }
        try "hold soon; rm -rf /\n".write(to: control, atomically: true, encoding: .utf8)
        let script = try startScript(appPID: app.processIdentifier)

        await waitUntil { !script.isRunning }
        #expect(!script.isRunning)
        #expect(calls == ["-a disablesleep 0"])
    }
}

@Suite("Sleep guard helpers")
struct SleepGuardHelperTests {
    @Test func quotesForTheShell() {
        #expect(AdminSleepGuard.shellQuote("it's") == "'it'\\''s'")
    }

    @Test func readsSleepDisabledFromPmset() {
        let on = "System-wide power settings:\n SleepDisabled\t\t1\nCurrently in use:\n sleep 1\n"
        let off = "System-wide power settings:\nCurrently in use:\n sleep 1\n"
        #expect(AdminSleepGuard.sleepDisabled(inPmsetOutput: on))
        #expect(!AdminSleepGuard.sleepDisabled(inPmsetOutput: off))
        #expect(!AdminSleepGuard.sleepDisabled(inPmsetOutput: " SleepDisabled\t\t0\n"))
    }

    @Test func controlLineRoundsTheDeadlineUp() {
        let line = AdminSleepGuard.controlLine(.keepAwake, until: Date(timeIntervalSince1970: 100.2), token: 3)
        #expect(line == "hold 101 3\n")
    }
}
