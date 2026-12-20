import Foundation

/// Runs a `BrewSession` for real: holds caffeinate while the session lasts,
/// keeps the Mac awake with the lid closed if asked to, and ticks to notice
/// when the session runs out and what the lid and power are doing.
@MainActor
final class BrewController: ObservableObject {
    /// Where lid-closed mode stands in the current brew.
    enum LidMode: Equatable {
        /// Not keeping awake with the lid closed.
        case off
        /// Waiting for the admin password.
        case asking
        /// Sleep is disabled while brewing.
        case on
    }

    /// What the UI shows. Changes at most once a minute while brewing.
    @Published private(set) var reading: BrewSession.Reading
    /// Which kinds of sleep to prevent. Saved between launches.
    @Published private(set) var keepAwake: KeepAwakeSettings
    /// The lid switches. Saved between launches.
    @Published private(set) var lid: LidSettings
    @Published private(set) var lidMode: LidMode = .off
    /// Sleep is still disabled by a lid-closed session that never finished.
    @Published private(set) var sleepLeftover = false
    /// Set when caffeinate or lid-closed mode could not be started. Cleared
    /// by the next brew.
    @Published private(set) var problem: String?

    private var session = BrewSession()
    private var lidWatch = LidWatch()
    private var lidAction: LidWatch.Action = .keepAwake
    /// The password was refused in this brew: don't ask again on every cup.
    private var lidDeclined = false
    private let runner: CaffeinateRunner
    private let clock: BrewClock
    private let sleepGuard: SleepGuard
    private let sensor: MachineSensor

    init(
        keepAwake: KeepAwakeSettings = KeepAwakeSettings(),
        lid: LidSettings = LidSettings(),
        runner: CaffeinateRunner? = nil,
        clock: BrewClock? = nil,
        sleepGuard: SleepGuard? = nil,
        sensor: MachineSensor? = nil
    ) {
        self.keepAwake = keepAwake
        self.lid = lid
        self.runner = runner ?? ProcessCaffeinateRunner()
        self.clock = clock ?? SystemClock()
        self.sleepGuard = sleepGuard ?? AdminSleepGuard()
        self.sensor = sensor ?? SystemMachineSensor()
        reading = session.reading(at: self.clock.now)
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
        endBrew()
    }

    /// Turns one flag on or off (the last one can't be turned off). A running
    /// brew is restarted with the new flags and the time it has left.
    func setKeepAwake(_ flag: KeepAwake, _ on: Bool) {
        guard keepAwake.set(flag, on: on) else { return }
        if session.timeLeft(at: clock.now) > 0 {
            start()
        }
    }

    /// Turns lid-closed mode on or off. Turning it on mid-brew asks for the
    /// password right away.
    func setLidEnabled(_ on: Bool) {
        lid.setEnabled(on)
        if on { lidDeclined = false }
        syncLid()
    }

    /// Turns the battery limit on or off. Takes effect on the next tick.
    func setBatteryLimit(_ on: Bool) {
        lid.setBatteryLimit(on)
    }

    /// Looks for sleep left disabled by a session that never finished. Call
    /// once after launch.
    func checkForLeftoverSleep() {
        guard lidMode == .off else { return }
        sleepLeftover = sleepGuard.findLeftover()
    }

    /// Asks for the password and lets the Mac sleep again.
    func restoreSleep() {
        sleepGuard.restoreSleep { [weak self] error in
            guard let self else { return }
            if let error {
                self.problem = error
            } else {
                self.sleepLeftover = false
            }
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
            endBrew()
            return
        }
        syncLid()
        refresh()
    }

    /// caffeinate stopped by itself: its time ran out, or it was killed.
    private func caffeinateEnded() {
        session.pourOut()
        clock.stopTicking()
        endBrew()
    }

    private func tick() {
        if session.expireIfDone(at: clock.now) {
            runner.release()
            clock.stopTicking()
            endBrew()
            return
        }
        watchLid()
        refresh()
    }

    private func endBrew() {
        lidDeclined = false
        syncLid()
        refresh()
    }

    // MARK: - Lid-closed mode

    /// When the brew runs out: the guard never holds past it.
    private var brewEnd: Date {
        clock.now.addingTimeInterval(session.timeLeft(at: clock.now))
    }

    private var wantsLid: Bool {
        lid.isEnabled && !lidDeclined && session.timeLeft(at: clock.now) > 0
    }

    /// Starts, stretches or stops the sleep guard to match the brew.
    private func syncLid() {
        switch (wantsLid, lidMode) {
        case (true, .off):
            lidMode = .asking
            lidWatch.reset()
            lidAction = .keepAwake
            sleepGuard.start(until: brewEnd) { [weak self] error in
                self?.lidStarted(error: error)
            }
        case (true, .on):
            sleepGuard.update(lidAction, until: brewEnd)
        case (false, .asking), (false, .on):
            sleepGuard.stop()
            lidMode = .off
        case (true, .asking), (false, .off):
            break
        }
    }

    private func lidStarted(error: String?) {
        guard lidMode == .asking else {
            // Stopped while the prompt was open: undo a start that succeeded.
            if error == nil { sleepGuard.stop() }
            return
        }
        if let error {
            lidMode = .off
            lidDeclined = true
            problem = error
        } else if wantsLid {
            lidMode = .on
            // Cups may have been added while the password prompt was open.
            sleepGuard.update(lidAction, until: brewEnd)
        } else {
            // Poured out while the prompt was open.
            sleepGuard.stop()
            lidMode = .off
        }
    }

    /// Lets the Mac sleep once it has been on battery with the lid closed for
    /// too long, and keeps it awake again once that changes.
    private func watchLid() {
        guard lidMode == .on else { return }
        let action = lidWatch.observe(
            lidClosed: sensor.isLidClosed,
            onBattery: sensor.isOnBattery,
            batteryLimitOn: lid.batteryLimitOn,
            at: clock.now
        )
        guard action != lidAction else { return }
        lidAction = action
        sleepGuard.update(action, until: brewEnd)
    }

    private func refresh() {
        let latest = session.reading(at: clock.now)
        if latest != reading { reading = latest }
    }
}
