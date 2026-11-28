import Foundation
import Testing
@testable import Caffinator

@MainActor
@Suite("Brew controller")
struct BrewControllerTests {
    let runner = RecordingCaffeinateRunner()
    let controller: BrewController

    init() {
        controller = BrewController(
            keepAwake: KeepAwakeSettings(defaults: makeTestDefaults()),
            runner: runner
        )
    }

    @Test func brewingACupHoldsCaffeinateForThirtyMinutes() {
        controller.brewCup()
        #expect(runner.holds == [.init(flags: ["-d", "-i"], seconds: 1800)])
        #expect(controller.reading.isBrewing)
        #expect(controller.reading.cups == 1)
    }

    @Test func aSecondCupRestartsCaffeinateForTheTotal() {
        controller.brewCup()
        controller.brewCup()
        #expect(runner.holds.last?.seconds == 3600)
        #expect(controller.reading.cups == 2)
    }

    @Test func changingAFlagMidBrewRestartsWithTheNewFlagsAndTimeLeft() {
        controller.brewCup()
        controller.brewCup()
        controller.setKeepAwake(.disk, true)
        #expect(runner.holds.count == 3)
        #expect(runner.holds.last == .init(flags: ["-d", "-i", "-m"], seconds: 3600))
    }

    @Test func changingAFlagWhileIdleStartsNothing() {
        controller.setKeepAwake(.disk, true)
        #expect(runner.holds.isEmpty)
        #expect(controller.keepAwake.isOn(.disk))
    }

    @Test func refusedFlagChangeDoesNotRestart() {
        controller.brewCup()
        controller.setKeepAwake(.display, false)
        controller.setKeepAwake(.idle, false) // the last flag: refused
        #expect(runner.holds.count == 2)
    }

    @Test func pouringOutReleasesCaffeinate() {
        controller.brewCup()
        controller.pourOutAll()
        #expect(runner.releases == 1)
        #expect(!runner.isHolding)
        #expect(!controller.reading.isBrewing)
    }

    @Test func caffeinateStoppingByItselfEndsTheSession() {
        controller.brewCup()
        runner.endByItself()
        #expect(!controller.reading.isBrewing)
        #expect(controller.reading.cups == 0)
    }

    @Test func caffeinateThatCannotStartEndsTheSessionAndSaysSo() {
        runner.failNextHold = true
        controller.brewCup()
        #expect(!controller.reading.isBrewing)
        #expect(controller.problem != nil)

        controller.brewCup()
        #expect(controller.reading.isBrewing)
        #expect(controller.problem == nil)
    }
}

@Suite("caffeinate command line")
struct CaffeinateArgumentsTests {
    @Test func includesLengthAndAppPID() {
        let args = ProcessCaffeinateRunner.arguments(flags: ["-d", "-i"], seconds: 1800, appPID: 4242)
        #expect(args == ["-d", "-i", "-t", "1800", "-w", "4242"])
    }

    @Test func neverAsksForLessThanOneSecond() {
        let args = ProcessCaffeinateRunner.arguments(flags: ["-i"], seconds: 0, appPID: 1)
        #expect(args == ["-i", "-t", "1", "-w", "1"])
    }
}
