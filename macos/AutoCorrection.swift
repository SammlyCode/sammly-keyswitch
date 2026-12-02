import Foundation
#if canImport(AppKit)
import AppKit
#endif

// Offline bidirectional keyboard-layout recognition.
// Combines curated vocabulary, protected code/tech tokens, structural filters,
// and macOS offline NSSpellChecker dictionaries + completion frequency ranking.
// No history, learning, telemetry, or network access.
struct AutoCorrection {
    struct Vocabulary: Decodable { let arabic: [String]; let english: [String]; let protected: [String] }
    struct Candidate { let original: String; let replacement: String; let direction: KeyboardConverter.Direction }

    private let converter: KeyboardConverter
    private let arabic: Set<String>
    private let english: Set<String>
    private let protected: Set<String>

    static let maxTail = 64

    // Uppercase ASCII keys that directly produce Arabic letters on Arabic-PC (not diacritics/symbols).
    private static let shiftedArabicLetterKeys: Set<UInt32> = [
        0x42, // B -> لآ
        0x47, // G -> لأ
        0x48, // H -> أ
        0x4E, // N -> آ
        0x54, // T -> لإ
        0x59  // Y -> إ
    ]

    // Punctuation/symbol keys on US QWERTY that map directly to Arabic letters on Arabic-PC.
    private static let arabicLayoutPunctuationKeys: Set<UInt32> = [
        0x27, // ' -> ط
        0x2C, // , -> و
        0x2E, // . -> ز
        0x2F, // / -> ظ
        0x3B, // ; -> ك
        0x5B, // [ -> ج
        0x5D, // ] -> د
        0x60  // ` -> ذ
    ]

    private static let commonTLDsOrExts: Set<String> = [
        "com", "org", "net", "io", "dev", "ai", "app", "co", "me", "edu", "gov",
        "sa", "ae", "eg", "uk", "de", "fr", "js", "ts", "tsx", "jsx", "py", "go",
        "rs", "rb", "md", "json", "yaml", "yml", "xml", "html", "css", "svg",
        "png", "jpg", "jpeg", "gif", "webp", "pdf", "txt", "csv", "zip", "dmg",
        "exe", "sh", "zsh", "swift", "kt", "java", "cpp", "hpp", "sql", "env"
    ]

    init(converter: KeyboardConverter, data: Data) throws {
        let words = try JSONDecoder().decode(Vocabulary.self, from: data)
        self.converter = converter
        self.arabic = Set(words.arabic)
        self.english = Set(words.english.map { $0.lowercased() })
        self.protected = Set(words.protected.map { $0.lowercased() })
    }

    static func isSpaceBoundary(_ scalar: UnicodeScalar) -> Bool {
        scalar.value == 0x0020 || scalar.value == 0x00A0
    }

    // Inspect only a bounded suffix ending with a single ordinary space (U+0020 or U+00A0).
    // A truncated token, double space, newline, tab, or ambiguous candidate is ignored.
    func candidate(tail: String, atDocumentStart: Bool) -> Candidate? {
        guard tail.utf16.count <= Self.maxTail,
              let lastScalar = tail.unicodeScalars.last,
              Self.isSpaceBoundary(lastScalar) else { return nil }

        let trailingSpace = String(lastScalar)
        let prefix = tail.dropLast()
        guard let lastBeforeSpace = prefix.last, !lastBeforeSpace.isWhitespace else { return nil }

        let word = String(prefix.reversed().prefix { !$0.isWhitespace }.reversed())
        guard word.count >= 3, word.utf16.count <= 32,
              atDocumentStart || word.count < prefix.count else { return nil }

        let beforeWord = prefix.dropLast(word.count)
        let previousWord: String? = {
            let trimmed = beforeWord.reversed().drop(while: { $0.isWhitespace })
            guard !trimmed.isEmpty else { return nil }
            let prev = String(trimmed.prefix { !$0.isWhitespace }.reversed())
            return prev.isEmpty ? nil : prev
        }()

        let lower = word.lowercased()
        guard !protected.contains(lower),
              !english.contains(lower),
              !arabic.contains(word),
              !looksLikeCodeURLOrIdentifier(word) else { return nil }

        let scalars = Array(word.unicodeScalars)
        let isLatinCandidate = scalars.allSatisfy { scalar in
            (97...122).contains(scalar.value)
                || Self.arabicLayoutPunctuationKeys.contains(scalar.value)
                || Self.shiftedArabicLetterKeys.contains(scalar.value)
        }
        let isArabicCandidate = scalars.allSatisfy { scalar in
            (0x0621...0x063A).contains(scalar.value)
                || (0x0641...0x064A).contains(scalar.value)
                || (0xFEF5...0xFEFC).contains(scalar.value)
        }

        guard isLatinCandidate != isArabicCandidate,
              let converted = converter.convert(word) else { return nil }

        if isLatinCandidate {
            guard converted.direction == .arabic,
                  evaluateLatinToArabic(original: word, converted: converted.text) else { return nil }
        } else {
            guard converted.direction == .english,
                  evaluateArabicToEnglish(original: word, converted: converted.text, previousWord: previousWord) else { return nil }
        }

        return Candidate(
            original: word + trailingSpace,
            replacement: converted.text + " ",
            direction: converted.direction
        )
    }

