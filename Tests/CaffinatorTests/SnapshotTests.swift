import Foundation
import Testing
@testable import Caffinator

@MainActor
@Suite("Design snapshots")
struct SnapshotTests {
    func state(_ name: String) -> Snapshot.State {
        Snapshot.states.first { $0.name == name }!
    }

    @Test func idleStateIsNotBrewing() {
        let reading = Snapshot.controller(for: state("idle")).reading
        #expect(!reading.isBrewing)
    }

    @Test func twoCupStateShowsAnHour() {
        let reading = Snapshot.controller(for: state("2cups")).reading
        #expect(reading.cups == 2)
        #expect(reading.timeLeftText == "1h 0m")
        #expect(reading.endDate == Snapshot.fixedTime.addingTimeInterval(3600))
    }

    @Test func nineCupStateShowsNineCups() {
        let reading = Snapshot.controller(for: state("9cups")).reading
        #expect(reading.cups == 9)
        #expect(reading.timeLeftText == "4h 29m")
    }

    @Test func snapshotsUseDefaultFlagsWhateverTheUserPicked() {
        let controller = Snapshot.controller(for: state("keepawake"))
        #expect(controller.keepAwake.flags == KeepAwakeSettings.defaultFlags)
    }

    @Test func lidStateShowsTheBatteryLimitOff() {
        let controller = Snapshot.controller(for: state("lid"))
        #expect(controller.lid.isEnabled)
        #expect(!controller.lid.batteryLimitOn)
        #expect(controller.lidMode == .on)
    }
}
