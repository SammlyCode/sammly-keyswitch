using System;
using Microsoft.Win32;

namespace Sammly.KeySwitch;

internal sealed record WindowsPreferencesState(
    bool Enabled,
    bool AutoCorrect,
    bool SwitchLayout,
    bool BrowserPaste,
    bool OnboardingDone
)
{
    internal static WindowsPreferencesState FreshDefaults => new(true, true, true, true, false);
}

internal sealed class SettingsStore
{
    private const string DefaultSettingsPath = @"Software\Sammly\KeySwitch";
    private const string DefaultRunPath = @"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string DefaultRunName = "SammlyKeySwitch";

    private readonly string settingsPath;
    private readonly string runPath;
    private readonly string runName;

    internal SettingsStore(string settingsPath = DefaultSettingsPath, string runPath = DefaultRunPath, string runName = DefaultRunName)
    {
        this.settingsPath = settingsPath;
        this.runPath = runPath;
        this.runName = runName;
    }

    internal WindowsPreferencesState LoadState()
    {
        bool enabled = ReadBool("Enabled", true);
        bool autoCorrect = ReadBool("AutoCorrect", true);
        bool switchLayout = ReadBool("SwitchLayout", true);
        bool browserPaste = ReadBool("BrowserPaste", true);
        bool explicitDone = ReadBool("OnboardingDone", false);

        // Preserve existing manual-only installs where settings already exist in Registry.
        bool legacyDone = HasKey("Enabled") || HasKey("SwitchLayout");
        if (!explicitDone && legacyDone)
        {
            WriteBool("OnboardingDone", true);
            if (!HasKey("AutoCorrect")) WriteBool("AutoCorrect", true);
        }

        return new WindowsPreferencesState(enabled, autoCorrect, switchLayout, browserPaste, explicitDone || legacyDone);
    }

    internal bool HasKey(string key)
    {
        try
        {
            using var k = Registry.CurrentUser.OpenSubKey(settingsPath);
            return k?.GetValue(key) != null;
        }
        catch { return false; }
    }

    internal bool ReadBool(string key, bool fallback)
    {
        try
        {
            using var k = Registry.CurrentUser.OpenSubKey(settingsPath);
            return k?.GetValue(key) is int v ? v != 0 : fallback;
        }
        catch { return fallback; }
    }

    internal void WriteBool(string key, bool value)
    {
        try
        {
            using var k = Registry.CurrentUser.CreateSubKey(settingsPath);
            k.SetValue(key, value ? 1 : 0, RegistryValueKind.DWord);
        }
        catch { }
    }

    internal void CompleteOnboarding(bool autoCorrect)
    {
        if (!HasKey("Enabled")) WriteBool("Enabled", true);
        if (!HasKey("SwitchLayout")) WriteBool("SwitchLayout", true);
        if (!HasKey("BrowserPaste")) WriteBool("BrowserPaste", true);
        WriteBool("AutoCorrect", autoCorrect);
        WriteBool("OnboardingDone", true);
    }

    internal bool IsStartupEnabled(string? processPath = null)
    {
        try
        {
            string? exe = processPath ?? Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe)) return false;
            using var k = Registry.CurrentUser.OpenSubKey(runPath);
            return string.Equals(k?.GetValue(runName) as string, "\"" + exe + "\"", StringComparison.OrdinalIgnoreCase);
        }
        catch { return false; }
    }

    internal bool SetStartupEnabled(bool enable, string? processPath = null)
    {
        try
        {
            string? exe = processPath ?? Environment.ProcessPath;
            if (string.IsNullOrEmpty(exe)) return false;
            using var k = Registry.CurrentUser.CreateSubKey(runPath);
            if (enable)
                k.SetValue(runName, "\"" + exe + "\"", RegistryValueKind.String);
            else
                k.DeleteValue(runName, false);
            return IsStartupEnabled(exe) == enable;
        }
        catch { return false; }
    }
}
