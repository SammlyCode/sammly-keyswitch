using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace Sammly.KeySwitch;

internal static class Program
{
    [STAThread]
    private static void Main(string[] args)
    {
        bool smoke = args.Any(a => string.Equals(a, "--smoke-test", StringComparison.OrdinalIgnoreCase));
        string? smokeLog = args.FirstOrDefault(a => a.StartsWith("--smoke-log=", StringComparison.OrdinalIgnoreCase))?["--smoke-log=".Length..];
        string? diagLog = args.FirstOrDefault(a => a.StartsWith("--diag-log=", StringComparison.OrdinalIgnoreCase))?["--diag-log=".Length..];
        using var single = new Mutex(true, @"Local\SammlyKeySwitch", out bool first);
        if (!first) return;
        ApplicationConfiguration.Initialize();
        try
        {
            using var tray = new KeySwitchTray(smoke, smokeLog, diagLog);
            Application.Run(tray);
        }
        catch (Exception ex)
        {
            if (smoke)
            {
                if (!string.IsNullOrEmpty(smokeLog)) File.WriteAllText(smokeLog, "FAIL: " + ex.Message);
                Environment.ExitCode = 1;
                return;
            }
            MessageBox.Show(
                "Sammly KeySwitch could not start. Please reinstall from the official release.",
                "Sammly KeySwitch",
                MessageBoxButtons.OK,
                MessageBoxIcon.Error
            );
        }
    }
}

internal sealed class ShortcutWindow : NativeWindow, IDisposable
{
    internal event Action? Pressed;
    private bool registered;

    internal ShortcutWindow() => CreateHandle(new CreateParams { Caption = "Sammly KeySwitch shortcut" });

    internal bool Enable(bool value)
    {
        if (registered)
        {
            Native.UnregisterHotKey(Handle, 1);
            registered = false;
        }
        if (!value) return true;
        return registered = Native.RegisterHotKey(Handle, 1, 0x0001 | 0x0002 | 0x4000, 0x4C); // Alt+Ctrl+NoRepeat, L
    }

    protected override void WndProc(ref Message m)
    {
        if (m.Msg == Native.WM_HOTKEY && m.WParam.ToInt32() == 1)
            Pressed?.Invoke();
        else
            base.WndProc(ref m);
    }

    public void Dispose()
    {
        Enable(false);
        DestroyHandle();
    }
}

internal sealed class KeySwitchTray : ApplicationContext
{
    private const string AppName = "Sammly KeySwitch";
    private readonly SettingsStore settings = new();
    private readonly ShortcutWindow window = new();
    private readonly NotifyIcon tray = new();
    private readonly ContextMenuStrip menu = new();
    private readonly ToolStripMenuItem statusItem = new("Ready · جاهز") { Enabled = false };
    private readonly ToolStripMenuItem enableItem = new("Enabled · تفعيل");
    private readonly ToolStripMenuItem autoItem = new("Auto Correct · تصحيح تلقائي");
    private readonly ToolStripMenuItem monitorItem = new("Monitor: waiting for Space · المسافة") { Enabled = false };
    private readonly ToolStripMenuItem layoutItem = new("Switch keyboard · تبديل اللغة");
    private readonly ToolStripMenuItem browserItem = new("Browser compatibility · توافق المتصفح");
    private readonly ToolStripMenuItem startupItem = new("Start with Windows · بدء التشغيل");

    private readonly KeyboardConverter converter;
    private readonly AutoCorrection? autoCorrection;
    private readonly Icon icon;
    private readonly SynchronizationContext uiContext;

    private Native.LowLevelKeyboardProc? hookProc;
    private IntPtr hookHandle = IntPtr.Zero;
    private long automaticEpoch;
    private bool spaceSeen;
    private bool enabled;
    private bool autoEnabled;
    private bool switchLayout;
    private bool browserPaste;
    private bool busy;
    private readonly string? diagLogPath;

    private void Diag(string stage)
    {
        if (string.IsNullOrEmpty(diagLogPath)) return;
        try
        {
            File.AppendAllText(diagLogPath, $"[{DateTime.UtcNow:HH:mm:ss.fff}] {stage}{Environment.NewLine}");
        }
        catch { }
    }

