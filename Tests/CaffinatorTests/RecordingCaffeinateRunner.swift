import Foundation
@testable import Caffinator

/// Test adapter for the caffeinate seam: records every hold and release
/// instead of starting a process.
@MainActor
final class RecordingCaffeinateRunner: CaffeinateRunner {
    struct Hold: Equatable {
        let flags: [String]
        let seconds: Int
    }

    struct CannotStart: Error {}

    private(set) var holds: [Hold] = []
    private(set) var releases = 0
    private(set) var isHolding = false
    /// Makes the next hold throw, as if caffeinate couldn't be launched.
    var failNextHold = false
    private var onEnd: (@MainActor () -> Void)?

    func hold(_ flags: [String], for seconds: Int, onEnd: @escaping @MainActor () -> Void) throws {
        if failNextHold {
            failNextHold = false
            isHolding = false
            throw CannotStart()
        }
        holds.append(Hold(flags: flags, seconds: seconds))
        isHolding = true
        self.onEnd = onEnd
    }

    func release() {
        if isHolding { releases += 1 }
        isHolding = false
        onEnd = nil
    }

    /// Simulates caffeinate stopping by itself (time up, or killed).
    func endByItself() {
        isHolding = false
        let onEnd = onEnd
        self.onEnd = nil
        onEnd?()
    }
}
