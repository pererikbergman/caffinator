import Foundation
import Testing
@testable import Caffinator

@Suite("Brew session")
struct BrewSessionTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func minutes(_ m: Double) -> TimeInterval { m * 60 }

    @Test func idleSessionShowsNothing() {
        let reading = BrewSession().reading(at: start)
        #expect(!reading.isBrewing)
        #expect(reading.cups == 0)
        #expect(reading.endDate == nil)
        #expect(reading.carafeFill == 0)
        #expect(reading.timeLeftText == "Zzz…")
        #expect(reading.canBrewMore)
    }

    @Test func eachCupAddsThirtyMinutes() {
        var session = BrewSession()
        session.brew(at: start)
        session.brew(at: start)
        let reading = session.reading(at: start)
        #expect(reading.cups == 2)
        #expect(reading.timeLeftText == "1h 0m")
        #expect(reading.endDate == start.addingTimeInterval(minutes(60)))
    }

    @Test func aCupAddsOnTopOfWhatIsLeft() {
        var session = BrewSession()
        session.brew(at: start)
        session.brew(at: start.addingTimeInterval(minutes(20)))
        #expect(session.reading(at: start.addingTimeInterval(minutes(20))).timeLeftText == "40m")
    }

    @Test func aCupAfterRunningOutStartsFromNow() {
        var session = BrewSession()
        session.brew(at: start)
        let later = start.addingTimeInterval(minutes(45))
        session.brew(at: later)
        #expect(session.reading(at: later).timeLeftText == "30m")
    }

    @Test func countdownAndCupsRoundTheSameWay() {
        var session = BrewSession()
        session.brew(at: start)
        // 59 seconds left: one minute and one cup, never "<1m" next to a cup.
        let reading = session.reading(at: start.addingTimeInterval(minutes(30) - 59))
        #expect(reading.timeLeftText == "1m")
        #expect(reading.cups == 1)
        // 30 minutes and 1 second left: 31 minutes, so two cups.
        session.brew(at: start)
        let reading2 = session.reading(at: start.addingTimeInterval(minutes(30) - 1))
        #expect(reading2.timeLeftText == "31m")
        #expect(reading2.cups == 2)
    }

    @Test func stopsAtSixteenCups() {
        var session = BrewSession()
        for _ in 0..<BrewSession.maxCups {
            let brewed = session.brew(at: start)
            #expect(brewed)
        }
        #expect(!session.reading(at: start).canBrewMore)
        let seventeenth = session.brew(at: start)
        #expect(!seventeenth)
        #expect(session.reading(at: start).timeLeftText == "8h 0m")
    }

    @Test func roomForAnotherCupOnceSomeTimePasses() {
        var session = BrewSession()
        for _ in 0..<BrewSession.maxCups { session.brew(at: start) }
        let later = start.addingTimeInterval(minutes(30))
        #expect(session.reading(at: later).canBrewMore)
        let brewed = session.brew(at: later)
        #expect(brewed)
    }

    @Test func carafeIsFullAtEightCups() {
        var session = BrewSession()
        for _ in 0..<4 { session.brew(at: start) }
        #expect(session.reading(at: start).carafeFill == 0.5)
        for _ in 0..<8 { session.brew(at: start) }
        #expect(session.reading(at: start).carafeFill == 1)
    }

    @Test func runsOutAtTheEndTime() {
        var session = BrewSession()
        session.brew(at: start)
        let end = start.addingTimeInterval(minutes(30))
        let expiredEarly = session.expireIfDone(at: end.addingTimeInterval(-1))
        #expect(!expiredEarly)
        #expect(session.reading(at: end.addingTimeInterval(-1)).isBrewing)
        #expect(!session.reading(at: end).isBrewing)
        let expired = session.expireIfDone(at: end)
        #expect(expired)
        #expect(session.endDate == nil)
    }

    @Test func pouringOutEndsTheSession() {
        var session = BrewSession()
        session.brew(at: start)
        session.pourOut()
        #expect(!session.reading(at: start).isBrewing)
        #expect(session.timeLeft(at: start) == 0)
    }

    @Test func readingOnlyChangesOncePerMinute() {
        var session = BrewSession()
        session.brew(at: start)
        let a = session.reading(at: start.addingTimeInterval(10))
        let b = session.reading(at: start.addingTimeInterval(40))
        let c = session.reading(at: start.addingTimeInterval(70))
        #expect(a == b)
        #expect(b != c)
    }
}
