import Foundation
import IOKit
import IOKit.ps

/// Whether the lid is closed and whether the Mac runs on battery.
///
/// The seam between the lid rules and the hardware. The app uses
/// `SystemMachineSensor`; tests use a fake they can open, close and unplug.
@MainActor
protocol MachineSensor: AnyObject {
    var isLidClosed: Bool { get }
    var isOnBattery: Bool { get }
}

/// Reads the real lid and power source through IOKit. Both reads are cheap,
/// so the brew controller simply asks on every tick.
@MainActor
final class SystemMachineSensor: MachineSensor {
    /// `AppleClamshellState` on the power management root. False on Macs
    /// without a lid.
    var isLidClosed: Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return false }
        defer { IOObjectRelease(root) }
        let state = IORegistryEntryCreateCFProperty(root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue()
        return state as? Bool ?? false
    }

    /// True when the battery, not the power adapter, is providing power.
    var isOnBattery: Bool {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue()
        else { return false }
        return (type as String) == kIOPSBatteryPowerValue
    }
}
