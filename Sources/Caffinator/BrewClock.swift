import Foundation

/// Where the brew controller gets the time, and its once-a-second tick.
///
/// The app uses `SystemClock`. Tests and design snapshots use `ManualClock`,
/// which only moves when told to.
@MainActor
protocol BrewClock: AnyObject {
    var now: Date { get }
    /// Calls `tick` about once a second, replacing any earlier tick, until
    /// `stopTicking()`.
    func startTicking(_ tick: @escaping @MainActor () -> Void)
    func stopTicking()
}

/// The real time, ticked by a Timer.
@MainActor
final class SystemClock: BrewClock {
    private var timer: Timer?

    var now: Date { Date() }

    func startTicking(_ tick: @escaping @MainActor () -> Void) {
        stopTicking()
        let timer = Timer(timeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
        // Common modes, so the countdown keeps going while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stopTicking() {
        timer?.invalidate()
        timer = nil
    }
}

/// A clock that only moves when told to.
@MainActor
final class ManualClock: BrewClock {
    /// Setting this moves time without ticking, like the gap between two ticks.
    var now: Date
    private var tick: (@MainActor () -> Void)?

    init(now: Date = Date(timeIntervalSinceReferenceDate: 800_000_000)) {
        self.now = now
    }

    var isTicking: Bool { tick != nil }

    func startTicking(_ tick: @escaping @MainActor () -> Void) {
        self.tick = tick
    }

    func stopTicking() {
        tick = nil
    }

    /// Moves time forward and ticks once, if ticking.
    func advance(by seconds: TimeInterval) {
        now = now.addingTimeInterval(seconds)
        tick?()
    }
}
