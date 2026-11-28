import Foundation
import Testing
@testable import Caffinator

/// Integration tests for the real adapter: these start /usr/bin/caffeinate.
@MainActor
@Suite("Real caffeinate process", .serialized)
struct ProcessCaffeinateRunnerTests {
    @Test func reportsWhenCaffeinateEndsByItself() async throws {
        let runner = ProcessCaffeinateRunner()
        var ended = false
        try runner.hold(["-i"], for: 1) { ended = true }
        for _ in 0..<50 where !ended {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(ended)
    }

    @Test func releaseStopsCaffeinateWithoutReportingAnEnd() async throws {
        let runner = ProcessCaffeinateRunner()
        var ended = false
        try runner.hold(["-i"], for: 60) { ended = true }
        runner.release()
        try await Task.sleep(for: .milliseconds(500))
        #expect(!ended)
    }

    @Test func aReplacedHoldDoesNotReportAnEnd() async throws {
        let runner = ProcessCaffeinateRunner()
        var firstEnded = false
        try runner.hold(["-i"], for: 60) { firstEnded = true }
        try runner.hold(["-i"], for: 60) {}
        try await Task.sleep(for: .milliseconds(500))
        #expect(!firstEnded)
        runner.release()
    }
}
