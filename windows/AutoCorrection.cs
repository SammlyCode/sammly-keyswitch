using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text.Json;

namespace Sammly.KeySwitch;

internal sealed class AutoCorrection
{
    internal sealed class Vocabulary
    {
        public string[] Arabic { get; init; } = Array.Empty<string>();
        public string[] English { get; init; } = Array.Empty<string>();
        public string[] Protected { get; init; } = Array.Empty<string>();
    }

    internal sealed record Candidate(string Original, string Replacement, KeyboardConverter.Direction Direction);

    internal const int MaxTail = 64;

    private readonly KeyboardConverter converter;
    private readonly HashSet<string> arabic;
    private readonly HashSet<string> english;
    private readonly HashSet<string> protectedWords;
    private readonly WindowsSpellChecker? spellChecker;

    // Fallback offline Arabic words beyond shared/auto-words.json when Windows lacks the optional Arabic FOD pack.
    private static readonly string[] ExtraOfflineArabic =
    {
        "القاموس", "الحديقة", "التكوين", "سبحان", "المشكلة", "الرسالة", "التحديث",
        "الصديق", "صديقي", "الكتابة", "المفتاح", "السيارة", "الشجرة", "المدينة",
        "هذا", "هذه", "ذلك", "تلك", "هنا", "هناك", "كان", "كانت", "يكون",
        "الذي", "التي", "الذين", "حيث", "بين", "بعد", "قبل", "عند", "غير", "مثل"
    };

    private static readonly HashSet<string> AmbiguousArabicTokens = new(StringComparer.Ordinal) { "اخص" };

    private static readonly HashSet<char> ShiftedArabicLetterKeys = new() { 'B', 'G', 'H', 'N', 'T', 'Y' };
    private static readonly HashSet<char> ArabicLayoutPunctuationKeys = new() { '\'', ',', '.', '/', ';', '[', ']', '`' };
    private static readonly HashSet<string> CommonTLDsOrExts = new(StringComparer.Ordinal)
    {
        "com", "org", "net", "io", "dev", "ai", "app", "co", "me", "edu", "gov",
        "sa", "ae", "eg", "uk", "de", "fr", "js", "ts", "tsx", "jsx", "py", "go",
        "rs", "rb", "md", "json", "yaml", "yml", "xml", "html", "css", "svg",
        "png", "jpg", "jpeg", "gif", "webp", "pdf", "txt", "csv", "zip", "dmg",
        "exe", "sh", "zsh", "swift", "kt", "java", "cpp", "hpp", "sql", "env"
    };

    internal AutoCorrection(KeyboardConverter converter, string json, bool enableOsSpellChecker = true)
    {
        var words = JsonSerializer.Deserialize<Vocabulary>(
            json,
            new JsonSerializerOptions { PropertyNameCaseInsensitive = true }
        ) ?? throw new InvalidOperationException("Invalid auto-words JSON");

        this.converter = converter;
        arabic = new HashSet<string>(words.Arabic, StringComparer.Ordinal);
        foreach (var extra in ExtraOfflineArabic) arabic.Add(extra);
        english = new HashSet<string>(words.English.Select(w => w.ToLowerInvariant()), StringComparer.Ordinal);
        protectedWords = new HashSet<string>(words.Protected.Select(w => w.ToLowerInvariant()), StringComparer.Ordinal);
        spellChecker = enableOsSpellChecker ? WindowsSpellChecker.TryCreate() : null;
    }

    internal static bool IsSpaceBoundary(char ch) => ch == ' ' || ch == '\u00A0';

    internal Candidate? EvaluateCandidate(string tail, bool atDocumentStart)
    {
        if (string.IsNullOrEmpty(tail) || tail.Length > MaxTail) return null;
        char lastChar = tail[^1];
        if (!IsSpaceBoundary(lastChar)) return null;

        string prefix = tail[..^1];
        if (prefix.Length == 0 || char.IsWhiteSpace(prefix[^1])) return null;

        int wordStart = prefix.Length;
        while (wordStart > 0 && !char.IsWhiteSpace(prefix[wordStart - 1])) wordStart--;
        string word = prefix[wordStart..];
        if (word.Length < 3 || word.Length > 32) return null;
        if (!atDocumentStart && word.Length >= prefix.Length) return null;

        string? previousWord = null;
        int prevEnd = wordStart;
        while (prevEnd > 0 && char.IsWhiteSpace(prefix[prevEnd - 1])) prevEnd--;
        if (prevEnd > 0)
        {
            int prevStart = prevEnd;
            while (prevStart > 0 && !char.IsWhiteSpace(prefix[prevStart - 1])) prevStart--;
            previousWord = prefix[prevStart..prevEnd];
        }

        string lower = word.ToLowerInvariant();
        if (protectedWords.Contains(lower) || english.Contains(lower) || arabic.Contains(word) || LooksLikeCodeUrlOrIdentifier(word))
            return null;

        bool isLatin = word.All(c => (c >= 'a' && c <= 'z') || ArabicLayoutPunctuationKeys.Contains(c) || ShiftedArabicLetterKeys.Contains(c));
        bool isArabic = word.All(IsArabicLetter);
        if (isLatin == isArabic) return null;

        var converted = converter.Convert(word);
        if (converted == null) return null;

        if (isLatin)
        {
            if (converted.Target != KeyboardConverter.Direction.Arabic) return null;
            if (!EvaluateLatinToArabic(word, converted.Text)) return null;
        }
        else
        {
            if (converted.Target != KeyboardConverter.Direction.English) return null;
            if (!EvaluateArabicToEnglish(word, converted.Text, previousWord)) return null;
        }

        return new Candidate(word + lastChar, converted.Text + " ", converted.Target);
    }

