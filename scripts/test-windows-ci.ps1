param(
    [ValidateSet('x64', 'arm64')]
    [string]$ArchLabel = 'x64'
)

$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

$outDir = 'dist/ci-artifacts'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$logPath = Join-Path $outDir "windows-$ArchLabel-ci.log"
$jsonPath = Join-Path $outDir "windows-$ArchLabel-results.json"

function Log([string]$msg) {
    $line = "[$(Get-Date -Format 'yyyy-MM-ddTHH:mm:ssZ')] $msg"
    $line | Tee-Object -FilePath $logPath -Append | Out-Host
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

Add-Type @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

public static class CiDesktopProbe {
    [StructLayout(LayoutKind.Sequential)]
    private struct INPUT { public uint type; public INPUTUNION data; }
    [StructLayout(LayoutKind.Explicit)]
    private struct INPUTUNION {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
    }
    [StructLayout(LayoutKind.Sequential)]
    private struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public UIntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    private struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public UIntPtr dwExtraInfo; }

    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] [return: MarshalAs(UnmanagedType.Bool)] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
    public static void ActivateWindow(IntPtr hwnd) {
        if (hwnd == IntPtr.Zero) return;
        ShowWindow(hwnd, 9);
        SetForegroundWindow(hwnd);
    }
    [DllImport("user32.dll")] public static extern IntPtr GetProcessWindowStation();
    [DllImport("user32.dll")] public static extern IntPtr GetThreadDesktop(uint dwThreadId);
    [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
    [DllImport("kernel32.dll")] public static extern uint WTSGetActiveConsoleSessionId();
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    public static extern bool GetUserObjectInformation(IntPtr hObj, int nIndex, StringBuilder pvInfo, int nLength, out int lpnLengthNeeded);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr LoadKeyboardLayout(string pwszKLID, uint Flags);
    [DllImport("user32.dll")]
    public static extern IntPtr GetKeyboardLayout(uint idThread);
    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, int Msg, IntPtr wp, IntPtr lp);
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    public struct GUITHREADINFO {
        public int cbSize; public uint flags;
        public IntPtr hwndActive, hwndFocus, hwndCapture, hwndMenuOwner, hwndMoveSize, hwndCaret;
        public RECT rcCaret;
    }
    [DllImport("user32.dll")] public static extern bool GetGUIThreadInfo(uint idThread, ref GUITHREADINFO lpgui);
    public static void SetWindowLayout(IntPtr hwnd, IntPtr hkl) {
        PostMessage(hwnd, 0x0050, IntPtr.Zero, hkl);
        uint tid = GetWindowThreadProcessId(hwnd, out _);
        var gui = new GUITHREADINFO { cbSize = Marshal.SizeOf<GUITHREADINFO>() };
        if (tid != 0 && GetGUIThreadInfo(tid, ref gui) && gui.hwndFocus != IntPtr.Zero && gui.hwndFocus != hwnd) {
            PostMessage(gui.hwndFocus, 0x0050, IntPtr.Zero, hkl);
        }
    }
    public static uint GetFocusedHkl(IntPtr hwnd) {
        uint tid = GetWindowThreadProcessId(hwnd, out _);
        var gui = new GUITHREADINFO { cbSize = Marshal.SizeOf<GUITHREADINFO>() };
        if (tid != 0 && GetGUIThreadInfo(tid, ref gui) && gui.hwndFocus != IntPtr.Zero) {
            uint ftid = GetWindowThreadProcessId(gui.hwndFocus, out _);
            if (ftid != 0) tid = ftid;
        }
        return unchecked((uint)GetKeyboardLayout(tid).ToInt64());
    }
    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    public static string GetStationName() {
        var sb = new StringBuilder(128);
        int needed = 0;
        if (GetUserObjectInformation(GetProcessWindowStation(), 2, sb, sb.Capacity, out needed)) return sb.ToString();
        return "unknown";
    }
    public static string GetDesktopName() {
        var sb = new StringBuilder(128);
        int needed = 0;
        if (GetUserObjectInformation(GetThreadDesktop(GetCurrentThreadId()), 2, sb, sb.Capacity, out needed)) return sb.ToString();
        return "unknown";
    }
    public static uint GetForegroundHkl(IntPtr hwnd) {
        uint tid = GetWindowThreadProcessId(hwnd, out _);
        return unchecked((uint)GetKeyboardLayout(tid).ToInt64());
    }
    public static void SendKey(ushort vk, bool down) {
        var inp = new INPUT[] {
            new INPUT { type = 1, data = new INPUTUNION { ki = new KEYBDINPUT { wVk = vk, dwFlags = down ? 0u : 2u } } }
        };
        SendInput(1, inp, Marshal.SizeOf<INPUT>());
    }
    public static void Tap(ushort vk, int delayMs = 15) {
        SendKey(vk, true); Thread.Sleep(8); SendKey(vk, false); Thread.Sleep(delayMs);
    }
    public static void SendCombo(ushort mod1, ushort mod2, ushort key) {
        SendKey(mod1, true);
        if (mod2 != 0) SendKey(mod2, true);
        Thread.Sleep(10);
        SendKey(key, true); Thread.Sleep(10); SendKey(key, false);
        Thread.Sleep(10);
        if (mod2 != 0) SendKey(mod2, false);
        SendKey(mod1, false);
    }
    public static void TypePhysicalKeys(string keys, int delayMs = 15) {
        var map = new Dictionary<char, ushort> {
            [';'] = 0xBA, [','] = 0xBC, ['.'] = 0xBE, ['/'] = 0xBF, ['`'] = 0xC0,
            ['['] = 0xDB, [']'] = 0xDD, ['\''] = 0xDE, [' '] = 0x20
        };
        foreach (char c in keys) {
            if (c >= 'a' && c <= 'z') {
                Tap((ushort)(0x41 + (c - 'a')), delayMs);
            } else if (map.TryGetValue(c, out ushort vk)) {
                Tap(vk, delayMs);
            }
        }
    }
}
'@

