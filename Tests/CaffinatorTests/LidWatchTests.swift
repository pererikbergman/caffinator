import Foundation
import Testing
@testable import Caffinator

@Suite("Lid watch")
struct LidWatchTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    @Test func pluggedInStaysAwakeWithTheLidClosed() {
        var watch = LidWatch()
        #expect(watch.observe(lidClosed: true, onBattery: false, batteryLimitOn: true, at: at(0)) == .keepAwake)
        #expect(watch.observe(lidClosed: true, onBattery: false, batteryLimitOn: true, at: at(600)) == .keepAwake)
    }

    @Test func onBatterySleepsFifteenMinutesAfterTheLidCloses() {
        var watch = LidWatch()
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(0)) == .keepAwake)
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(14.9)) == .keepAwake)
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(15)) == .sleep)
    }

    @Test func openingTheLidStartsTheFifteenMinutesOver() {
        var watch = LidWatch()
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(0))
        _ = watch.observe(lidClosed: false, onBattery: true, batteryLimitOn: true, at: at(10))
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(11))
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(25)) == .keepAwake)
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(26)) == .sleep)
    }

    @Test func unpluggingWithTheLidClosedStartsTheFifteenMinutesThen() {
        var watch = LidWatch()
        _ = watch.observe(lidClosed: true, onBattery: false, batteryLimitOn: true, at: at(0))
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(60))
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(74)) == .keepAwake)
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(75)) == .sleep)
    }

    @Test func pluggingInLiftsTheLimit() {
        var watch = LidWatch()
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(0))
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(20)) == .sleep)
        #expect(watch.observe(lidClosed: true, onBattery: false, batteryLimitOn: true, at: at(21)) == .keepAwake)
    }

    @Test func withTheBatteryLimitOffBatteryStaysAwake() {
        var watch = LidWatch()
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: false, at: at(0))
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: false, at: at(240)) == .keepAwake)
    }

    @Test func turningTheLimitBackOnCountsFromWhenTheLidClosed() {
        var watch = LidWatch()
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: false, at: at(0))
        #expect(watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(30)) == .sleep)
    }

    @Test func resetForgetsTheLid() {
        var watch = LidWatch()
        _ = watch.observe(lidClosed: true, onBattery: true, batteryLimitOn: true, at: at(0))
        watch.reset()
        #expect(watch.closedOnBatterySince == nil)
    }
}

@Suite("Lid settings")
struct LidSettingsTests {
    @Test func firstRunIsOffWithTheBatteryLimitOn() {
        let settings = LidSettings(defaults: makeTestDefaults())
        #expect(!settings.isEnabled)
        #expect(settings.batteryLimitOn)
    }

    @Test func choicesSurviveARestart() {
        let defaults = makeTestDefaults()
        var settings = LidSettings(defaults: defaults)
        settings.setEnabled(true)
        settings.setBatteryLimit(false)
        let reloaded = LidSettings(defaults: defaults)
        #expect(reloaded.isEnabled)
        #expect(!reloaded.batteryLimitOn)
    }
}