    private bool EvaluateLatinToArabic(string original, string converted)
    {
        bool pureAsciiAlpha = original.All(c => (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z'));
        if (pureAsciiAlpha && IsValidEnglishSpelling(original)) return false;
        if (original.Contains('\'') && IsValidEnglishSpelling(original)) return false;
        if (!converted.All(c => (c >= '\u0621' && c <= '\u063A') || (c >= '\u0641' && c <= '\u064A'))) return false;

        if (arabic.Contains(converted)) return true;

        bool hasLayoutPunct = original.Any(ArabicLayoutPunctuationKeys.Contains);
        if (original.Length < 4 && !hasLayoutPunct) return false;

        int slashIdx = original.IndexOf('/');
        if (slashIdx >= 2)
        {
            string head = original[..slashIdx];
            if (head.All(c => c >= 'a' && c <= 'z') &&
                (english.Contains(head) || protectedWords.Contains(head) || IsValidEnglishSpelling(head)))
            {
                return false;
            }
        }

        // Conservative: if OS Arabic spellchecker is present, require valid spelling and avoid known truncated stems like السلا.
        if (spellChecker != null && spellChecker.HasArabic && converted != "السلا")
        {
            return spellChecker.IsArabicValid(converted);
        }
        return false;
    }

    private bool EvaluateArabicToEnglish(string original, string converted, string? previousWord)
    {
        if (converted.Length < 3 || !converted.All(c => c >= 'a' && c <= 'z')) return false;
        bool arValid = AmbiguousArabicTokens.Contains(original) || IsValidArabicSpelling(original);

        if (english.Contains(converted))
        {
            if (arValid && previousWord != null && previousWord.All(IsArabicLetter) && IsValidArabicContextWord(previousWord))
                return false;
            return true;
        }

        if (arValid) return false;
        return converted.Length >= 4 && IsValidEnglishSpelling(converted);
    }

    private bool IsValidArabicContextWord(string word) => arabic.Contains(word) || IsValidArabicSpelling(word);

    private static bool IsArabicLetter(char c) =>
        (c >= '\u0621' && c <= '\u063A') || (c >= '\u0641' && c <= '\u064A') || (c >= '\uFEF5' && c <= '\uFEFC');

    private bool LooksLikeCodeUrlOrIdentifier(string word)
    {
        string lower = word.ToLowerInvariant();
        if (lower.StartsWith("http://", StringComparison.Ordinal) ||
            lower.StartsWith("https://", StringComparison.Ordinal) ||
            lower.StartsWith("www.", StringComparison.Ordinal) ||
            lower.StartsWith("./", StringComparison.Ordinal) ||
            lower.StartsWith("../", StringComparison.Ordinal) ||
            lower.StartsWith("~/", StringComparison.Ordinal) ||
            lower.StartsWith("/", StringComparison.Ordinal) ||
            lower.StartsWith("-", StringComparison.Ordinal))
        {
            return true;
        }
        if (lower.Contains("://", StringComparison.Ordinal) || lower.Contains('@') || lower.Contains('_'))
            return true;
        if (word.Any(char.IsDigit))
            return true;

        if (word.Contains('.'))
        {
            var parts = lower.Split('.');
            if (parts.Length >= 2 && CommonTLDsOrExts.Contains(parts[^1])) return true;
            if (parts.Length == 2 && parts[0].Length >= 2 && parts[1].Length >= 2 &&
                parts[0].All(c => c >= 'a' && c <= 'z') && parts[1].All(c => c >= 'a' && c <= 'z'))
            {
                return true;
            }
        }

        int upperCount = word.Count(c => c >= 'A' && c <= 'Z');
        if (upperCount >= 2 && (upperCount == word.Length || upperCount * 2 >= word.Length))
            return true;

        if (upperCount >= 1)
        {
            if (upperCount > 1) return true;
            int idx = -1;
            for (int i = 0; i < word.Length; i++)
            {
                if (char.IsUpper(word[i])) { idx = i; break; }
            }
            if (idx > 0)
            {
                string left = word[..idx];
                string right = word[idx..];
                if (left.Length >= 2 && right.Length >= 2 &&
                    (IsValidEnglishSpelling(left) || IsValidEnglishSpelling(right)))
                {
                    return true;
                }
            }
        }

        int run = 1;
        for (int i = 1; i < word.Length; i++)
        {
            if (word[i] == word[i - 1])
            {
                run++;
                if (run >= 3) return true;
            }
            else
            {
                run = 1;
            }
        }

        return false;
    }

    private bool IsValidEnglishSpelling(string word) =>
        spellChecker?.IsEnglishValid(word) ?? false;

    private bool IsValidArabicSpelling(string word) =>
        spellChecker?.IsArabicValid(word) ?? false;
}

internal sealed class WindowsSpellChecker
{
    private static readonly Guid ClsidSpellCheckerFactory = new("7AB36653-1796-484B-BDFA-E74F1DB7C1DC");

    [ComImport, Guid("8E018A9D-2415-4677-BF08-794EA61F94BB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface ISpellCheckerFactory
    {
        [PreserveSig] int get_SupportedLanguages(out IntPtr value);
        [PreserveSig] int IsSupported([MarshalAs(UnmanagedType.LPWStr)] string languageTag, [MarshalAs(UnmanagedType.Bool)] out bool value);
        [PreserveSig] int CreateSpellChecker([MarshalAs(UnmanagedType.LPWStr)] string languageTag, out ISpellChecker? value);
    }

    [ComImport, Guid("B6FD0B71-E2BC-4653-8D05-F197E412770B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface ISpellChecker
    {
        [PreserveSig] int get_LanguageTag(out IntPtr value);
        [PreserveSig] int Check([MarshalAs(UnmanagedType.LPWStr)] string text, out IEnumSpellingError? value);
    }

    [ComImport, Guid("803E3BD4-2828-4410-8290-418D1D73C762"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IEnumSpellingError
    {
        [PreserveSig] int Next(out IntPtr value);
    }

    private readonly ISpellChecker? enChecker;
    private readonly ISpellChecker? arChecker;

    internal bool HasEnglish => enChecker != null;
    internal bool HasArabic => arChecker != null;

    private WindowsSpellChecker(ISpellChecker? en, ISpellChecker? ar)
    {
        enChecker = en;
        arChecker = ar;
    }

    internal static WindowsSpellChecker? TryCreate()
    {
        try
        {
            var type = Type.GetTypeFromCLSID(ClsidSpellCheckerFactory, false);
            if (type == null) return null;
            if (Activator.CreateInstance(type) is not ISpellCheckerFactory factory) return null;

            ISpellChecker? en = CreateIfSupported(factory, "en-US") ?? CreateIfSupported(factory, "en");
            ISpellChecker? ar = CreateIfSupported(factory, "ar-SA") ?? CreateIfSupported(factory, "ar-EG") ?? CreateIfSupported(factory, "ar");
            return new WindowsSpellChecker(en, ar);
        }
        catch
        {
            return null;
        }
    }

    private static ISpellChecker? CreateIfSupported(ISpellCheckerFactory factory, string tag)
    {
        try
        {
            if (factory.IsSupported(tag, out bool supported) == 0 && supported &&
                factory.CreateSpellChecker(tag, out var checker) == 0)
            {
                return checker;
            }
        }
        catch { }
        return null;
    }

    internal bool IsEnglishValid(string word) => CheckValid(enChecker, word) || CheckValid(enChecker, word.ToLowerInvariant());
    internal bool IsArabicValid(string word) => CheckValid(arChecker, word);

    private static bool CheckValid(ISpellChecker? checker, string word)
    {
        if (checker == null || string.IsNullOrEmpty(word)) return false;
        try
        {
            if (checker.Check(word, out var errors) != 0 || errors == null) return false;
            try
            {
                int hr = errors.Next(out IntPtr errPtr);
                if (hr == 0 && errPtr != IntPtr.Zero)
                {
                    Marshal.Release(errPtr);
                    return false;
                }
                return hr == 1; // S_FALSE => no spelling errors
            }
            finally
            {
                Marshal.ReleaseComObject(errors);
            }
        }
        catch
        {
            return false;
        }
    }
}