$sessionId = [System.Diagnostics.Process]::GetCurrentProcess().SessionId
$activeConsoleSession = [CiDesktopProbe]::WTSGetActiveConsoleSessionId()
$station = [CiDesktopProbe]::GetStationName()
$desktop = [CiDesktopProbe]::GetDesktopName()
$userInteractive = [Environment]::UserInteractive

Log "Arch=$ArchLabel Session=$sessionId ActiveConsole=$activeConsoleSession Station=$station Desktop=$desktop UserInteractive=$userInteractive"

# 1. Installer smoke test
$setupExe = Resolve-Path "dist/Sammly-KeySwitch-1-Windows-$ArchLabel-Setup.exe"
$installDir = Join-Path $env:LOCALAPPDATA 'Programs\Sammly KeySwitch'
if (Test-Path $installDir) { Remove-Item $installDir -Recurse -Force }

Log "Running silent installer: $setupExe"
$instProc = Start-Process -FilePath $setupExe -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
if ($instProc.ExitCode -ne 0) { throw "Installer failed with code $($instProc.ExitCode)" }

$installedExe = Join-Path $installDir 'SammlyKeySwitch.exe'
$uninstallerExe = Join-Path $installDir 'unins000.exe'
if (-not (Test-Path $installedExe)) { throw "Installed executable missing: $installedExe" }
if (-not (Test-Path $uninstallerExe)) { throw "Uninstaller missing: $uninstallerExe" }
Log 'PASS: Installer placed SammlyKeySwitch.exe and unins000.exe'

