import Foundation
struct Case: Decodable { let input: String; let output: String? }
let args = CommandLine.arguments
let engine = try KeyboardConverter(data: Data(contentsOf: URL(fileURLWithPath: args[1])))
let cases = try JSONDecoder().decode([Case].self, from: Data(contentsOf: URL(fileURLWithPath: args[2])))
for (index, test) in cases.enumerated() {
    guard engine.convert(test.input)?.text == test.output else { fatalError("Fixture \(index+1) failed") }
}
precondition(engine.convert(String(repeating:"a",count:4097)) == nil)
print("PASS: \(cases.count + 1) converter tests")
if args.count == 5 {
    struct AutoCase: Decodable { let tail: String; let atDocumentStart: Bool; let output: String? }
    let detector = try AutoCorrection(converter: engine, data: Data(contentsOf: URL(fileURLWithPath: args[3])))
    let automaticCases = try JSONDecoder().decode([AutoCase].self, from: Data(contentsOf: URL(fileURLWithPath: args[4])))
    for (index, test) in automaticCases.enumerated() {
        let candidate = detector.candidate(tail: test.tail, atDocumentStart: test.atDocumentStart)
        guard candidate?.replacement == test.output else { fatalError("Automatic fixture \(index+1) failed") }
        if let candidate { precondition(test.tail.hasSuffix(candidate.original)); precondition(candidate.replacement.hasSuffix(" ")) }
    }
    precondition(detector.candidate(tail: String(repeating: "a", count: 64) + " ", atDocumentStart: true) == nil)
    let vocabulary = try JSONDecoder().decode(AutoCorrection.Vocabulary.self, from: Data(contentsOf: URL(fileURLWithPath: args[3])))
    let unchanged = Set(vocabulary.arabic + vocabulary.english + vocabulary.protected)
    for token in unchanged { precondition(detector.candidate(tail: token + " ", atDocumentStart: true) == nil, "Known valid token changed") }
    print("PASS: \(automaticCases.count + 1) automatic detection tests; \(unchanged.count) known-word protection tests")

    // Isolated first-launch preferences tests (never touches standard UserDefaults)
    let suite = "com.sammly.keyswitch.unit.\(UUID().uuidString)"
    let isolated = UserDefaults(suiteName: suite)!
    defer { isolated.removePersistentDomain(forName: suite) }
    let store = AppPreferencesStore(defaults: isolated)

    let fresh = store.loadState()
    precondition(fresh == .freshDefaults, "Fresh defaults mismatch")
    precondition(fresh.enabled && fresh.autoCorrect && fresh.switchLayout && fresh.browserPaste && !fresh.onboardingDone)

    store.completeOnboarding(autoCorrect: false)
    let afterManualChoice = store.loadState()
    precondition(afterManualChoice.onboardingDone && !afterManualChoice.autoCorrect && afterManualChoice.enabled)

    let upgradeSuite = "com.sammly.keyswitch.upgrade.\(UUID().uuidString)"
    let upgradeDefaults = UserDefaults(suiteName: upgradeSuite)!
    defer { upgradeDefaults.removePersistentDomain(forName: upgradeSuite) }
    upgradeDefaults.set(false, forKey: "autoCorrectV1")
    upgradeDefaults.set(false, forKey: "switchLayout")
    upgradeDefaults.set(true, forKey: "startupSetupV1")
    upgradeDefaults.set(true, forKey: "autoSetupV1")
    let upgraded = AppPreferencesStore(defaults: upgradeDefaults).loadState()
    precondition(!upgraded.autoCorrect && !upgraded.switchLayout && upgraded.enabled && upgraded.onboardingDone, "Existing user prefs not preserved")
    print("PASS: 3 isolated onboarding & preference-preservation tests")
} else { fatalError("Expected layout, conversion fixtures, vocabulary and automatic fixtures") }
