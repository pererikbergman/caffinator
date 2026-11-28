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
    private var ticker: Timer?

    init(
        keepAwake: KeepAwakeSettings = KeepAwakeSettings(),
        runner: CaffeinateRunner? = nil
    ) {
        self.keepAwake = keepAwake
        self.runner = runner ?? ProcessCaffeinateRunner()
        reading = session.reading(at: Date())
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
        runner.release()
        stopTicker()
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

    // MARK: - Holding caffeinate

    /// (Re)starts caffeinate for the time left. The ticker only runs while
    /// caffeinate does: if it can't start, the session is poured out.
    private func start(at now: Date) {
        let seconds = Int(session.timeLeft(at: now).rounded(.up))
        do {
            try runner.hold(keepAwake.caffeinateArguments, for: seconds) { [weak self] in
                self?.caffeinateEnded()
            }
            problem = nil
            startTicker()
        } catch {
            session.pourOut()
            stopTicker()
            problem = "Couldn't start caffeinate, so your Mac may still sleep."
        }
        refresh(at: now)
    }

    /// caffeinate stopped by itself: its time ran out, or it was killed.
    private func caffeinateEnded() {
        session.pourOut()
        stopTicker()
        refresh(at: Date())
    }

    private func refresh(at now: Date) {
        let latest = session.reading(at: now)
        if latest != reading { reading = latest }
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
            runner.release()
            stopTicker()
        }
        refresh(at: now)
    }
}
