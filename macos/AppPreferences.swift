import Foundation

struct AppPreferencesState: Equatable {
    var enabled: Bool
    var autoCorrect: Bool
    var switchLayout: Bool
    var browserPaste: Bool
    var onboardingDone: Bool

    static let freshDefaults = AppPreferencesState(
        enabled: true,
        autoCorrect: true,
        switchLayout: true,
        browserPaste: true,
        onboardingDone: false
    )
}

final class AppPreferencesStore {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func loadState() -> AppPreferencesState {
        let enabled = defaults.object(forKey: "enabled") as? Bool ?? true
        let autoCorrect = defaults.object(forKey: "autoCorrectV1") as? Bool ?? true
        let switchLayout = defaults.object(forKey: "switchLayout") as? Bool ?? true
        let browserPaste = defaults.object(forKey: "browserPaste") as? Bool ?? true

        let explicitDone = defaults.bool(forKey: "onboardingDoneV1")
        let legacyDone = defaults.bool(forKey: "startupSetupV1") || defaults.bool(forKey: "autoSetupV1")
        if !explicitDone && legacyDone {
            defaults.set(true, forKey: "onboardingDoneV1")
        }

        return AppPreferencesState(
            enabled: enabled,
            autoCorrect: autoCorrect,
            switchLayout: switchLayout,
            browserPaste: browserPaste,
            onboardingDone: explicitDone || legacyDone
        )
    }

    func saveEnabled(_ value: Bool) { defaults.set(value, forKey: "enabled") }
    func saveAutoCorrect(_ value: Bool) { defaults.set(value, forKey: "autoCorrectV1") }
    func saveSwitchLayout(_ value: Bool) { defaults.set(value, forKey: "switchLayout") }
    func saveBrowserPaste(_ value: Bool) { defaults.set(value, forKey: "browserPaste") }

    func completeOnboarding(autoCorrect: Bool) {
        if defaults.object(forKey: "enabled") == nil { defaults.set(true, forKey: "enabled") }
        if defaults.object(forKey: "switchLayout") == nil { defaults.set(true, forKey: "switchLayout") }
        if defaults.object(forKey: "browserPaste") == nil { defaults.set(true, forKey: "browserPaste") }
        defaults.set(autoCorrect, forKey: "autoCorrectV1")
        defaults.set(true, forKey: "startupSetupV1")
        defaults.set(true, forKey: "autoSetupV1")
        defaults.set(true, forKey: "onboardingDoneV1")
    }
}
