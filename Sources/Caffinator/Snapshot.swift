import AppKit
import SwiftUI

/// `Caffinator --snapshot <dir>` renders the popover in a few states to PNGs
/// and exits. Used to review the design without clicking the menu bar.
///
/// Each state is set up through the controller's normal interface, with a
/// manual clock, a caffeinate adapter that does nothing, default Keep Awake
/// flags and launch at login off, so the result doesn't depend on the
/// machine it runs on.
enum Snapshot {
    struct State {
        let name: String
        let cups: Int
        /// Minutes that pass after brewing, before the picture is taken.
        let minutesLater: Double
        let showKeepAwake: Bool
        /// Lid-closed mode on, with the battery limit off (shows the warning).
        var lidLimitOff = false
    }

    static let states = [
        State(name: "idle", cups: 0, minutesLater: 0, showKeepAwake: false),
        State(name: "2cups", cups: 2, minutesLater: 0, showKeepAwake: false),
        State(name: "9cups", cups: 9, minutesLater: 1, showKeepAwake: false),
        State(name: "keepawake", cups: 2, minutesLater: 0, showKeepAwake: true),
        State(name: "lid", cups: 2, minutesLater: 0, showKeepAwake: false, lidLimitOff: true),
    ]

    /// 09:00 local time, so "Until …" reads the same on every run.
    static let fixedTime: Date = {
        let components = DateComponents(year: 2026, month: 11, day: 28, hour: 9)
        return Calendar.current.date(from: components) ?? Date(timeIntervalSinceReferenceDate: 0)
    }()

    private static let defaultsSuite = "caffinator-snapshot"

    /// A controller in the given state, built the way a user would get there.
    @MainActor
    static func controller(for state: State) -> BrewController {
        let defaults = UserDefaults(suiteName: defaultsSuite)!
        defaults.removePersistentDomain(forName: defaultsSuite)
        let clock = ManualClock(now: fixedTime)
        let controller = BrewController(
            keepAwake: KeepAwakeSettings(defaults: defaults),
            lid: LidSettings(defaults: defaults),
            runner: InertCaffeinateRunner(),
            clock: clock,
            sleepGuard: InertSleepGuard(),
            sensor: InertMachineSensor()
        )
        if state.lidLimitOff {
            controller.setLidEnabled(true)
            controller.setBatteryLimit(false)
        }
        for _ in 0..<state.cups { controller.brewCup() }
        clock.advance(by: state.minutesLater * 60)
        return controller
    }

    @MainActor
    static func renderIfRequested() {
        let args = CommandLine.arguments
        guard let index = args.firstIndex(of: "--snapshot"), index + 1 < args.count else { return }
        let dir = URL(fileURLWithPath: args[index + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        for state in states {
            let brew = controller(for: state)
            for scheme in [ColorScheme.light, .dark] {
                let view = BrewerView(
                    brew: brew,
                    loginItem: FixedLoginItem(isEnabled: false),
                    showKeepAwake: state.showKeepAwake,
                    showLid: state.lidLimitOff
                )
                .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                guard let tiff = renderer.nsImage?.tiffRepresentation,
                      let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
                else { continue }
                let file = dir.appendingPathComponent("\(state.name)-\(scheme == .dark ? "dark" : "light").png")
                try? png.write(to: file)
            }
        }
        UserDefaults().removePersistentDomain(forName: defaultsSuite)
        exit(0)
    }
}

/// A sleep guard that asks for nothing and holds nothing.
@MainActor
private final class InertSleepGuard: SleepGuard {
    func start(until: Date, done: @escaping @MainActor (String?) -> Void) { done(nil) }
    func update(_ action: LidWatch.Action, until: Date) {}
    func stop() {}
    func findLeftover() -> Bool { false }
    func restoreSleep(done: @escaping @MainActor (String?) -> Void) { done(nil) }
}

/// An open lid on mains power.
@MainActor
private final class InertMachineSensor: MachineSensor {
    let isLidClosed = false
    let isOnBattery = false
}

/// A caffeinate adapter that holds nothing: snapshots must not keep the Mac awake.
@MainActor
private final class InertCaffeinateRunner: CaffeinateRunner {
    func hold(_ flags: [String], for seconds: Int, onEnd: @escaping @MainActor () -> Void) {}
    func release() {}
}
