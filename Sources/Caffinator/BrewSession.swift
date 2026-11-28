import Foundation

/// A brew session: the time from the first cup until it runs out or is poured out.
///
/// A plain value with no clock of its own. Every question takes the current
/// time, so the rules can be tested with fixed dates.
struct BrewSession: Equatable {
    /// How long one cup keeps the Mac awake.
    static let cupLength: TimeInterval = 30 * 60
    /// The most cups a session can hold (8 hours).
    static let maxCups = 16
    /// How many cups fill the carafe in the drawings.
    static let carafeCups = 8

    /// When the session runs out. nil when nothing is brewing.
    private(set) var endDate: Date?

    /// Adds one cup on top of the time left. Returns false, and changes
    /// nothing, when another cup would go past `maxCups`.
    @discardableResult
    mutating func brew(at now: Date) -> Bool {
        guard reading(at: now).canBrewMore else { return false }
        let base = max(endDate ?? now, now)
        endDate = base.addingTimeInterval(Self.cupLength)
        return true
    }

    mutating func pourOut() {
        endDate = nil
    }

    /// Ends the session if its time has run out. Returns true if it did.
    mutating func expireIfDone(at now: Date) -> Bool {
        guard let endDate, endDate <= now else { return false }
        self.endDate = nil
        return true
    }

    /// Time left, in seconds. Zero when not brewing or already run out.
    func timeLeft(at now: Date) -> TimeInterval {
        guard let endDate else { return 0 }
        return max(0, endDate.timeIntervalSince(now))
    }

    /// Everything the UI shows about the session at one moment.
    func reading(at now: Date) -> Reading {
        let timeLeft = timeLeft(at: now)
        // One rounding rule for everything: whole minutes, rounded up, so the
        // countdown and the cup count never disagree.
        let minutesLeft = Int((timeLeft / 60).rounded(.up))
        let cupMinutes = Int(Self.cupLength / 60)
        let cups = min(Self.maxCups, (minutesLeft + cupMinutes - 1) / cupMinutes)
        return Reading(
            endDate: minutesLeft > 0 ? endDate : nil,
            minutesLeft: minutesLeft,
            cups: cups,
            canBrewMore: timeLeft + Self.cupLength <= Self.cupLength * Double(Self.maxCups)
        )
    }

    /// What the session looks like at one moment. Changes at most once a minute.
    struct Reading: Equatable {
        /// When the session runs out. nil when not brewing.
        let endDate: Date?
        /// Whole minutes left, rounded up.
        let minutesLeft: Int
        /// Cups left in the carafe, rounded up.
        let cups: Int
        /// Whether one more cup fits.
        let canBrewMore: Bool

        var isBrewing: Bool { minutesLeft > 0 }

        /// How full the carafe looks, from 0 to 1.
        var carafeFill: Double {
            min(1, Double(cups) / Double(BrewSession.carafeCups))
        }

        /// "1h 30m", "45m", or "Zzz…" when not brewing.
        var timeLeftText: String {
            guard isBrewing else { return "Zzz…" }
            let hours = minutesLeft / 60
            let minutes = minutesLeft % 60
            return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
        }

        var quip: String {
            switch cups {
            case 0: return "Sleepy Mac. Brew something."
            case 1: return "A half hour of pure focus."
            case 2: return "One hour of pure productivity."
            case 3...4: return "Your Mac is awake and slightly caffeinated. Proud of it."
            case 5...7: return "Your Mac has seen things. It will not sleep."
            case 8...11: return "Your laptop now runs on pure espresso energy."
            case 12...15: return "Medical advice not included."
            default: return "Maximum brew reached. Your Mac is never going to sleep again."
            }
        }
    }
}
