import Foundation
import Testing
@testable import Caffinator

/// A fresh, empty UserDefaults suite per test, so nothing touches the user's settings.
func makeTestDefaults() -> UserDefaults {
    let name = "caffinator-tests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}

@Suite("Keep Awake settings")
struct KeepAwakeSettingsTests {
    @Test func firstRunUsesDisplayAndIdle() {
        let settings = KeepAwakeSettings(defaults: makeTestDefaults())
        #expect(settings.flags == [.display, .idle])
        #expect(settings.caffeinateArguments == ["-d", "-i"])
    }

    @Test func argumentsAlwaysComeOutInTheSameOrder() {
        var settings = KeepAwakeSettings(defaults: makeTestDefaults())
        settings.set(.user, on: true)
        settings.set(.disk, on: true)
        #expect(settings.caffeinateArguments == ["-d", "-i", "-m", "-u"])
    }

    @Test func choicesSurviveARestart() {
        let defaults = makeTestDefaults()
        var settings = KeepAwakeSettings(defaults: defaults)
        settings.set(.disk, on: true)
        settings.set(.display, on: false)
        let reloaded = KeepAwakeSettings(defaults: defaults)
        #expect(reloaded.flags == [.idle, .disk])
    }

    @Test func theLastFlagCannotBeTurnedOff() {
        var settings = KeepAwakeSettings(defaults: makeTestDefaults())
        settings.set(.display, on: false)
        #expect(!settings.canTurnOff(.idle))
        let changed = settings.set(.idle, on: false)
        #expect(!changed)
        #expect(settings.flags == [.idle])
    }

    @Test func settingAFlagToWhatItIsChangesNothing() {
        var settings = KeepAwakeSettings(defaults: makeTestDefaults())
        let changed = settings.set(.display, on: true)
        #expect(!changed)
    }

    @Test func unreadableSavedValueFallsBackToDefaults() {
        let defaults = makeTestDefaults()
        defaults.set("xyz", forKey: "keepAwakeFlags")
        #expect(KeepAwakeSettings(defaults: defaults).flags == KeepAwakeSettings.defaultFlags)
    }
}
