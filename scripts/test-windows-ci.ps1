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
    public static extern bool PostMessage(IntPtr hWnd, int Msg, IntPtr wParam, IntPtr lParam);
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

    $appProc = Start-Process -FilePath $installedExe -PassThru
    Start-Sleep -Milliseconds 900

    function Clear-AndSetLayout($hwnd, $hkl) {
        [CiDesktopProbe]::SendCombo(0x11, 0, 0x41) # Ctrl+A
        Start-Sleep -Milliseconds 40
        [CiDesktopProbe]::Tap(0x08) # Backspace
        Start-Sleep -Milliseconds 40
        [CiDesktopProbe]::PostMessage($hwnd, 0x0050, [IntPtr]::Zero, $hkl) | Out-Null
        Start-Sleep -Milliseconds 140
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

    # Notepad UIA Suite
    $np2 = Start-Process -FilePath 'notepad.exe' -PassThru
    Start-Sleep -Milliseconds 1200
    try {
        $fgNp = [CiDesktopProbe]::GetForegroundWindow()
        foreach ($pair in @(
            @{ name = 'notepad_hgsghl'; keys = 'hgsghl '; exp = 'السلام' },
            @{ name = 'notepad_ugdl'; keys = 'ugd;l '; exp = 'عليكم' },
            @{ name = 'notepad_lpl'; keys = 'lpl] '; exp = 'محمد' }
        )) {
            Clear-AndSetLayout $fgNp $hklUs
            [CiDesktopProbe]::TypePhysicalKeys($pair.keys)
            Start-Sleep -Milliseconds 450
            $txt = Get-FocusedDocText
            $guiResults[$pair.name] = $txt.Contains($pair.exp)
            Log "$($pair.name): pass=$($guiResults[$pair.name])"
        }

        foreach ($pair in @(
            @{ name = 'notepad_hello'; keys = 'hello '; exp = 'hello' },
            @{ name = 'notepad_how'; keys = 'how '; exp = 'how' },
            @{ name = 'notepad_you'; keys = 'you '; exp = 'you' }
        )) {
            Clear-AndSetLayout $fgNp $hklAr
            [CiDesktopProbe]::TypePhysicalKeys($pair.keys)
            Start-Sleep -Milliseconds 450
            $txt = Get-FocusedDocText
            $guiResults[$pair.name] = $txt.Contains($pair.exp)
            Log "$($pair.name): pass=$($guiResults[$pair.name])"
        }

        # Rapid typing test
        Clear-AndSetLayout $fgNp $hklUs
        [CiDesktopProbe]::TypePhysicalKeys('hgsghl ', 5)
        Start-Sleep -Milliseconds 450
        $guiResults['notepad_rapid'] = (Get-FocusedDocText).Contains('السلام')
        Log "notepad_rapid: pass=$($guiResults['notepad_rapid'])"

        # Auto OFF + Manual Ctrl+Alt+L
        Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'AutoCorrect' -Value 0 -Type DWord
        Stop-Process -Id $appProc.Id -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 300
        $appProc = Start-Process -FilePath $installedExe -PassThru
        Start-Sleep -Milliseconds 800

        Clear-AndSetLayout $fgNp $hklUs
        [CiDesktopProbe]::TypePhysicalKeys('hgsghl ')
        Start-Sleep -Milliseconds 350
        $guiResults['notepad_auto_off'] = (Get-FocusedDocText).Contains('hgsghl')
        Log "notepad_auto_off: pass=$($guiResults['notepad_auto_off'])"

        [CiDesktopProbe]::TypePhysicalKeys('ugd;l')
        Start-Sleep -Milliseconds 100
        [CiDesktopProbe]::SendCombo(0x11, 0, 0x41)
        Start-Sleep -Milliseconds 80
        [CiDesktopProbe]::SendCombo(0x11, 0x12, 0x4C) # Ctrl+Alt+L
        Start-Sleep -Milliseconds 500
        $guiResults['notepad_manual'] = (Get-FocusedDocText).Contains('السلام عليكم')
        Log "notepad_manual: pass=$($guiResults['notepad_manual'])"
    } finally {
        if (-not $np2.HasExited) { Stop-Process -Id $np2.Id -Force -ErrorAction SilentlyContinue }
    }

    # Re-enable AutoCorrect for Edge browser test
    Set-ItemProperty -Path 'HKCU:\Software\Sammly\KeySwitch' -Name 'AutoCorrect' -Value 1 -Type DWord
    Stop-Process -Id $appProc.Id -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 300
    $appProc = Start-Process -FilePath $installedExe -PassThru
    Start-Sleep -Milliseconds 800

    # Edge local HTML test page (if msedge.exe is installed)
    $edgePath = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
    if (-not (Test-Path $edgePath)) { $edgePath = "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe" }
    if (Test-Path $edgePath) {
        $htmlPath = Join-Path $outDir "edge-test-$ArchLabel.html"
        @'
<!DOCTYPE html>
<html><head><meta charset="utf-8"><title>KeySwitch Edge Test</title></head>
<body>
<input id="std-input" type="text" autofocus><br>
<textarea id="std-textarea" rows="3"></textarea><br>
<div id="ce-editor" contenteditable="true" style="border:1px solid #888;min-height:60px;"></div><br>
<input id="pw-input" type="password">
</body></html>
'@ | Set-Content $htmlPath -Encoding UTF8
        $edgeProc = Start-Process -FilePath $edgePath -ArgumentList "--new-window --no-first-run `"file:///$($htmlPath.Replace('\','/'))`"" -PassThru
        Start-Sleep -Milliseconds 2500
        try {
            $fgEdge = [CiDesktopProbe]::GetForegroundWindow()
            foreach ($field in @('edge_input', 'edge_textarea', 'edge_contenteditable')) {
                Clear-AndSetLayout $fgEdge $hklUs
                [CiDesktopProbe]::TypePhysicalKeys('hgsghl ')
                Start-Sleep -Milliseconds 500
                $txt = Get-FocusedDocText
                $guiResults[$field] = $txt.Contains('السلام')
                Log "$($field): pass=$($guiResults[$field])"
                [CiDesktopProbe]::Tap(0x09) # Tab to next field
                Start-Sleep -Milliseconds 250
            }
            # Password field must remain untouched
            [CiDesktopProbe]::PostMessage($fgEdge, 0x0050, [IntPtr]::Zero, $hklUs) | Out-Null
            Start-Sleep -Milliseconds 100
            [CiDesktopProbe]::TypePhysicalKeys('hgsghl ')
            Start-Sleep -Milliseconds 400
            $pwTxt = Get-FocusedDocText
            $guiResults['edge_password_protected'] = -not $pwTxt.Contains('السلام')
            Log "edge_password_protected: pass=$($guiResults['edge_password_protected'])"
        } finally {
            if (-not $edgeProc.HasExited) { Stop-Process -Id $edgeProc.Id -Force -ErrorAction SilentlyContinue }
        }
    }

    $guiResults['clipboard_preserved'] = ([System.Windows.Forms.Clipboard]::GetText() -eq 'SAVED_CLIPBOARD_WIN_987')
    Log "clipboard_preserved: pass=$($guiResults['clipboard_preserved'])"

    if (-not $appProc.HasExited) { Stop-Process -Id $appProc.Id -Force -ErrorAction SilentlyContinue }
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
