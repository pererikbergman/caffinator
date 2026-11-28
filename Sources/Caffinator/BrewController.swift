import Foundation

/// Runs a `BrewSession` for real: holds caffeinate while the session lasts and
/// ticks to notice when it runs out.
@MainActor
final class BrewController: ObservableObject {
    /// What the UI shows. Changes at most once a minute while brewing.
    @Published private(set) var reading: BrewSession.Reading
    /// Which kinds of sleep to prevent. Saved between launches.
    @Published private(set) var keepAwake: KeepAwakeSettings
    /// Set when caffeinate could not be started. Cleared by the next brew.
    @Published private(set) var problem: String?

    private var session = BrewSession()
    private let runner: CaffeinateRunner
    private let clock: BrewClock

    init(
        keepAwake: KeepAwakeSettings = KeepAwakeSettings(),
        runner: CaffeinateRunner? = nil,
        clock: BrewClock? = nil
    ) {
        self.keepAwake = keepAwake
        self.runner = runner ?? ProcessCaffeinateRunner()
        self.clock = clock ?? SystemClock()
        reading = session.reading(at: self.clock.now)
    }

    /// For design snapshots: shows a session without running caffeinate.
    convenience init(preview session: BrewSession) {
        self.init()
        self.session = session
        refresh()
    }

    /// Adds 30 minutes on top of whatever is left.
    func brewCup() {
        guard session.brew(at: clock.now) else { return }
        start()
    }

    func pourOutAll() {
        runner.release()
        clock.stopTicking()
        session.pourOut()
        refresh()
    }

    /// Turns one flag on or off (the last one can't be turned off). A running
    /// brew is restarted with the new flags and the time it has left.
    func setKeepAwake(_ flag: KeepAwake, _ on: Bool) {
        guard keepAwake.set(flag, on: on) else { return }
        if session.timeLeft(at: clock.now) > 0 {
            start()
        }
    }

    // MARK: - Holding caffeinate

    /// (Re)starts caffeinate for the time left. The clock only ticks while
    /// caffeinate runs: if it can't start, the session is poured out.
    private func start() {
        let seconds = Int(session.timeLeft(at: clock.now).rounded(.up))
        do {
            try runner.hold(keepAwake.caffeinateArguments, for: seconds) { [weak self] in
                self?.caffeinateEnded()
            }
            problem = nil
            clock.startTicking { [weak self] in self?.tick() }
        } catch {
            session.pourOut()
            clock.stopTicking()
            problem = "Couldn't start caffeinate, so your Mac may still sleep."
        }
        refresh()
    }

    /// caffeinate stopped by itself: its time ran out, or it was killed.
    private func caffeinateEnded() {
        session.pourOut()
        clock.stopTicking()
        refresh()
    }

    private func tick() {
        if session.expireIfDone(at: clock.now) {
            runner.release()
            clock.stopTicking()
        }
        refresh()
    }

    private func refresh() {
        let latest = session.reading(at: clock.now)
        if latest != reading { reading = latest }
    }
}
