using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Windows.Automation;
using System.Windows.Automation.Text;

namespace Sammly.KeySwitch;

internal static class UIABridge
{
    private static readonly HashSet<string> BrowserProcesses = new(StringComparer.OrdinalIgnoreCase)
    {
        "chrome", "msedge", "brave", "firefox", "opera", "vivaldi", "arc"
    };

    private static readonly HashSet<string> BlockedAutoProcesses = new(StringComparer.OrdinalIgnoreCase)
    {
        "cmd", "powershell", "pwsh", "windowsterminal", "wt", "conhost",
        "mintty", "alacritty", "wezterm-gui", "code", "cursor", "devenv",
        "rider64", "idea64", "sublime_text", "1password", "bitwarden",
        "keepass", "keepassxc", "lastpass"
    };

    private static readonly string[] SensitiveHints =
    {
        "password", "passcode", "one-time code", "otp",
        "verification code", "secret key", "api key", "private key"
    };

    internal sealed record SelectionContext(
        AutomationElement Element,
        TextPattern Pattern,
        TextPatternRange Range,
        string Text,
        string ProcessName,
        bool IsBrowser
    );

    internal sealed record CaretContext(
        AutomationElement Element,
        TextPattern Pattern,
        TextPatternRange CaretRange,
        string Tail,
        bool AtStart,
        string ProcessName,
        bool IsBrowser
    );

    internal static string NormalizeSpaces(string s) => s.Replace('\u00A0', ' ');

    internal static bool IsBrowserProcess(string processName) => BrowserProcesses.Contains(processName);

    private static string GetProcessName(IntPtr hwnd)
    {
        try
        {
            if (Native.GetWindowThreadProcessId(hwnd, out uint pid) == 0 || pid == 0) return "";
            using var proc = Process.GetProcessById((int)pid);
            return proc.ProcessName;
        }
        catch { return ""; }
    }

    private static bool IsSafeEditableElement(AutomationElement el, bool autoMode, out string processName, out bool isBrowser, out string failReason)
    {
        processName = "";
        isBrowser = false;
        failReason = "";
        try
        {
            if (el.GetCurrentPropertyValue(AutomationElement.IsPasswordProperty, true) is bool isPwd && isPwd)
            {
                failReason = "password";
                return false;
            }
            if (!el.Current.IsEnabled)
            {
                failReason = "disabled";
                return false;
            }

            int pid = el.Current.ProcessId;
            if (pid > 0)
            {
                using var proc = Process.GetProcessById(pid);
                processName = proc.ProcessName;
            }
            isBrowser = BrowserProcesses.Contains(processName);

            var ct = el.Current.ControlType;
            bool editableControlType = ct == ControlType.Edit || ct == ControlType.Document ||
                (isBrowser && (ct == ControlType.Group || ct == ControlType.Pane || ct == ControlType.Custom));
            if (!editableControlType)
            {
                failReason = $"ct:{ct.ProgrammaticName}:{processName}";
                return false;
            }

            string cls = (el.Current.ClassName ?? "").ToLowerInvariant();
            string name = (el.Current.Name ?? "").ToLowerInvariant();
            string autoId = (el.Current.AutomationId ?? "").ToLowerInvariant();

            if (SensitiveHints.Any(h => name.Contains(h, StringComparison.Ordinal) || autoId.Contains(h, StringComparison.Ordinal)))
            {
                failReason = "sensitive";
                return false;
            }

            if (autoMode)
            {
                if (BlockedAutoProcesses.Contains(processName))
                {
                    failReason = $"blocked_proc:{processName}";
                    return false;
                }
                if (isBrowser && (cls.Contains("omnibox") || name.Contains("address and search") || name.Contains("search or enter address") || autoId.Contains("omnibox")))
                {
                    failReason = "omnibox";
                    return false;
                }
            }

            return true;
        }
        catch (Exception ex)
        {
            failReason = "safe_ex:" + ex.GetType().Name;
            return false;
        }
    }

    internal static SelectionContext? GetSelection(IntPtr hwnd) => GetSelection(hwnd, out _);