    private func evaluateLatinToArabic(original: String, converted: String) -> Bool {
        let scalars = Array(original.unicodeScalars)
        let pureAsciiAlpha = scalars.allSatisfy { (65...90).contains($0.value) || (97...122).contains($0.value) }

        // If the original Latin word is already valid English, never replace it.
        if pureAsciiAlpha && isValidEnglishSpelling(original) {
            return false
        }
        // Contractions like don't / it's / let's should remain English.
        if original.contains("'"), isValidEnglishSpelling(original) {
            return false
        }

        // Converted Arabic must consist purely of Arabic letters.
        let convertedIsPureArabic = converted.unicodeScalars.allSatisfy {
            (0x0621...0x063A).contains($0.value) || (0x0641...0x064A).contains($0.value)
        }
        guard convertedIsPureArabic else { return false }

        // Tier 1: Curated Arabic vocabulary.
        if arabic.contains(converted) {
            return true
        }

        // Tier 2: Offline macOS Arabic dictionary + frequency rank filter.
        // 3-letter pure ASCII words have high abjad collision rates with tech acronyms,
        // so require >= 4 characters OR an explicit Arabic-layout punctuation key (e.g. ];',./`).
        let hasLayoutPunct = scalars.contains { Self.arabicLayoutPunctuationKeys.contains($0.value) }
        guard original.count >= 4 || hasLayoutPunct else { return false }

        // Avoid converting path-like tokens where the segment before '/' is an English/ASCII identifier.
        if let slashIdx = original.firstIndex(of: "/") {
            let head = String(original[..<slashIdx])
            if head.count >= 2, head.unicodeScalars.allSatisfy({ (97...122).contains($0.value) }),
               english.contains(head) || protected.contains(head) || isValidEnglishSpelling(head) {
                return false
            }
        }

        return isHighConfidenceArabicWord(converted)
    }

    private func evaluateArabicToEnglish(original: String, converted: String, previousWord: String?) -> Bool {
        // Converted English must be pure lowercase ASCII a-z (or valid internal apostrophe like let's).
        let enScalars = Array(converted.unicodeScalars)
        let isPureEn = enScalars.allSatisfy { (97...122).contains($0.value) }
        guard isPureEn, converted.count >= 3 else { return false }

        let arValid = isValidArabicSpelling(original)

        // Tier 1: Curated high-frequency English vocabulary.
        if english.contains(converted) {
            // If the original token is also a valid Arabic word (e.g. "اخص" vs "how"),
            // only convert when not clearly continuing an Arabic sentence.
            if arValid, let prev = previousWord, isArabicScriptWord(prev), isValidArabicSpelling(prev) {
                return false
            }
            return true
        }

        // Tier 2: Offline macOS English dictionary.
        // Never overwrite a valid Arabic word with an uncurated English word.
        guard !arValid else { return false }
        guard isValidEnglishSpelling(converted) else { return false }

        if converted.count >= 4 {
            return true
        }
        return isHighFrequencyEnglishThreeLetterWord(converted)
    }

