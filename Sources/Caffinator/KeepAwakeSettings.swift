import Foundation

/// One `caffeinate` assertion the user can switch on and off.
enum KeepAwake: String, CaseIterable, Identifiable {
    case display = "d"
    case idle = "i"
    case disk = "m"
    case system = "s"
    case user = "u"

    var id: String { rawValue }
    /// The command-line flag, e.g. "-d".
    var flag: String { "-\(rawValue)" }
}

/// The Keep Awake flags the user picked, saved between launches.
///
/// Owns every rule about them: at least one stays on (caffeinate with no
/// flags silently falls back to blocking idle sleep), they always come out in
/// the same order, and how they are stored.
struct KeepAwakeSettings: Equatable {
    static let defaultFlags: Set<KeepAwake> = [.display, .idle]
    private static let key = "keepAwakeFlags"

    private let defaults: UserDefaults
    private(set) var flags: Set<KeepAwake>

    /// Loads the saved flags, or the defaults on first run.
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: Self.key) ?? ""
        let flags = Set(saved.compactMap { KeepAwake(rawValue: String($0)) })
        self.flags = flags.isEmpty ? Self.defaultFlags : flags
    }

    /// The flags that are on, always in the same order.
    var ordered: [KeepAwake] { KeepAwake.allCases.filter(flags.contains) }

    /// What to pass to caffeinate, e.g. ["-d", "-i"].
    var caffeinateArguments: [String] { ordered.map(\.flag) }

    func isOn(_ flag: KeepAwake) -> Bool { flags.contains(flag) }

    /// False for the last flag that is on.
    func canTurnOff(_ flag: KeepAwake) -> Bool { !isOn(flag) || flags.count > 1 }

    /// Turns a flag on or off and saves it. Returns false, and changes
    /// nothing, when it would turn off the last flag or nothing would change.
    @discardableResult
    mutating func set(_ flag: KeepAwake, on: Bool) -> Bool {
        guard on != isOn(flag), on || canTurnOff(flag) else { return false }
        if on { flags.insert(flag) } else { flags.remove(flag) }
        defaults.set(ordered.map(\.rawValue).joined(), forKey: Self.key)
        return true
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.flags == rhs.flags }
}