    internal KeySwitchTray(bool smokeTest = false, string? smokeLog = null, string? diagLog = null)
    {
        diagLogPath = diagLog;
        uiContext = SynchronizationContext.Current ?? new WindowsFormsSynchronizationContext();
        string baseDir = AppContext.BaseDirectory;
        converter = new KeyboardConverter(File.ReadAllText(Path.Combine(baseDir, "layout.json")));

        string autoWordsPath = Path.Combine(baseDir, "auto-words.json");
        if (File.Exists(autoWordsPath))
        {
            autoCorrection = new AutoCorrection(converter, File.ReadAllText(autoWordsPath));
        }

        var state = settings.LoadState();
        enabled = state.Enabled;
        autoEnabled = state.AutoCorrect;
        switchLayout = state.SwitchLayout;
        browserPaste = state.BrowserPaste;

        string iconPath = Path.Combine(baseDir, "sammly.ico");
        icon = File.Exists(iconPath) ? new Icon(iconPath) : (Icon)SystemIcons.Application.Clone();
        tray.Icon = icon;
        tray.Text = AppName;
        tray.ContextMenuStrip = menu;

        menu.Items.Add(new ToolStripMenuItem(AppName + " · 1") { Enabled = false });
        menu.Items.Add(statusItem);
        menu.Items.Add(new ToolStripSeparator());

        enableItem.Click += (_, _) =>
        {
            enabled = !enabled;
            Interlocked.Increment(ref automaticEpoch);
            settings.WriteBool("Enabled", enabled);
            RefreshState();
        };

        autoItem.Enabled = autoCorrection != null;
        autoItem.Click += (_, _) =>
        {
            autoEnabled = !autoEnabled;
            Interlocked.Increment(ref automaticEpoch);
            spaceSeen = false;
            settings.WriteBool("AutoCorrect", autoEnabled);
            RefreshState();
            statusItem.Text = autoEnabled
                ? (hookHandle != IntPtr.Zero ? "Auto Correct on · تلقائي" : "Auto: hook unavailable")
                : "Manual only · يدوي";
        };

        layoutItem.Checked = switchLayout;
        layoutItem.Click += (_, _) =>
        {
            switchLayout = !switchLayout;
            layoutItem.Checked = switchLayout;
            settings.WriteBool("SwitchLayout", switchLayout);
        };

        browserItem.Checked = browserPaste;
        browserItem.Click += (_, _) =>
        {
            browserPaste = !browserPaste;
            browserItem.Checked = browserPaste;
            settings.WriteBool("BrowserPaste", browserPaste);
        };

        startupItem.Click += (_, _) => ToggleStartup();

        menu.Items.AddRange(new ToolStripItem[]
        {
            enableItem,
            autoItem,
            monitorItem,
            layoutItem,
            browserItem,
            startupItem,
            new ToolStripMenuItem("Select text → Ctrl + Alt + L") { Enabled = false },
            new ToolStripSeparator()
        });
        menu.Items.Add("About · صمملي", null, (_, _) => About());
        menu.Items.Add("Visit sammly.com", null, (_, _) => OpenSite());
        menu.Items.Add("Uninstall · إزالة البرنامج", null, (_, _) =>
            MessageBox.Show("Quit this app, then use Settings → Apps → Installed apps → Sammly KeySwitch → Uninstall.", AppName));
        menu.Items.Add("Quit · خروج", null, (_, _) => ExitThread());

        window.Pressed += async () => await CorrectManualAsync();
        tray.DoubleClick += (_, _) => About();

        if (smokeTest)
        {
            enabled = true;
            autoEnabled = true;
            RefreshState();
            tray.Visible = true;
            var t = new System.Windows.Forms.Timer { Interval = 250 };
            t.Tick += (_, _) =>
            {
                t.Stop();
                t.Dispose();
                string report = $"PASS: smoke trayVisible={tray.Visible} hookActive={hookHandle != IntPtr.Zero} enabled={enabled} autoEnabled={autoEnabled}";
                if (!string.IsNullOrEmpty(smokeLog)) File.WriteAllText(smokeLog, report);
                ExitThread();
            };
            t.Start();
            return;
        }

        if (!state.OnboardingDone)
        {
            RunFirstLaunchOnboarding();
        }

        startupItem.Checked = settings.IsStartupEnabled();
        RefreshState();
        tray.Visible = true;
    }

