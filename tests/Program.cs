using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.Versioning;
using System.Text.Json;
using Microsoft.Win32;
using Sammly.KeySwitch;

[assembly: SupportedOSPlatform("windows")]

var root = AppContext.BaseDirectory;
var jsonOpts = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };

var engine = new KeyboardConverter(File.ReadAllText(Path.Combine(root, "layout.json")));
var cases = JsonSerializer.Deserialize<Fixture[]>(File.ReadAllText(Path.Combine(root, "cases.json")), jsonOpts)!;
for (int i = 0; i < cases.Length; i++)
{
    if (engine.Convert(cases[i].Input)?.Text != cases[i].Output)
        throw new Exception($"Converter fixture {i + 1} failed");
}
if (engine.Convert(new string('a', 4097)) != null)
    throw new Exception("Length check failed");
Console.WriteLine($"PASS: {cases.Length + 1} converter tests");

var autoWordsJson = File.ReadAllText(Path.Combine(root, "auto-words.json"));
var detector = new AutoCorrection(engine, autoWordsJson, enableOsSpellChecker: true);
var autoCases = JsonSerializer.Deserialize<AutoFixture[]>(File.ReadAllText(Path.Combine(root, "auto-cases.json")), jsonOpts)!;
for (int i = 0; i < autoCases.Length; i++)
{
    var cand = detector.EvaluateCandidate(autoCases[i].Tail, autoCases[i].AtDocumentStart);
    if (cand?.Replacement != autoCases[i].Output)
        throw new Exception($"Automatic fixture {i + 1} failed: tail={autoCases[i].Tail}, got={cand?.Replacement}, exp={autoCases[i].Output}");
    if (cand != null)
    {
        if (!autoCases[i].Tail.EndsWith(cand.Original, StringComparison.Ordinal))
            throw new Exception($"Original suffix mismatch at {i + 1}");
        if (!cand.Replacement.EndsWith(" ", StringComparison.Ordinal))
            throw new Exception($"Replacement trailing space mismatch at {i + 1}");
    }
}
if (detector.EvaluateCandidate(new string('a', 64) + " ", true) != null)
    throw new Exception("Max tail check failed");

var vocab = JsonSerializer.Deserialize<AutoCorrection.Vocabulary>(autoWordsJson, jsonOpts)!;
var unchanged = new HashSet<string>(vocab.Arabic.Length + vocab.English.Length + vocab.Protected.Length, StringComparer.Ordinal);
foreach (var w in vocab.Arabic) unchanged.Add(w);
foreach (var w in vocab.English) unchanged.Add(w);
foreach (var w in vocab.Protected) unchanged.Add(w);
foreach (var token in unchanged)
{
    if (detector.EvaluateCandidate(token + " ", true) != null)
        throw new Exception($"Known valid token changed: {token}");
}
Console.WriteLine($"PASS: {autoCases.Length + 1} automatic detection tests; {unchanged.Count} known-word protection tests");

// Isolated Windows Registry settings & onboarding preservation tests (never touches real Software\Sammly\KeySwitch).
string testKey = $@"Software\Sammly\KeySwitchTest_{Guid.NewGuid():N}";
string testRunKey = $@"Software\Sammly\KeySwitchRunTest_{Guid.NewGuid():N}";
try
{
    var store = new SettingsStore(testKey, testRunKey, "SammlyKeySwitchTest");
    var fresh = store.LoadState();
    if (fresh != WindowsPreferencesState.FreshDefaults)
        throw new Exception("Fresh defaults mismatch");

    store.CompleteOnboarding(autoCorrect: false);
    var afterManual = store.LoadState();
    if (!afterManual.OnboardingDone || afterManual.AutoCorrect || !afterManual.Enabled || !afterManual.SwitchLayout || !afterManual.BrowserPaste)
        throw new Exception("Manual onboarding preference mismatch");

    if (!store.SetStartupEnabled(true, @"C:\Test\SammlyKeySwitch.exe") || !store.IsStartupEnabled(@"C:\Test\SammlyKeySwitch.exe"))
        throw new Exception("Startup registration test failed");
    if (!store.SetStartupEnabled(false, @"C:\Test\SammlyKeySwitch.exe") || store.IsStartupEnabled(@"C:\Test\SammlyKeySwitch.exe"))
        throw new Exception("Startup unregistration test failed");

    Console.WriteLine("PASS: 4 isolated Windows preferences & startup registry tests");
}
finally
{
    try { Registry.CurrentUser.DeleteSubKeyTree(testKey, false); } catch { }
    try { Registry.CurrentUser.DeleteSubKeyTree(testRunKey, false); } catch { }
}

internal sealed record Fixture(string Input, string? Output);
internal sealed record AutoFixture(string Tail, bool AtDocumentStart, string? Output);
