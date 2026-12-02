import Carbon
import Foundation

enum InputSourceManager {
    private static let arabicLayoutIDs = [
        "com.apple.keylayout.ArabicPC",
        "com.apple.keylayout.Arabic-PC",
        "com.apple.keylayout.Arabic",
        "com.apple.keylayout.Arabic-QWERTY",
        "com.apple.keylayout.Arabic-NorthAfrica"
    ]

    private static let englishLayoutIDs = [
        "com.apple.keylayout.ABC",
        "com.apple.keylayout.US",
        "com.apple.keylayout.USInternational-PC",
        "com.apple.keylayout.British"
    ]

    static func currentSourceID() -> String? {
        let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return nil }
        return Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
    }

    static func isKeyboardLayoutActive() -> Bool {
        let source = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        guard let ptr = TISGetInputSourceProperty(source, kTISPropertyInputSourceCategory) else { return true }
        let category = Unmanaged<CFString>.fromOpaque(ptr).takeUnretainedValue() as String
        return category == (kTISCategoryKeyboardInputSource as String)
    }

    static func selectLayout(_ direction: KeyboardConverter.Direction) -> Bool {
        let preferredIDs = direction == .arabic ? arabicLayoutIDs : englishLayoutIDs
        let targetLang = direction == .arabic ? "ar" : "en"

        if let currentID = currentSourceID(), preferredIDs.contains(currentID) {
            return true
        }

        for id in preferredIDs {
            let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
            guard let list = TISCreateInputSourceList(filter, false)?.takeRetainedValue() as? [TISInputSource],
                  let source = list.first else { continue }
            if TISSelectInputSource(source) == noErr {
                return true
            }
        }

        // Dynamic fallback across all enabled selectable keyboard input sources matching language.
        let categoryFilter = [
            kTISPropertyInputSourceCategory as String: kTISCategoryKeyboardInputSource as String,
            kTISPropertyInputSourceIsSelectCapable as String: kCFBooleanTrue as Any,
            kTISPropertyInputSourceIsEnabled as String: kCFBooleanTrue as Any
        ] as CFDictionary
        guard let allSources = TISCreateInputSourceList(categoryFilter, false)?.takeRetainedValue() as? [TISInputSource] else {
            return false
        }
        for source in allSources {
            guard let langsPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else { continue }
            let langs = Unmanaged<CFArray>.fromOpaque(langsPtr).takeUnretainedValue() as? [String] ?? []
            if langs.contains(where: { $0 == targetLang || $0.hasPrefix(targetLang + "-") || $0.hasPrefix(targetLang + "_") }) {
                if TISSelectInputSource(source) == noErr {
                    return true
                }
            }
        }
        return false
    }
}
