import Foundation
@testable import Caffinator

/// Test adapter for the sleep guard: records what it is asked instead of
/// asking for a password and running anything as root.
@MainActor
final class RecordingSleepGuard: SleepGuard {
    struct Update: Equatable {
        let action: LidWatch.Action
        let until: Date
    }

    private(set) var starts: [Date] = []
    private(set) var updates: [Update] = []
    private(set) var stops = 0
    private(set) var restores = 0
    /// The answer the next password prompt gives: nil for the right password.
    var nextAnswer: String?
    /// Leaves the password prompt open until `answer()` is called.
    var holdPrompt = false
    var leftover = false
    private var pending: (@MainActor (String?) -> Void)?

    func start(until: Date, done: @escaping @MainActor (String?) -> Void) {
        starts.append(until)
        if holdPrompt {
            pending = done
        } else {
            done(nextAnswer)
        }
    }

    /// Answers an open password prompt.
    func answer(_ error: String? = nil) {
        let done = pending
        pending = nil
        done?(error)
    }

    func update(_ action: LidWatch.Action, until: Date) {
        updates.append(Update(action: action, until: until))
    }

    func stop() { stops += 1 }

    func findLeftover() -> Bool { leftover }

    func restoreSleep(done: @escaping @MainActor (String?) -> Void) {
        restores += 1
        leftover = false
        done(nil)
    }
}

/// A lid and power adapter the tests can open, close and unplug.
@MainActor
final class FakeMachineSensor: MachineSensor {
    var isLidClosed = false
    var isOnBattery = false
}
