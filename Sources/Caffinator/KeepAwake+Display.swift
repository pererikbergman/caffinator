/// How each Keep Awake flag is shown in the popover.
extension KeepAwake {
    var title: String {
        switch self {
        case .display: return "Display"
        case .idle: return "System Idle Sleep"
        case .disk: return "Hard Disk"
        case .system: return "System Sleep"
        case .user: return "Declare User Active"
        }
    }

    var shortTitle: String {
        switch self {
        case .display: return "Display"
        case .idle: return "Idle"
        case .disk: return "Disk"
        case .system: return "AC"
        case .user: return "User"
        }
    }

    var detail: String {
        switch self {
        case .display: return "Keep the screen on"
        case .idle: return "Don't sleep when nobody is typing"
        case .disk: return "Keep disks from idling"
        case .system: return "Never sleep while plugged in"
        case .user: return "Act as if someone is using the Mac"
        }
    }

    var symbol: String {
        switch self {
        case .display: return "display"
        case .idle: return "moon.zzz"
        case .disk: return "internaldrive"
        case .system: return "powerplug"
        case .user: return "person.fill"
        }
    }
}