    internal static SelectionContext? GetSelection(IntPtr hwnd, out string reason)
    {
        reason = "ok";
        try
        {
            var el = AutomationElement.FocusedElement;
            if (el == null) { reason = "el_null"; return null; }
            if (!IsSafeEditableElement(el, autoMode: false, out string procName, out bool isBrowser, out string safeReason))
            {
                reason = safeReason;
                return null;
            }
            if (!el.TryGetCurrentPattern(TextPattern.Pattern, out var obj) || obj is not TextPattern pattern)
            {
                reason = $"no_tp:{el.Current.ControlType.ProgrammaticName}:{procName}";
                return null;
            }
            var ranges = pattern.GetSelection();
            if (ranges.Length != 1) { reason = $"sel_len:{ranges.Length}"; return null; }
            if (ranges[0].GetAttributeValue(TextPattern.IsReadOnlyAttribute) is bool readOnly && readOnly)
            {
                reason = "readonly";
                return null;
            }
            string text = ranges[0].GetText(4097);
            if (text.Length is 0 or > 4096) { reason = $"len:{text.Length}"; return null; }
            if (text.Any(c => c < 32 && c != '\t' && c != '\r' && c != '\n')) { reason = "ctrl_char"; return null; }
            return new SelectionContext(el, pattern, ranges[0], text, procName, isBrowser);
        }
        catch (Exception ex)
        {
            reason = "ex:" + ex.GetType().Name;
            return null;
        }
    }

    internal static CaretContext? GetCaretTail(IntPtr hwnd, int maxTail = AutoCorrection.MaxTail) =>
        GetCaretTail(hwnd, out _, maxTail);