    private func looksLikeCodeURLOrIdentifier(_ word: String) -> Bool {
        let lower = word.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("www.") ||
           lower.hasPrefix("./") || lower.hasPrefix("../") || lower.hasPrefix("~/") ||
           lower.hasPrefix("/") || lower.hasPrefix("-") {
            return true
        }
        if lower.contains("://") || lower.contains("@") || lower.contains("_") {
            return true
        }
        let scalars = Array(word.unicodeScalars)
        if scalars.contains(where: { (48...57).contains($0.value) }) { // digits
            return true
        }

        // Reject domain/file patterns like foo.bar, main.swift, sammly.com
        if word.contains(".") {
            let parts = lower.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count >= 2, let last = parts.last, Self.commonTLDsOrExts.contains(String(last)) {
                return true
            }
            // If there's an internal '.' between two multi-char ASCII words, treat as identifier/domain.
            if parts.count == 2, parts[0].count >= 2, parts[1].count >= 2,
               parts[0].unicodeScalars.allSatisfy({ (97...122).contains($0.value) }),
               parts[1].unicodeScalars.allSatisfy({ (97...122).contains($0.value) }) {
                return true
            }
        }

        // Reject ALL_CAPS or excessive uppercase (e.g. API, HTML, HGS).
        let uppercaseCount = scalars.filter { (65...90).contains($0.value) }.count
        if uppercaseCount >= 2 && (uppercaseCount == scalars.count || uppercaseCount * 2 >= scalars.count) {
            return true
        }

        // Reject CamelCase (lowercase followed by uppercase that isn't a known shifted Arabic key, or >1 uppercase).
        if uppercaseCount >= 1 {
            if uppercaseCount > 1 { return true }
            // Single uppercase inside word: only allow shifted Arabic letter keys at start or valid position,
            // and reject if splitting at uppercase yields valid English subwords (e.g. keySwitch, myHandler).
            if let firstUpper = word.firstIndex(where: { $0.isUppercase }), firstUpper != word.startIndex {
                let left = String(word[..<firstUpper])
                let right = String(word[firstUpper...])
                if left.count >= 2, right.count >= 2,
                   isValidEnglishSpelling(left) || isValidEnglishSpelling(right) {
                    return true
                }
            }
        }

        // Reject 3+ identical consecutive characters (e.g. zzzzzz, aaa).
        var run = 1
        for i in 1..<scalars.count {
            if scalars[i] == scalars[i - 1] {
                run += 1
                if run >= 3 { return true }
            } else {
                run = 1
            }
        }

        return false
    }

    private func isArabicScriptWord(_ word: String) -> Bool {
        !word.isEmpty && word.unicodeScalars.allSatisfy {
            (0x0621...0x063A).contains($0.value) || (0x0641...0x064A).contains($0.value)
        }
    }

    private func isValidEnglishSpelling(_ word: String) -> Bool {
        #if canImport(AppKit)
        let checker = NSSpellChecker.shared
        let miss = checker.checkSpelling(of: word, startingAt: 0, language: "en", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
        if miss.location == NSNotFound { return true }
        let lower = word.lowercased()
        if lower != word {
            return checker.checkSpelling(of: lower, startingAt: 0, language: "en", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
        }
        return false
        #else
        return false
        #endif
    }

    private func isHighFrequencyEnglishThreeLetterWord(_ word: String) -> Bool {
        #if canImport(AppKit)
        let checker = NSSpellChecker.shared
        let len = (word as NSString).length
        guard let completions = checker.completions(forPartialWordRange: NSRange(location: 0, length: len), in: word, language: "en", inSpellDocumentWithTag: 0),
              let idx = completions.firstIndex(where: { $0.caseInsensitiveCompare(word) == .orderedSame }) else {
            return false
        }
        return idx <= 2
        #else
        return false
        #endif
    }

    private func isValidArabicSpelling(_ word: String) -> Bool {
        #if canImport(AppKit)
        let checker = NSSpellChecker.shared
        return checker.checkSpelling(of: word, startingAt: 0, language: "ar", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
        #else
        return false
        #endif
    }

    private func isHighConfidenceArabicWord(_ word: String) -> Bool {
        #if canImport(AppKit)
        let checker = NSSpellChecker.shared
        guard checker.checkSpelling(of: word, startingAt: 0, language: "ar", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound else {
            return false
        }
        let len = (word as NSString).length
        guard let completions = checker.completions(forPartialWordRange: NSRange(location: 0, length: len), in: word, language: "ar", inSpellDocumentWithTag: 0),
              let idx = completions.firstIndex(of: word) else {
            return false
        }
        // Rank <= 4 accepts common Arabic words while rejecting rare/truncated stems like "السلا" (rank 5).
        return idx <= 4
        #else
        return false
        #endif
    }
}