# 2. Startup registry verification
$runVal = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'SammlyKeySwitch' -ErrorAction SilentlyContinue).SammlyKeySwitch
$startupOk = ($runVal -eq "`"$installedExe`"")
Log "Startup registry entry: $runVal -> ok=$startupOk"
if (-not $startupOk) { throw 'Startup registry entry mismatch after installer' }

# 3. Tray, shortcut, and WH_KEYBOARD_LL hook smoke test
$smokeLog = Join-Path $outDir "smoke-$ArchLabel.log"
if (Test-Path $smokeLog) { Remove-Item $smokeLog -Force }
$smokeProc = Start-Process -FilePath $installedExe -ArgumentList "--smoke-test --smoke-log=`"$smokeLog`"" -Wait -PassThru
if ($smokeProc.ExitCode -ne 0 -or -not (Test-Path $smokeLog)) { throw "Smoke test failed (exit=$($smokeProc.ExitCode))" }
$smokeOutput = Get-Content $smokeLog -Raw
Log "Smoke output: $smokeOutput"
if ($smokeOutput -notmatch 'hookActive=True' -or $smokeOutput -notmatch 'trayVisible=True') {
    throw "Tray or WH_KEYBOARD_LL hook failed in smoke test: $smokeOutput"
}

# 4. Interactive desktop capability check & live UIA GUI tests
$interactiveOk = $false
$guiReason = 'No interactive foreground window available on runner'
$guiResults = [ordered]@{}

try {
    $np = Start-Process -FilePath 'notepad.exe' -PassThru
    Start-Sleep -Milliseconds 1200
    $fg = [CiDesktopProbe]::GetForegroundWindow()
    if ($userInteractive -and $station -eq 'WinSta0' -and $fg -ne [IntPtr]::Zero -and -not $np.HasExited) {
        $interactiveOk = $true
        $guiReason = 'Interactive desktop detected'
        $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        $bmp = New-Object System.Drawing.Bitmap($bounds.Width, $bounds.Height)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
        $bmp.Save((Join-Path $outDir "desktop-probe-$ArchLabel.png"), [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
    } else {
        $guiReason = "Non-interactive or foreground window unavailable (Station=$station, UserInteractive=$userInteractive, Foreground=$fg)"
    }
    if (-not $np.HasExited) { Stop-Process -Id $np.Id -Force -ErrorAction SilentlyContinue }
} catch {
    $guiReason = "Interactive desktop probe failed: $($_.Exception.Message)"
}
Log "Interactive desktop probe: available=$interactiveOk ($guiReason)"

if ($interactiveOk) {
    New-Item -Path 'HKCU:\Software\Sammly\KeySwitch' -Force | Out-Null
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'Enabled' -Value 1 -Type DWord
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'AutoCorrect' -Value 1 -Type DWord
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'SwitchLayout' -Value 1 -Type DWord
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'BrowserPaste' -Value 1 -Type DWord
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'OnboardingDone' -Value 1 -Type DWord

    $hklUs = [CiDesktopProbe]::LoadKeyboardLayout('00000409', 1)
    $hklAr = [CiDesktopProbe]::LoadKeyboardLayout('00000401', 1)
    Log "Loaded layouts US=$hklUs AR=$hklAr"

    [System.Windows.Forms.Clipboard]::SetText('SAVED_CLIPBOARD_WIN_987')

    $diagPath = Join-Path $outDir "windows-$ArchLabel-diag.log"
    if (Test-Path $diagPath) { Remove-Item $diagPath -Force }
    $appProc = Start-Process -FilePath $installedExe -ArgumentList "--diag-log=`"$diagPath`"" -PassThru
    Start-Sleep -Milliseconds 900

    function Capture-Shot([string]$fileName) {
        $bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
        $bmp = New-Object System.Drawing.Bitmap($bounds.Width, $bounds.Height)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($bounds.Location, [System.Drawing.Point]::Empty, $bounds.Size)
        $bmp.Save((Join-Path $outDir $fileName), [System.Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $bmp.Dispose()
    }

    function Clear-AndSetLayout($hwnd, $hkl) {
        [CiDesktopProbe]::SendCombo(0x11, 0, 0x41) # Ctrl+A
        Start-Sleep -Milliseconds 60
        [CiDesktopProbe]::Tap(0x08) # Backspace
        Start-Sleep -Milliseconds 60
        [CiDesktopProbe]::SetWindowLayout($hwnd, $hkl)
        Start-Sleep -Milliseconds 220
    }

    function Get-FocusedInfo {
        $fgEl = [System.Windows.Automation.AutomationElement]::FocusedElement
        if ($fgEl -eq $null) { return 'focused=null' }
        try {
            return "ct=$($fgEl.Current.ControlType.ProgrammaticName) pid=$($fgEl.Current.ProcessId) cls=$($fgEl.Current.ClassName)"
        } catch {
            return 'focused=err'
        }
    }

    function Get-FocusedDocText {
        $fgEl = [System.Windows.Automation.AutomationElement]::FocusedElement
        if ($fgEl -eq $null) { return '' }
        $tpObj = $null
        if ($fgEl.TryGetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern, [ref]$tpObj)) {
            return $tpObj.DocumentRange.GetText(256).Replace([char]0x00A0, ' ')
        }
        $vpObj = $null
        if ($fgEl.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$vpObj)) {
            return $vpObj.Current.Value.Replace([char]0x00A0, ' ')
        }
        return ''
    }

    function Focus-ByAutomationId($autoId) {
        $cond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::AutomationIdProperty, $autoId)
        for ($i = 0; $i -lt 24; $i++) {
            $el = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
            if ($el -ne $null) {
                $el.SetFocus()
                Start-Sleep -Milliseconds 220
                return $true
            }
            Start-Sleep -Milliseconds 250
        }
        return $false
    }

    function Get-ForegroundProcName {
        $fg = [CiDesktopProbe]::GetForegroundWindow()
        if ($fg -eq [IntPtr]::Zero) { return '' }
        $pidOut = [uint32]0
        [void][CiDesktopProbe]::GetWindowThreadProcessId($fg, [ref]$pidOut)
        if ($pidOut -eq 0) { return '' }
        try { return (Get-Process -Id $pidOut -ErrorAction Stop).ProcessName } catch { return '' }
    }

    function Clear-OobeOverlay {
        for ($step = 0; $step -lt 4; $step++) {
            $wwa = Get-Process -Name 'WWAHost' -ErrorAction SilentlyContinue
            if ($null -eq $wwa) { break }
            Log 'Detected Windows OOBE WWAHost overlay; dismissing via UIA/process cleanup'
            $clicked = $false
            foreach ($btnName in @('Next', 'Accept', 'Skip', 'Skip for now')) {
                try {
                    $cond = New-Object System.Windows.Automation.AndCondition(
                        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Button)),
                        (New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, $btnName))
                    )
                    $btn = [System.Windows.Automation.AutomationElement]::RootElement.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $cond)
                    if ($btn -ne $null) {
                        $invObj = $null
                        if ($btn.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$invObj)) {
                            $invObj.Invoke()
                            Start-Sleep -Milliseconds 700
                            $clicked = $true
                            break
                        }
                    }
                } catch {}
            }
            if (-not $clicked) {
                Stop-Process -Name 'WWAHost' -Force -ErrorAction SilentlyContinue
                Start-Sleep -Milliseconds 400
                break
            }
        }
        if ($null -ne (Get-Process -Name 'WWAHost' -ErrorAction SilentlyContinue)) {
            Stop-Process -Name 'WWAHost' -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 400
        }
        foreach ($blocker in @('SearchHost', 'StartMenuExperienceHost')) {
            if ((Get-ForegroundProcName) -eq $blocker) {
                Log "Dismissing foreground overlay $blocker"
                [CiDesktopProbe]::Tap(0x1B)
                Start-Sleep -Milliseconds 250
                if ((Get-ForegroundProcName) -eq $blocker) {
                    Stop-Process -Name $blocker -Force -ErrorAction SilentlyContinue
                    Start-Sleep -Milliseconds 300
                }
            }
        }
    }

    function Wait-ProcessWindow([string]$procName, [int]$timeoutMs = 10000) {
        $deadline = [DateTime]::UtcNow.AddMilliseconds($timeoutMs)
        while ([DateTime]::UtcNow -lt $deadline) {
            $p = Get-Process -Name $procName -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
            if ($null -ne $p) {
                Clear-OobeOverlay
                [CiDesktopProbe]::ActivateWindow($p.MainWindowHandle)
                Start-Sleep -Milliseconds 300
                return $p.MainWindowHandle
            }
            Start-Sleep -Milliseconds 250
        }
        return [IntPtr]::Zero
    }

    function Wait-ForFocusedContains([string]$expected, [int]$timeoutMs = 1500) {
        $deadline = [DateTime]::UtcNow.AddMilliseconds($timeoutMs)
        $last = ''
        while ([DateTime]::UtcNow -lt $deadline) {
            $last = Get-FocusedDocText
            if ($last.Contains($expected)) { return $last }
            Start-Sleep -Milliseconds 120
        }
        return (Get-FocusedDocText)
    }

    function Focus-NotepadEditor {
        $npHwnd = Wait-ProcessWindow 'Notepad' 8000
        if ($npHwnd -ne [IntPtr]::Zero) { [CiDesktopProbe]::ActivateWindow($npHwnd) }
        $fg = [CiDesktopProbe]::GetForegroundWindow()
        $fgEl = [System.Windows.Automation.AutomationElement]::FocusedElement
        if (((Get-ForegroundProcName) -ieq 'notepad') -and $fgEl -ne $null) {
            $tpObj = $null
            if ($fgEl.TryGetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern, [ref]$tpObj)) {
                return $fg
            }
        }
        if ($fg -eq [IntPtr]::Zero) { return $fg }
        try {
            $winEl = [System.Windows.Automation.AutomationElement]::FromHandle($fg)
            if ($winEl -ne $null) {
                $docCond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Document)
                $editor = $winEl.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $docCond)
                if ($editor -eq $null) {
                    $editCond = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::ControlTypeProperty, [System.Windows.Automation.ControlType]::Edit)
                    $editor = $winEl.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $editCond)
                }
                if ($editor -ne $null) {
                    $editor.SetFocus()
                    Start-Sleep -Milliseconds 250
                }
            }
        } catch {}
        return [CiDesktopProbe]::GetForegroundWindow()
    }

    Clear-OobeOverlay

    # Notepad UIA Suite
    $np2 = Start-Process -FilePath 'notepad.exe' -PassThru
    Start-Sleep -Milliseconds 2400
    try {
        Clear-OobeOverlay
        $fgNp = Focus-NotepadEditor
        Log ("Notepad ready: hwnd=$fgNp fgProc=$(Get-ForegroundProcName) " + (Get-FocusedInfo))
        Capture-Shot "ci-notepad-$ArchLabel.png"
        Start-Sleep -Milliseconds 400
        foreach ($pair in @(
            @{ name = 'notepad_hgsghl'; keys = 'hgsghl '; exp = 'السلام'; expLang = 0x0401 },
            @{ name = 'notepad_ugdl'; keys = 'ugd;l '; exp = 'عليكم'; expLang = 0x0401 },
            @{ name = 'notepad_lpl'; keys = 'lpl] '; exp = 'محمد'; expLang = 0x0401 }
        )) {
            Clear-AndSetLayout $fgNp $hklUs
            [CiDesktopProbe]::TypePhysicalKeys($pair.keys)
            $txt = Wait-ForFocusedContains $pair.exp 2200
            $guiResults[$pair.name] = $txt.Contains($pair.exp)
            if ($pair.name -eq 'notepad_hgsghl') {
                Start-Sleep -Milliseconds 120
                $hklAfterAr = [CiDesktopProbe]::GetFocusedHkl($fgNp) -band 0xFFFF
                $guiResults['notepad_layout_to_ar'] = ($hklAfterAr -eq $pair.expLang)
                Log ("notepad_layout_to_ar: hkl=0x{0:X4} pass=$($guiResults['notepad_layout_to_ar'])" -f $hklAfterAr)
            }
            Log "$($pair.name): len=$($txt.Length) pass=$($guiResults[$pair.name])"
        }

        foreach ($pair in @(
            @{ name = 'notepad_hello'; keys = 'hello '; exp = 'hello'; expLang = 0x0409 },
            @{ name = 'notepad_how'; keys = 'how '; exp = 'how'; expLang = 0x0409 },
            @{ name = 'notepad_you'; keys = 'you '; exp = 'you'; expLang = 0x0409 }
        )) {
            Clear-AndSetLayout $fgNp $hklAr
            [CiDesktopProbe]::TypePhysicalKeys($pair.keys)
            $txt = Wait-ForFocusedContains $pair.exp 1500
            $guiResults[$pair.name] = $txt.Contains($pair.exp)
            if ($pair.name -eq 'notepad_hello') {
                Start-Sleep -Milliseconds 120
                $hklAfterEn = [CiDesktopProbe]::GetFocusedHkl($fgNp) -band 0xFFFF
                $guiResults['notepad_layout_to_en'] = ($hklAfterEn -eq $pair.expLang)
                Log ("notepad_layout_to_en: hkl=0x{0:X4} pass=$($guiResults['notepad_layout_to_en'])" -f $hklAfterEn)
            }
            Log "$($pair.name): len=$($txt.Length) pass=$($guiResults[$pair.name])"
        }

        # Rapid typing test
        Clear-AndSetLayout $fgNp $hklUs
        [CiDesktopProbe]::TypePhysicalKeys('hgsghl ', 5)
        $guiResults['notepad_rapid'] = (Wait-ForFocusedContains 'السلام' 1500).Contains('السلام')
        Log "notepad_rapid: pass=$($guiResults['notepad_rapid'])"

        # Auto OFF + Manual Ctrl+Alt+L
        Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'AutoCorrect' -Value 0 -Type DWord
        Stop-Process -Id $appProc.Id -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 300
        $appProc = Start-Process -FilePath $installedExe -ArgumentList "--diag-log=`"$diagPath`"" -PassThru
        Start-Sleep -Milliseconds 800

        $fgNp = Focus-NotepadEditor
        Clear-AndSetLayout $fgNp $hklUs
        [CiDesktopProbe]::TypePhysicalKeys('hgsghl ')
        $txtAutoOff = Wait-ForFocusedContains 'hgsghl' 1200
        $guiResults['notepad_auto_off'] = $txtAutoOff.Contains('hgsghl')
        Log "notepad_auto_off: len=$($txtAutoOff.Length) pass=$($guiResults['notepad_auto_off'])"

        [CiDesktopProbe]::TypePhysicalKeys('ugd;l')
        Start-Sleep -Milliseconds 150
        [CiDesktopProbe]::SendCombo(0x11, 0, 0x41)
        Start-Sleep -Milliseconds 100
        [CiDesktopProbe]::SendCombo(0x11, 0x12, 0x4C) # Ctrl+Alt+L
        $txtManual = Wait-ForFocusedContains 'السلام عليكم' 1500
        $guiResults['notepad_manual'] = $txtManual.Contains('السلام عليكم')
        Log "notepad_manual: len=$($txtManual.Length) pass=$($guiResults['notepad_manual'])"
    } finally {
        if (-not $np2.HasExited) { Stop-Process -Id $np2.Id -Force -ErrorAction SilentlyContinue }
        Stop-Process -Name 'Notepad' -Force -ErrorAction SilentlyContinue
    }

    # Re-enable AutoCorrect for Chromium/Edge browser test
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'AutoCorrect' -Value 1 -Type DWord
    Stop-Process -Id $appProc.Id -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 300
    $appProc = Start-Process -FilePath $installedExe -ArgumentList "--diag-log=`"$diagPath`"" -PassThru
    Start-Sleep -Milliseconds 800

    function Run-BrowserTest($browserName, $exePath) {
        if (-not (Test-Path $exePath)) { return }
        $htmlPath = Join-Path $outDir "$browserName-test-$ArchLabel.html"
        @'
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>KeySwitch Browser Test</title></head>
<body>
<input id="std-input" type="text" autofocus><br>
<textarea id="std-textarea" rows="3"></textarea><br>
<div id="ce-editor" contenteditable="true" style="border:1px solid #888;min-height:60px;"></div><br>
<input id="pw-input" type="password">
</body></html>
'@ | Set-Content $htmlPath -Encoding UTF8
        $profileDir = Join-Path $outDir "$browserName-profile-$ArchLabel"
        New-Item -ItemType Directory -Force -Path $profileDir | Out-Null
        $url = "file:///$((Resolve-Path $htmlPath).Path.Replace('\','/'))"
        $proc = Start-Process -FilePath $exePath -ArgumentList "--user-data-dir=`"$profileDir`" --no-first-run --no-default-browser-check --disable-features=msEdgeWelcomePage,msEdgeAccountConsistency --hide-crash-restore-bubble --new-window `"$url`"" -PassThru
        $browserProcName = if ($browserName -eq 'edge') { 'msedge' } else { 'chrome' }
        $fgBrowser = Wait-ProcessWindow $browserProcName 12000
        Start-Sleep -Milliseconds 1200
        try {
            Clear-OobeOverlay
            if ($fgBrowser -ne [IntPtr]::Zero) { [CiDesktopProbe]::ActivateWindow($fgBrowser) }
            foreach ($pair in @(
                @{ key = "${browserName}_input"; id = 'std-input' },
                @{ key = "${browserName}_textarea"; id = 'std-textarea' },
                @{ key = "${browserName}_contenteditable"; id = 'ce-editor' }
            )) {
                Clear-OobeOverlay
                if ($fgBrowser -ne [IntPtr]::Zero) { [CiDesktopProbe]::ActivateWindow($fgBrowser) }
                $focused = Focus-ByAutomationId $pair.id
                if ((Get-ForegroundProcName) -ine $browserProcName) {
                    $fgBrowser = Wait-ProcessWindow $browserProcName 4000
                    if ($fgBrowser -ne [IntPtr]::Zero) { [CiDesktopProbe]::ActivateWindow($fgBrowser) }
                    $focused = Focus-ByAutomationId $pair.id
                }
                $fgNow = [CiDesktopProbe]::GetForegroundWindow()
                if ($fgNow -ne [IntPtr]::Zero) { $fgBrowser = $fgNow }
                Clear-AndSetLayout $fgBrowser $hklUs
                [CiDesktopProbe]::TypePhysicalKeys('hgsghl ')
                $txt = Wait-ForFocusedContains 'السلام' 1500
                $guiResults[$pair.key] = $txt.Contains('السلام')
                Log "$($pair.key): focused=$focused fgProc=$(Get-ForegroundProcName) $(Get-FocusedInfo) len=$($txt.Length) pass=$($guiResults[$pair.key])"
                if ($pair.id -eq 'ce-editor') { Capture-Shot "ci-$browserName-$ArchLabel.png" }
            }

            # Manual Ctrl+Alt+L inside browser textarea
            if ($fgBrowser -ne [IntPtr]::Zero) { [CiDesktopProbe]::ActivateWindow($fgBrowser) }
            $focusedManual = Focus-ByAutomationId 'std-textarea'
            $fgBrowser = [CiDesktopProbe]::GetForegroundWindow()
            Clear-AndSetLayout $fgBrowser $hklUs
            [CiDesktopProbe]::TypePhysicalKeys('lpl]')
            Start-Sleep -Milliseconds 150
            [CiDesktopProbe]::SendCombo(0x11, 0, 0x41)
            Start-Sleep -Milliseconds 100
            [CiDesktopProbe]::SendCombo(0x11, 0x12, 0x4C)
            $manualTxt = Wait-ForFocusedContains 'محمد' 1500
            $guiResults["${browserName}_manual"] = $manualTxt.Contains('محمد')
            Log "${browserName}_manual: focused=$focusedManual fgProc=$(Get-ForegroundProcName) len=$($manualTxt.Length) pass=$($guiResults["${browserName}_manual"])"

            # Password field must remain untouched
            $focusedPw = Focus-ByAutomationId 'pw-input'
            [CiDesktopProbe]::SetWindowLayout($fgBrowser, $hklUs)
            Start-Sleep -Milliseconds 160
            [CiDesktopProbe]::TypePhysicalKeys('hgsghl ')
            Start-Sleep -Milliseconds 500
            $pwTxt = Get-FocusedDocText
            $guiResults["${browserName}_password_protected"] = (-not $pwTxt.Contains('السلام'))
            Log "${browserName}_password_protected: focused=$focusedPw pass=$($guiResults["${browserName}_password_protected"])"
        } finally {
            if (-not $proc.HasExited) { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue }
            Start-Sleep -Milliseconds 400
            if (Test-Path $profileDir) { Remove-Item $profileDir -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }

    $edgePath = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
    if (-not (Test-Path $edgePath)) { $edgePath = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" }
    Run-BrowserTest 'edge' $edgePath

    $chromePath = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"
    if (-not (Test-Path $chromePath)) { $chromePath = "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe" }
    Run-BrowserTest 'chrome' $chromePath

    $guiResults['clipboard_preserved'] = ([System.Windows.Forms.Clipboard]::GetText() -eq 'SAVED_CLIPBOARD_WIN_987')
    Log "clipboard_preserved: pass=$($guiResults['clipboard_preserved'])"

    if (-not $appProc.HasExited) { Stop-Process -Id $appProc.Id -Force -ErrorAction SilentlyContinue }
    if (Test-Path $diagPath) {
        Log '--- Sanitized diagnostic stage log ---'
        Get-Content $diagPath | Select-Object -First 80 | ForEach-Object { Log "DIAG: $_" }
    }
}

# 5. Uninstaller smoke test
Log 'Running silent uninstaller...'
$uninstProc = Start-Process -FilePath $uninstallerExe -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
if ($uninstProc.ExitCode -ne 0) { throw "Uninstaller failed with code $($uninstProc.ExitCode)" }
Start-Sleep -Milliseconds 600
$runAfter = Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'SammlyKeySwitch' -ErrorAction SilentlyContinue
if ($null -ne $runAfter) { throw 'Startup registry entry was not removed by uninstaller' }
if (Test-Path $installedExe) { throw 'Installed binary remained after uninstall' }
Log 'PASS: Uninstaller cleanly removed binaries and startup registry entry'

$summary = @{
    arch = $ArchLabel
    installerSmoke = 'PASS'
    startupRegistry = 'PASS'
    trayAndHookSmoke = 'PASS'
    uninstallerSmoke = 'PASS'
    interactiveDesktopAvailable = $interactiveOk
    interactiveReason = $guiReason
    guiResults = $guiResults
}
$summary | ConvertTo-Json -Depth 4 | Set-Content $jsonPath
Log "Saved machine-readable results to $jsonPath"
