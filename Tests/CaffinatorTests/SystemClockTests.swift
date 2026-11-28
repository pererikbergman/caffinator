import AppKit
import Foundation
import Testing
@testable import Caffinator

@MainActor
@Suite("System clock")
struct SystemClockTests {
    /// Runs the main run loop in `mode` for about `seconds` and counts ticks.
    func ticks(in mode: RunLoop.Mode, for seconds: TimeInterval) -> Int {
        let clock = SystemClock()
        var count = 0
        clock.startTicking { count += 1 }
        defer { clock.stopTicking() }
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            RunLoop.main.run(mode: mode, before: deadline)
        }
        return count
    }

    @Test func ticksAboutOnceASecond() {
        #expect(ticks(in: .default, for: 1.5) >= 1)
    }

    @Test func keepsTickingWhileAMenuIsOpen() {
        // Menus run the run loop in event-tracking mode. AppKit adds that mode
        // to the common modes when the app starts, so start it like the app does.
        _ = NSApplication.shared
        #expect(ticks(in: .eventTracking, for: 1.5) >= 1)
    }

    @Test func stopsTicking() {
        let clock = SystemClock()
        var count = 0
        clock.startTicking { count += 1 }
        clock.stopTicking()
        RunLoop.main.run(until: Date().addingTimeInterval(1.3))
        #expect(count == 0)
    }
}
