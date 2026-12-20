import Foundation

/// The rules for staying awake with the lid closed. A plain value with no
/// clock or I/O of its own: every observation brings the current time.
///
/// Plugged in, the Mac stays awake with the lid closed until the brew ends.
/// On battery it sleeps after `batteryLimit` with the lid closed, unless the
/// battery limit is turned off.
struct LidWatch: Equatable {
    /// How long the Mac stays awake on battery with the lid closed.
    static let batteryLimit: TimeInterval = 15 * 60

    /// What the sleep guard should do.
    enum Action: Equatable {
        /// Keep sleep disabled.
        case keepAwake
        /// Let the Mac sleep, and put it to sleep now.
        case sleep
    }

    /// When the lid was closed while on battery. nil when the lid is open or
    /// the Mac is plugged in. Unplugging with the lid closed starts it then.
    private(set) var closedOnBatterySince: Date?

    /// Feeds one look at the machine, and says what to do.
    mutating func observe(lidClosed: Bool, onBattery: Bool, batteryLimitOn: Bool, at now: Date) -> Action {
        if lidClosed && onBattery {
            if closedOnBatterySince == nil { closedOnBatterySince = now }
        } else {
            closedOnBatterySince = nil
        }
        guard batteryLimitOn, let since = closedOnBatterySince else { return .keepAwake }
        return now.timeIntervalSince(since) >= Self.batteryLimit ? .sleep : .keepAwake
    }

    /// Forgets the lid history, for the start of a new brew.
    mutating func reset() {
        closedOnBatterySince = nil
    }
}

/// The two lid switches, saved between launches.
struct LidSettings: Equatable {
    private static let enabledKey = "stayAwakeWithLidClosed"
    private static let batteryLimitKey = "lidBatteryLimit"

    private let defaults: UserDefaults
    /// Stay awake with the lid closed while brewing. Off on first run.
    private(set) var isEnabled: Bool
    /// Sleep after `LidWatch.batteryLimit` on battery. On on first run.
    private(set) var batteryLimitOn: Bool

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? false
        batteryLimitOn = defaults.object(forKey: Self.batteryLimitKey) as? Bool ?? true
    }

    mutating func setEnabled(_ on: Bool) {
        isEnabled = on
        defaults.set(on, forKey: Self.enabledKey)
    }

    mutating func setBatteryLimit(_ on: Bool) {
        batteryLimitOn = on
        defaults.set(on, forKey: Self.batteryLimitKey)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.isEnabled == rhs.isEnabled && lhs.batteryLimitOn == rhs.batteryLimitOn
    }
}