    internal static CaretContext? GetCaretTail(IntPtr hwnd, out string reason, int maxTail = AutoCorrection.MaxTail)
    {
        reason = "ok";
        try
        {
            if (hwnd == IntPtr.Zero) { reason = "hwnd0"; return null; }
            if (!Native.IsNonImeKeyboardActive(hwnd)) { reason = "ime"; return null; }
            var el = AutomationElement.FocusedElement;
            if (el == null) { reason = "el_null"; return null; }
            if (!IsSafeEditableElement(el, autoMode: true, out string procName, out bool isBrowser, out string safeReason))
            {
                reason = safeReason;
                return null;
            }
            if (!el.TryGetCurrentPattern(TextPattern.Pattern, out var obj) || obj is not TextPattern pattern)
            {
                reason = $"no_tp:{el.Current.ControlType.ProgrammaticName}:{procName}";
                return null;
            }
            var ranges = pattern.GetSelection();
            if (ranges.Length != 1) { reason = $"sel_len:{ranges.Length}:{procName}"; return null; }
            var caret = ranges[0];
            if (caret.GetAttributeValue(TextPattern.IsReadOnlyAttribute) is bool readOnly && readOnly)
            {
                reason = $"readonly:{procName}";
                return null;
            }
            if (caret.CompareEndpoints(TextPatternRangeEndpoint.Start, caret, TextPatternRangeEndpoint.End) != 0)
            {
                reason = $"not_caret:{procName}";
                return null; // Text is selected; do not auto-correct.
            }

            var charScan = caret.Clone();
            int moved = Math.Abs(charScan.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -maxTail));
            if (moved < 4)
            {
                reason = $"moved:{moved}:{procName}";
                return null;
            }

            string charText = charScan.GetText(maxTail + 2) ?? "";
            bool atStart = moved < maxTail;

            // Isolate current paragraph when UIA TextPattern omits '\n' between Chromium <p> blocks.
            try
            {
                var oneBack = caret.Clone();
                if (Math.Abs(oneBack.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -1)) == 1)
                {
                    var paraScan = oneBack.Clone();
                    paraScan.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Paragraph, -1);
                    paraScan.MoveEndpointByRange(TextPatternRangeEndpoint.End, caret, TextPatternRangeEndpoint.End);
                    string paraText = paraScan.GetText(maxTail + 2) ?? "";
                    if (!string.IsNullOrEmpty(paraText) && paraText.Length < charText.Length && !charText.Contains('\n') && !charText.Contains('\r'))
                    {
                        return new CaretContext(el, pattern, caret, paraText, true, procName, isBrowser);
                    }
                }
            }
            catch
            {
                // Controls that omit Paragraph unit support fall back cleanly to character tail.
            }

            return new CaretContext(el, pattern, caret, charText, atStart, procName, isBrowser);
        }
        catch (Exception ex)
        {
            reason = "ex:" + ex.GetType().Name;
            return null;
        }
    }

    internal static TextPatternRange? SelectTrailingRange(CaretContext ctx, string expectedOriginal)
    {
        try
        {
            var range = ctx.CaretRange.Clone();
            int moved = Math.Abs(range.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -expectedOriginal.Length));
            if (moved != expectedOriginal.Length) return null;
            string actual = range.GetText(expectedOriginal.Length + 2) ?? "";
            if (NormalizeSpaces(actual) != NormalizeSpaces(expectedOriginal)) return null;
            range.Select();
            return range;
        }
        catch
        {
            return null;
        }
    }

    internal static bool VerifySelectionMatches(TextPattern pattern, TextPatternRange expectedRange, string expectedText, out string reason)
    {
        reason = "ok";
        try
        {
            var sel = pattern.GetSelection();
            if (sel.Length != 1) { reason = $"sel_len:{sel.Length}"; return false; }
            string actual = sel[0].GetText(expectedText.Length + 4) ?? "";
            bool textMatch = NormalizeSpaces(actual) == NormalizeSpaces(expectedText);
            int cmpStart = sel[0].CompareEndpoints(TextPatternRangeEndpoint.Start, expectedRange, TextPatternRangeEndpoint.Start);
            int cmpEnd = sel[0].CompareEndpoints(TextPatternRangeEndpoint.End, expectedRange, TextPatternRangeEndpoint.End);
            if (cmpStart != 0 || cmpEnd != 0)
            {
                if (textMatch && cmpEnd == 0)
                {
                    return true;
                }
                reason = $"cmp:{cmpStart},{cmpEnd},len:{actual.Length},match:{textMatch}";
                return false;
            }
            if (!textMatch) { reason = $"txt_len:{actual.Length}"; return false; }
            return true;
        }
        catch (Exception ex)
        {
            reason = "ex:" + ex.GetType().Name;
            return false;
        }
    }

    internal static bool VerifyTrailingTextAfterCaret(AutomationElement expectedEl, string expectedReplacement)
    {
        try
        {
            var focused = AutomationElement.FocusedElement;
            if (focused == null || !focused.GetRuntimeId().SequenceEqual(expectedEl.GetRuntimeId()))
                return false;
            if (focused.TryGetCurrentPattern(TextPattern.Pattern, out var obj) && obj is TextPattern pattern)
            {
                var sel = pattern.GetSelection();
                if (sel.Length == 1)
                {
                    var check = sel[0].Clone();
                    check.MoveEndpointByRange(TextPatternRangeEndpoint.Start, check, TextPatternRangeEndpoint.End);
                    int moved = Math.Abs(check.MoveEndpointByUnit(TextPatternRangeEndpoint.Start, TextUnit.Character, -expectedReplacement.Length));
                    if (moved == expectedReplacement.Length)
                    {
                        string actual = check.GetText(expectedReplacement.Length + 2) ?? "";
                        if (NormalizeSpaces(actual) == NormalizeSpaces(expectedReplacement))
                            return true;
                    }
                }
            }
            if (focused.Current.ControlType == ControlType.Edit &&
                focused.TryGetCurrentPattern(ValuePattern.Pattern, out var vpObj) &&
                vpObj is ValuePattern vp)
            {
                string val = NormalizeSpaces(vp.Current.Value ?? "");
                string exp = NormalizeSpaces(expectedReplacement);
                if (val.EndsWith(exp, StringComparison.Ordinal))
                    return true;
            }
            return false;
        }
        catch
        {
            return false;
        }
    }
}