    private void RunFirstLaunchOnboarding()
    {
        using var form = new Form
        {
            Text = AppName + " · 1",
            Width = 440,
            Height = 320,
            FormBorderStyle = FormBorderStyle.FixedDialog,
            MaximizeBox = false,
            MinimizeBox = false,
            StartPosition = FormStartPosition.CenterScreen
        };

        var panel = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            FlowDirection = FlowDirection.TopDown,
            WrapContents = false,
            Padding = new Padding(16),
            AutoScroll = true
        };

        panel.Controls.Add(new Label
        {
            AutoSize = true,
            MaximumSize = new Size(390, 0),
            Text = "Welcome to Sammly KeySwitch · أهلاً بك في صمملي\n\n" +
                   "Automatically corrects Arabic ↔ English keyboard-layout mistakes after Space, plus manual shortcut Ctrl + Alt + L.\n\n" +
                   "• Auto Correct, Keyboard Switching, and Browser Compatibility are enabled.\n" +
                   "• 100% offline: no keystroke logging, cloud inference, or telemetry.\n\n" +
                   "تصحيح تلقائي للغة الكتابة بعد المسافة، أو يدوياً عبر Ctrl + Alt + L."
        });

        var startupCheck = new CheckBox
        {
            AutoSize = true,
            Checked = true,
            Text = "Start with Windows · بدء التشغيل مع النظام"
        };
        panel.Controls.Add(startupCheck);

        var buttons = new FlowLayoutPanel { AutoSize = true, FlowDirection = FlowDirection.LeftToRight, Padding = new Padding(0, 10, 0, 0) };
        var continueBtn = new Button { Text = "Continue · متابعة", AutoSize = true };
        var manualBtn = new Button { Text = "Manual only · يدوي فقط", AutoSize = true };
        bool chosenAuto = true;
        continueBtn.Click += (_, _) => { chosenAuto = true; form.DialogResult = DialogResult.OK; form.Close(); };
        manualBtn.Click += (_, _) => { chosenAuto = false; form.DialogResult = DialogResult.OK; form.Close(); };
        buttons.Controls.Add(continueBtn);
        buttons.Controls.Add(manualBtn);
        panel.Controls.Add(buttons);
        form.AcceptButton = continueBtn;
        form.Controls.Add(panel);
        form.ShowDialog();

