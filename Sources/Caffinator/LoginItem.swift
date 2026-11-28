import ServiceManagement

/// Whether Caffinator starts when the user logs in.
///
/// The app uses `SystemLoginItem`. Design snapshots use `FixedLoginItem`, so
/// they don't show the state of the machine they were rendered on.
protocol LoginItem {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

/// The real login item, through SMAppService.
struct SystemLoginItem: LoginItem {
    var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

/// A login item that never changes.
struct FixedLoginItem: LoginItem {
    let isEnabled: Bool
    func setEnabled(_ enabled: Bool) {}
}
