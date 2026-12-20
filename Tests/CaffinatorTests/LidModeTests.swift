import Foundation
import Testing
@testable import Caffinator

@MainActor
@Suite("Lid-closed mode")
struct LidModeTests {
    let runner = RecordingCaffeinateRunner()
    let clock = ManualClock()
    let sleepGuard = RecordingSleepGuard()
    let sensor = FakeMachineSensor()
    let controller: BrewController

    init() {
        controller = BrewController(
            keepAwake: KeepAwakeSettings(defaults: makeTestDefaults()),
            lid: LidSettings(defaults: makeTestDefaults()),
            runner: runner,
            clock: clock,
            sleepGuard: sleepGuard,
            sensor: sensor
        )
    }

    func minutes(_ m: Double) -> Date { clock.now.addingTimeInterval(m * 60) }

    @Test func offByDefaultSoBrewingAsksForNothing() {
        controller.brewCup()
        #expect(sleepGuard.starts.isEmpty)
        #expect(controller.lidMode == .off)
    }

    @Test func brewingAsksOnceAndHoldsUntilTheBrewEnds() {
        controller.setLidEnabled(true)
        #expect(sleepGuard.starts.isEmpty) // nothing until there is coffee
        controller.brewCup()
        #expect(sleepGuard.starts == [minutes(30)])
        #expect(controller.lidMode == .on)
    }

    @Test func moreCupsStretchTheGuardWithoutAskingAgain() {
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.brewCup()
        #expect(sleepGuard.starts.count == 1)
        #expect(sleepGuard.updates.last == .init(action: .keepAwake, until: minutes(60)))
    }

    @Test func turningItOnMidBrewAsksRightAway() {
        controller.brewCup()
        controller.setLidEnabled(true)
        #expect(sleepGuard.starts == [minutes(30)])
    }

    @Test func pouringOutStopsTheGuard() {
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.pourOutAll()
        #expect(sleepGuard.stops == 1)
        #expect(controller.lidMode == .off)
    }

    @Test func runningOutStopsTheGuard() {
        controller.setLidEnabled(true)
        controller.brewCup()
        clock.advance(by: 30 * 60)
        #expect(sleepGuard.stops == 1)
        #expect(controller.lidMode == .off)
    }

    @Test func turningItOffMidBrewStopsTheGuard() {
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.setLidEnabled(false)
        #expect(sleepGuard.stops == 1)
        #expect(controller.lidMode == .off)
    }

    @Test func aRefusedPasswordIsNotAskedAgainThisBrew() {
        sleepGuard.nextAnswer = "Lid-closed mode needs your password, so it's off for this brew."
        controller.setLidEnabled(true)
        controller.brewCup()
        #expect(controller.lidMode == .off)
        #expect(controller.problem != nil)
        #expect(controller.reading.isBrewing) // caffeinate still runs

        sleepGuard.nextAnswer = nil
        controller.brewCup()
        #expect(sleepGuard.starts.count == 1)

        // The next brew asks again.
        controller.pourOutAll()
        controller.brewCup()
        #expect(sleepGuard.starts.count == 2)
        #expect(controller.lidMode == .on)
    }

    @Test func pouringOutWhileThePromptIsOpenStopsOnceItIsAnswered() {
        sleepGuard.holdPrompt = true
        controller.setLidEnabled(true)
        controller.brewCup()
        #expect(controller.lidMode == .asking)
        controller.pourOutAll()
        #expect(controller.lidMode == .off)
        #expect(sleepGuard.stops == 1)
        sleepGuard.answer()
        #expect(controller.lidMode == .off)
        #expect(sleepGuard.stops == 2) // the late start is undone too
    }

    @Test func cupsAddedWhileThePromptIsOpenAreHeldOnceItIsAnswered() {
        sleepGuard.holdPrompt = true
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.brewCup()
        sleepGuard.answer()
        #expect(controller.lidMode == .on)
        #expect(sleepGuard.updates.last == .init(action: .keepAwake, until: minutes(60)))
    }

    // MARK: The lid and the battery

    @Test func onBatteryWithTheLidClosedItSleepsAfterFifteenMinutes() {
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.brewCup()
        sensor.isLidClosed = true
        sensor.isOnBattery = true
        clock.advance(by: 1)
        clock.advance(by: 14 * 60)
        #expect(sleepGuard.updates.allSatisfy { $0.action == .keepAwake })

        clock.advance(by: 60)
        #expect(sleepGuard.updates.last?.action == .sleep)
        #expect(runner.isHolding) // the brew itself goes on
    }

    @Test func sleepIsAskedForOnceNotOnEveryTick() {
        controller.setLidEnabled(true)
        controller.brewCup()
        sensor.isLidClosed = true
        sensor.isOnBattery = true
        clock.advance(by: 1)
        for _ in 0..<20 { clock.advance(by: 60) }
        #expect(sleepGuard.updates.filter { $0.action == .sleep }.count == 1)
    }

    @Test func openingTheLidAfterwardsKeepsItAwakeAgain() {
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.brewCup()
        sensor.isLidClosed = true
        sensor.isOnBattery = true
        clock.advance(by: 1)
        clock.advance(by: 15 * 60)
        sensor.isLidClosed = false
        clock.advance(by: 1)
        #expect(sleepGuard.updates.last?.action == .keepAwake)
    }

    @Test func pluggedInItStaysAwakeUntilTheBrewEnds() {
        controller.setLidEnabled(true)
        controller.brewCup()
        controller.brewCup()
        sensor.isLidClosed = true
        for _ in 0..<59 { clock.advance(by: 60) }
        #expect(sleepGuard.updates.allSatisfy { $0.action == .keepAwake })
    }

    @Test func withTheBatteryLimitOffBatteryStaysAwakeUntilTheBrewEnds() {
        controller.setLidEnabled(true)
        controller.setBatteryLimit(false)
        controller.brewCup()
        controller.brewCup()
        sensor.isLidClosed = true
        sensor.isOnBattery = true
        for _ in 0..<59 { clock.advance(by: 60) }
        #expect(sleepGuard.updates.allSatisfy { $0.action == .keepAwake })
    }

    // MARK: Left over from an earlier session

    @Test func findsAndFixesSleepLeftDisabled() {
        sleepGuard.leftover = true
        controller.checkForLeftoverSleep()
        #expect(controller.sleepLeftover)
        controller.restoreSleep()
        #expect(sleepGuard.restores == 1)
        #expect(!controller.sleepLeftover)
    }

    @Test func doesNotMistakeItsOwnSessionForALeftover() {
        controller.setLidEnabled(true)
        controller.brewCup()
        sleepGuard.leftover = true
        controller.checkForLeftoverSleep()
        #expect(!controller.sleepLeftover)
    }
}