        autoEnabled = chosenAuto;
        settings.CompleteOnboarding(chosenAuto);
        if (startupCheck.Checked && !settings.IsStartupEnabled())
        {
            _ = settings.SetStartupEnabled(true);
        }
        else if (!startupCheck.Checked && settings.IsStartupEnabled())
        {
            _ = settings.SetStartupEnabled(false);
        }
    }

    private void RefreshState()
    {
        if (!window.Enable(enabled))
        {
            enabled = false;
            statusItem.Text = "Manual shortcut in use";
        }
        else
        {
            statusItem.Text = enabled ? "Ready · جاهز" : "Paused · متوقف";
        }

        enableItem.Checked = enabled;
        autoItem.Checked = autoEnabled;
        layoutItem.Checked = switchLayout;
        browserItem.Checked = browserPaste;
        tray.Text = AppName + (enabled ? "" : " (paused)");

        RefreshKeyboardHook();
        UpdateMonitorText();
    }

    private void UpdateMonitorText()
    {
        if (!autoEnabled) monitorItem.Text = "Auto: off · متوقف";
        else if (!enabled) monitorItem.Text = "Auto: paused · متوقف مؤقتاً";
        else if (hookHandle == IntPtr.Zero) monitorItem.Text = "Auto: monitor unavailable";
        else monitorItem.Text = spaceSeen ? "Monitor: Space received · المسافة" : "Monitor: waiting for Space · المسافة";
    }

    private void RefreshKeyboardHook()
    {
        bool wanted = enabled && autoEnabled && autoCorrection != null;
        if (!wanted)
        {
            RemoveKeyboardHook();
            return;
        }
        if (hookHandle != IntPtr.Zero) return;

        hookProc = HookCallback;
        using var cur = Process.GetCurrentProcess();
        using var mod = cur.MainModule;
        IntPtr hMod = Native.GetModuleHandle(mod?.ModuleName);
        hookHandle = Native.SetWindowsHookEx(Native.WH_KEYBOARD_LL, hookProc, hMod, 0);
    }

    private void RemoveKeyboardHook()
    {
        if (hookHandle != IntPtr.Zero)
        {
            Native.UnhookWindowsHookEx(hookHandle);
            hookHandle = IntPtr.Zero;
        }
        hookProc = null;
    }

    private IntPtr HookCallback(int nCode, IntPtr wParam, IntPtr lParam)
    {
        if (nCode >= 0 && (wParam == (IntPtr)Native.WM_KEYDOWN || wParam == (IntPtr)Native.WM_SYSKEYDOWN))
        {
            var data = Marshal.PtrToStructure<Native.KBDLLHOOKSTRUCT>(lParam);
            if (data.dwExtraInfo != Native.OurExtraInfoTag)
            {
                int vk = (int)data.vkCode;
                if (vk == Native.VK_SPACE)
                {
                    if (Native.ModifiersReleased())
                    {
                        long epoch = Interlocked.Increment(ref automaticEpoch);
                        uiContext.Post(_ => OnSpacePressed(epoch), null);
                    }
                    else
                    {
                        Interlocked.Increment(ref automaticEpoch);
                    }
                }
                else if (IsInvalidatingKey(vk))
                {
                    Interlocked.Increment(ref automaticEpoch);
                }
            }
        }
        return Native.CallNextHookEx(hookHandle, nCode, wParam, lParam);
    }

    private static bool IsInvalidatingKey(int vk) => vk is
        Native.VK_RETURN or Native.VK_TAB or Native.VK_ESCAPE or
        Native.VK_BACK or Native.VK_DELETE or
        Native.VK_LEFT or Native.VK_UP or Native.VK_RIGHT or Native.VK_DOWN or
        Native.VK_HOME or Native.VK_END or Native.VK_PRIOR or Native.VK_NEXT;

    private void ToggleStartup()
    {
        bool target = !settings.IsStartupEnabled();
        if (settings.SetStartupEnabled(target))
        {
            startupItem.Checked = target;
            statusItem.Text = target ? "Startup enabled · بدء التشغيل مفعّل" : "Startup disabled · بدء التشغيل متوقف";
        }
        else
        {
            statusItem.Text = "Startup setting unavailable";
        }
    }

    private static void OpenSite()
    {
        try { Process.Start(new ProcessStartInfo("https://sammly.com/") { UseShellExecute = true }); }
        catch { }
    }

    private static void About()
    {
        using var form = new Form
        {
            Text = AppName + " · 1",
            Width = 400,
            Height = 350,
            FormBorderStyle = FormBorderStyle.FixedDialog,
            MaximizeBox = false,
            MinimizeBox = false,
            StartPosition = FormStartPosition.CenterScreen
        };
        var panel = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill,
            FlowDirection = FlowDirection.TopDown,
            WrapContents = false,
            Padding = new Padding(16),
            AutoScroll = true
        };
        string logo = Path.Combine(AppContext.BaseDirectory, "sammly-logo.png");
        if (File.Exists(logo))
        {
            try
            {
                using var img = Image.FromFile(logo);
                panel.Controls.Add(new PictureBox
                {
                    Image = new Bitmap(img),
                    Width = 96,
                    Height = 96,
                    BackColor = Color.White,
                    SizeMode = PictureBoxSizeMode.Zoom
                });
            }
            catch { }
        }
        panel.Controls.Add(new Label
        {
            AutoSize = true,
            MaximumSize = new Size(340, 0),
            Text = "Sammly KeySwitch · 1\nتصحيح لغة الكيبورد العربي والإنجليزي\nFree open-source utility by Sammly · صمملي\nAuto Correct: after Space in supported editors and browsers.\nManual: select text and press Ctrl + Alt + L.\nNo keystroke logging. Browser compatibility may briefly use the clipboard."
        });
        var link = new LinkLabel { AutoSize = true, Text = "sammly.com" };
        link.LinkClicked += (_, _) => OpenSite();
        panel.Controls.Add(link);
        var close = new Button { Text = "OK", AutoSize = true };
        close.Click += (_, _) => form.Close();
        panel.Controls.Add(close);
        form.Controls.Add(panel);
        form.ShowDialog();
        foreach (var pic in panel.Controls.OfType<PictureBox>()) pic.Image?.Dispose();
    }

    private async void OnSpacePressed(long epoch)
    {
        spaceSeen = true;
        UpdateMonitorText();
        Diag($"space enabled={enabled} auto={autoEnabled} busy={busy}");
        if (!enabled || !autoEnabled || busy || autoCorrection == null) return;

        IntPtr hwnd = Native.GetForegroundWindow();
        if (hwnd == IntPtr.Zero) { Diag("auto:no_fg"); return; }

        // Wait briefly for the editor to commit Space to its UIA text buffer.
        await Task.Delay(25);
        if (Interlocked.Read(ref automaticEpoch) != epoch || !enabled || !autoEnabled || busy) { Diag("auto:epoch1"); return; }
        if (Native.GetForegroundWindow() != hwnd || !Native.ModifiersReleased()) { Diag("auto:fg_or_mod1"); return; }

        UIABridge.CaretContext? ctx = null;
        string tailReason = "unknown";
        for (int attempt = 0; attempt < 5; attempt++)
        {
            ctx = UIABridge.GetCaretTail(hwnd, out tailReason);
            if (ctx != null)
            {
                if (ctx.Tail.Length > 0 && AutoCorrection.IsSpaceBoundary(ctx.Tail[^1]))
                    break;
                tailReason = $"no_space_tail:{ctx.ProcessName}:{ctx.Tail.Length}";
            }
            ctx = null;
            await Task.Delay(20);
            if (Interlocked.Read(ref automaticEpoch) != epoch || !enabled || !autoEnabled || busy || Native.GetForegroundWindow() != hwnd)
                return;
        }
        if (ctx == null)
        {
            statusItem.Text = "Auto: editor unsupported or protected";
            Diag($"auto:ctx_null:{tailReason}");
            return;
        }

        var candidate = autoCorrection.EvaluateCandidate(ctx.Tail, ctx.AtStart);
        if (candidate == null)
        {
            statusItem.Text = "Auto: no confident match · لا تغيير";
            Diag($"auto:no_candidate proc={ctx.ProcessName} tailLen={ctx.Tail.Length}");
            return;
        }

        busy = true;
        try
        {
            bool usePaste = ctx.IsBrowser && browserPaste;
            ClipboardSnapshot? snapshot = usePaste ? ClipboardManager.Snapshot(automaticOnly: true) : null;
            if (usePaste && snapshot == null)
            {
                statusItem.Text = "Auto: clipboard protected or too large";
                Diag("auto:clip_null");
                return;
            }

            if (Interlocked.Read(ref automaticEpoch) != epoch || Native.GetForegroundWindow() != hwnd || !Native.ModifiersReleased())
            {
                Diag("auto:epoch2");
                return;
            }

            var targetRange = UIABridge.SelectTrailingRange(ctx, candidate.Original);
            if (targetRange == null)
            {
                statusItem.Text = "Auto: selection unsupported";
                Diag($"auto:select_null proc={ctx.ProcessName}");
                return;
            }

            bool selectionConfirmed = false;
            string selFailReason = "unknown";
            for (int i = 0; i < 6; i++)
            {
                if (UIABridge.VerifySelectionMatches(ctx.Pattern, targetRange, candidate.Original, out selFailReason))
                {
                    selectionConfirmed = true;
                    break;
                }
                await Task.Delay(15);
                if (Interlocked.Read(ref automaticEpoch) != epoch || Native.GetForegroundWindow() != hwnd || !Native.ModifiersReleased())
                    return;
            }
            if (!selectionConfirmed && ctx.IsBrowser && candidate.Original.Length is > 0 and <= 64)
            {
                bool shiftHeld = Native.SendShiftDown();
                try
                {
                    if (shiftHeld)
                    {
                        await Task.Delay(20);
                        for (int k = 0; k < candidate.Original.Length; k++)
                        {
                            if (Interlocked.Read(ref automaticEpoch) != epoch || Native.GetForegroundWindow() != hwnd)
                                break;
                            Native.SendLeftArrow();
                            await Task.Delay(10);
                        }
                        await Task.Delay(25);
                    }
                }
                finally
                {
                    if (shiftHeld) Native.SendShiftUp();
                }

                for (int i = 0; i < 6; i++)
                {
                    await Task.Delay(20);
                    if (Interlocked.Read(ref automaticEpoch) != epoch || Native.GetForegroundWindow() != hwnd || !Native.ModifiersReleased())
                        return;
                    if (UIABridge.VerifySelectionMatches(ctx.Pattern, targetRange, candidate.Original, out selFailReason))
                    {
                        selectionConfirmed = true;
                        break;
                    }
                }
            }
            if (!selectionConfirmed)
            {
                statusItem.Text = "Auto: selection changed; skipped";
                Diag($"auto:select_unconfirmed:{selFailReason}");
                return;
            }

            bool replaced = false;
            if (usePaste && snapshot != null)
            {
                replaced = await ApplyClipboardPasteAndVerifyAsync(hwnd, ctx.Element, snapshot, candidate.Replacement);
            }
            else
            {
                if (Native.TypeUnicode(candidate.Replacement))
                {
                    for (int i = 0; i < 6; i++)
                    {
                        await Task.Delay(25);
                        if (UIABridge.VerifyTrailingTextAfterCaret(ctx.Element, candidate.Replacement))
                        {
                            replaced = true;
                            break;
                        }
                    }
                }
                if (!replaced && browserPaste)
                {
                    var fallbackSnap = ClipboardManager.Snapshot(automaticOnly: true);
                    if (fallbackSnap != null)
                        replaced = await ApplyClipboardPasteAndVerifyAsync(hwnd, ctx.Element, fallbackSnap, candidate.Replacement);
                }
            }

            if (!replaced)
            {
                statusItem.Text = "Auto: replacement not verified";
                Diag($"auto:replace_unverified proc={ctx.ProcessName} usePaste={usePaste}");
                return;
            }

            if (switchLayout && Native.GetForegroundWindow() == hwnd)
            {
                bool switched = Native.RequestLayout(hwnd, candidate.Direction);
                Diag($"auto:ok proc={ctx.ProcessName} dir={candidate.Direction} switched={switched}");
                statusItem.Text = switched
                    ? "Auto corrected · تم التصحيح تلقائياً"
                    : "Auto corrected · add target keyboard";
            }
            else
            {
                Diag($"auto:ok proc={ctx.ProcessName} dir={candidate.Direction} switched=skip");
                statusItem.Text = "Auto corrected · تم التصحيح تلقائياً";
            }
        }
        catch (Exception ex)
        {
            Diag("auto:ex:" + ex.GetType().Name);
            statusItem.Text = "Auto: editor unsupported or blocked";
        }
        finally
        {
            busy = false;
        }
    }

    private async Task<bool> ApplyClipboardPasteAndVerifyAsync(
        IntPtr hwnd,
        System.Windows.Automation.AutomationElement el,
        ClipboardSnapshot snapshot,
        string replacement)
    {
        uint? ownSeq = ClipboardManager.WriteTemporaryText(replacement, snapshot.InitialSequence);
        if (ownSeq == null) { Diag("paste:write_fail"); return false; }
        try
        {
            if (Native.GetForegroundWindow() != hwnd || !Native.ModifiersReleased())
            {
                Diag("paste:fg_or_mod");
                return false;
            }

            if (!Native.SendCtrlV()) { Diag("paste:ctrlv_fail"); return false; }

            for (int i = 0; i < 12; i++)
            {
                await Task.Delay(35);
                if (UIABridge.VerifyTrailingTextAfterCaret(el, replacement))
                    return true;
            }
            Diag("paste:verify_fail");
            return false;
        }
        finally
        {
            await Task.Delay(40);
            ClipboardManager.RestoreIfUnchanged(snapshot, ownSeq.Value, replacement);
        }
    }

    private async Task CorrectManualAsync()
    {
        if (!enabled || busy) return;
        busy = true;
        try
        {
            IntPtr hwnd = Native.GetForegroundWindow();
            if (hwnd == IntPtr.Zero) return;

            var before = UIABridge.GetSelection(hwnd, out string selReason);
            if (before == null)
            {
                Diag($"manual:sel_null:{selReason}");
                statusItem.Text = "Select supported editable text";
                return;
            }

            var result = converter.Convert(before.Text);
            if (result == null)
            {
                Diag($"manual:no_conv:{before.ProcessName}");
                statusItem.Text = "No safe conversion";
                return;
            }

            for (int i = 0; i < 40 && !Native.ModifiersReleased(); i++)
                await Task.Delay(25);

            if (!Native.ModifiersReleased() || !enabled || Native.GetForegroundWindow() != hwnd)
            {
                statusItem.Text = "Target changed; try again";
                return;
            }

            var now = UIABridge.GetSelection(hwnd);
            if (now == null ||
                !before.Element.GetRuntimeId().SequenceEqual(now.Element.GetRuntimeId()) ||
                now.Text != before.Text ||
                before.Range.CompareEndpoints(System.Windows.Automation.Text.TextPatternRangeEndpoint.Start, now.Range, System.Windows.Automation.Text.TextPatternRangeEndpoint.Start) != 0 ||
                before.Range.CompareEndpoints(System.Windows.Automation.Text.TextPatternRangeEndpoint.End, now.Range, System.Windows.Automation.Text.TextPatternRangeEndpoint.End) != 0)
            {
                statusItem.Text = "Selection changed; try again";
                return;
            }

            bool verified = false;
            if (before.IsBrowser && browserPaste)
            {
                var snap = ClipboardManager.Snapshot(automaticOnly: false);
                if (snap == null)
                {
                    statusItem.Text = "Clipboard protected or too large";
                    return;
                }
                verified = await ApplyClipboardPasteAndVerifyAsync(hwnd, before.Element, snap, result.Text);
            }
            else
            {
                if (Native.TypeUnicode(result.Text))
                {
                    for (int i = 0; i < 6; i++)
                    {
                        await Task.Delay(25);
                        if (UIABridge.VerifyTrailingTextAfterCaret(before.Element, result.Text))
                        {
                            verified = true;
                            break;
                        }
                    }
                }
                if (!verified && browserPaste)
                {
                    var snap = ClipboardManager.Snapshot(automaticOnly: false);
                    if (snap != null)
                        verified = await ApplyClipboardPasteAndVerifyAsync(hwnd, before.Element, snap, result.Text);
                }
            }

            if (!verified)
            {
                Diag($"manual:unverified:{before.ProcessName}");
                statusItem.Text = "Input blocked or unverified; check text";
                return;
            }

            if (switchLayout && Native.GetForegroundWindow() == hwnd)
            {
                bool switched = Native.RequestLayout(hwnd, result.Target);
                Diag($"manual:ok:{before.ProcessName}:switched={switched}");
                statusItem.Text = switched
                    ? "Converted · تم التصحيح"
                    : "Converted · add target keyboard";
            }
            else
            {
                Diag($"manual:ok:{before.ProcessName}:switched=skip");
                statusItem.Text = "Converted · تم التصحيح";
            }
        }
        catch
        {
            statusItem.Text = "Editor unsupported or blocked";
        }
        finally
        {
            busy = false;
        }
    }

    protected override void ExitThreadCore()
    {
        window.Enable(false);
        RemoveKeyboardHook();
        tray.Visible = false;
        base.ExitThreadCore();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            RemoveKeyboardHook();
            tray.Visible = false;
            tray.Dispose();
            menu.Dispose();
            icon.Dispose();
            window.Dispose();
        }
        base.Dispose(disposing);
    }
}
