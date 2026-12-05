using System;
using System.Runtime.InteropServices;

namespace Sammly.KeySwitch;

internal static class Native
{
    internal const int WM_HOTKEY = 0x0312;
    internal const int WM_INPUTLANGCHANGEREQUEST = 0x0050;
    internal const int WH_KEYBOARD_LL = 13;
    internal const int WM_KEYDOWN = 0x0100;
    internal const int WM_SYSKEYDOWN = 0x0104;
    internal const uint LLKHF_INJECTED = 0x00000010;
    internal static readonly UIntPtr OurExtraInfoTag = new(0x534B5357u);

    internal const int VK_BACK = 0x08;
    internal const int VK_TAB = 0x09;
    internal const int VK_RETURN = 0x0D;
    internal const int VK_SHIFT = 0x10;
    internal const int VK_CONTROL = 0x11;
    internal const int VK_MENU = 0x12;
    internal const int VK_ESCAPE = 0x1B;
    internal const int VK_SPACE = 0x20;
    internal const int VK_PRIOR = 0x21;
    internal const int VK_NEXT = 0x22;
    internal const int VK_END = 0x23;
    internal const int VK_HOME = 0x24;
    internal const int VK_LEFT = 0x25;
    internal const int VK_UP = 0x26;
    internal const int VK_RIGHT = 0x27;
    internal const int VK_DOWN = 0x28;
    internal const int VK_DELETE = 0x2E;
    internal const int VK_LWIN = 0x5B;
    internal const int VK_RWIN = 0x5C;

    internal delegate IntPtr LowLevelKeyboardProc(int nCode, IntPtr wParam, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    internal struct KBDLLHOOKSTRUCT
    {
        public uint vkCode;
        public uint scanCode;
        public uint flags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct GUITHREADINFO
    {
        public int cbSize;
        public uint flags;
        public IntPtr hwndActive;
        public IntPtr hwndFocus;
        public IntPtr hwndCapture;
        public IntPtr hwndMenuOwner;
        public IntPtr hwndMoveSize;
        public IntPtr hwndCaret;
        public RECT rcCaret;
    }

    [StructLayout(LayoutKind.Sequential)]
    internal struct RECT
    {
        public int Left, Top, Right, Bottom;
    }

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool RegisterHotKey(IntPtr hWnd, int id, uint mod, uint vk);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool UnregisterHotKey(IntPtr hWnd, int id);

    [DllImport("user32.dll")]
    internal static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    internal static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool GetGUIThreadInfo(uint idThread, ref GUITHREADINFO lpgui);

    [DllImport("user32.dll")]
    internal static extern short GetAsyncKeyState(int key);

    [DllImport("user32.dll")]
    internal static extern IntPtr GetKeyboardLayout(uint idThread);

    [DllImport("user32.dll")]
    internal static extern int GetKeyboardLayoutList(int count, [Out] IntPtr[]? layouts);

    [DllImport("user32.dll")]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool PostMessage(IntPtr hwnd, int msg, IntPtr wp, IntPtr lp);

    [DllImport("user32.dll", SetLastError = true)]
    internal static extern IntPtr SetWindowsHookEx(int idHook, LowLevelKeyboardProc lpfn, IntPtr hMod, uint dwThreadId);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    internal static extern bool UnhookWindowsHookEx(IntPtr hhk);

    [DllImport("user32.dll")]
    internal static extern IntPtr CallNextHookEx(IntPtr hhk, int nCode, IntPtr wParam, IntPtr lParam);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    internal static extern IntPtr GetModuleHandle(string? lpModuleName);

    [DllImport("user32.dll")]
    internal static extern uint GetClipboardSequenceNumber();

    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint count, [In] Input[] inputs, int size);

    [StructLayout(LayoutKind.Sequential)]
    private struct Input
    {
        public uint type;
        public InputUnion data;
    }

    [StructLayout(LayoutKind.Explicit)]
    private struct InputUnion
    {
        [FieldOffset(0)] public MouseInput mouse;
        [FieldOffset(0)] public KeyboardInput keyboard;
        [FieldOffset(0)] public HardwareInput hardware;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MouseInput
    {
        public int dx, dy;
        public uint mouseData, flags, time;
        public UIntPtr extra;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct KeyboardInput
    {
        public ushort vk, scan;
        public uint flags, time;
        public UIntPtr extra;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct HardwareInput
    {
        public uint message;
        public ushort low, high;
    }

    internal static bool ModifiersReleased()
    {
        // Only check shortcut/navigation modifiers; never observe arbitrary characters.
        foreach (var k in new[] { VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN })
        {
            if ((GetAsyncKeyState(k) & 0x8000) != 0) return false;
        }
        return true;
    }

    internal static bool IsNonImeKeyboardActive(IntPtr hwnd)
    {
        if (hwnd == IntPtr.Zero) return false;
        uint tid = 0;
        var gui = new GUITHREADINFO { cbSize = Marshal.SizeOf<GUITHREADINFO>() };
        if (GetGUIThreadInfo(0, ref gui) && gui.hwndFocus != IntPtr.Zero)
        {
            tid = GetWindowThreadProcessId(gui.hwndFocus, out _);
        }
        if (tid == 0)
        {
            tid = GetWindowThreadProcessId(hwnd, out _);
        }
        if (tid == 0) return false;
        uint hkl = unchecked((uint)GetKeyboardLayout(tid).ToInt64());
        return (hkl & 0xF0000000u) != 0xE0000000u;
    }

    internal static bool TypeUnicode(string text)
    {
        if (string.IsNullOrEmpty(text)) return false;
        var events = new Input[text.Length * 2];
        for (int i = 0; i < text.Length; i++)
        {
            events[i * 2] = new Input
            {
                type = 1,
                data = new InputUnion { keyboard = new KeyboardInput { scan = text[i], flags = 0x0004, extra = OurExtraInfoTag } }
            };
            events[i * 2 + 1] = new Input
            {
                type = 1,
                data = new InputUnion { keyboard = new KeyboardInput { scan = text[i], flags = 0x0006, extra = OurExtraInfoTag } }
            };
        }
        return SendInput((uint)events.Length, events, Marshal.SizeOf<Input>()) == (uint)events.Length;
    }

    internal static bool SendCtrlV()
    {
        const ushort vkCtrl = 0x11;
        const ushort vkV = 0x56;
        const uint keyUp = 0x0002;
        var events = new[]
        {
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkCtrl, extra = OurExtraInfoTag } } },
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkV, extra = OurExtraInfoTag } } },
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkV, flags = keyUp, extra = OurExtraInfoTag } } },
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkCtrl, flags = keyUp, extra = OurExtraInfoTag } } }
        };
        return SendInput((uint)events.Length, events, Marshal.SizeOf<Input>()) == (uint)events.Length;
    }

    internal static bool SendShiftDown()
    {
        const ushort vkLShift = 0xA0;
        var events = new[]
        {
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkLShift, scan = 0x2A, extra = OurExtraInfoTag } } }
        };
        return SendInput(1, events, Marshal.SizeOf<Input>()) == 1;
    }

    internal static bool SendLeftArrow()
    {
        const ushort vkLeft = 0x25;
        const uint extended = 0x0001;
        const uint keyUp = 0x0002;
        var events = new[]
        {
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkLeft, scan = 0x4B, flags = extended, extra = OurExtraInfoTag } } },
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkLeft, scan = 0x4B, flags = extended | keyUp, extra = OurExtraInfoTag } } }
        };
        return SendInput(2, events, Marshal.SizeOf<Input>()) == 2;
    }

    internal static bool SendShiftUp()
    {
        const ushort vkLShift = 0xA0;
        const uint keyUp = 0x0002;
        var events = new[]
        {
            new Input { type = 1, data = new InputUnion { keyboard = new KeyboardInput { vk = vkLShift, scan = 0x2A, flags = keyUp, extra = OurExtraInfoTag } } }
        };
        return SendInput(1, events, Marshal.SizeOf<Input>()) == 1;
    }

    internal static bool RequestLayout(IntPtr hwnd, KeyboardConverter.Direction target)
    {
        if (hwnd == IntPtr.Zero) return false;
        int n = GetKeyboardLayoutList(0, null);
        if (n <= 0 || n > 256) return false;
        var layouts = new IntPtr[n];
        int actual = GetKeyboardLayoutList(n, layouts);
        uint preferredHkl = target == KeyboardConverter.Direction.Arabic ? 0x04010401u : 0x04090409u;
        uint preferredLang = target == KeyboardConverter.Direction.Arabic ? 0x01u : 0x09u;

        IntPtr chosen = IntPtr.Zero;
        for (int i = 0; i < actual; i++)
        {
            if (unchecked((uint)layouts[i].ToInt64()) == preferredHkl)
            {
                chosen = layouts[i];
                break;
            }
        }
        if (chosen == IntPtr.Zero)
        {
            for (int i = 0; i < actual; i++)
            {
                uint raw = unchecked((uint)layouts[i].ToInt64());
                if ((raw & 0x3FFu) == preferredLang && (raw & 0xF0000000u) != 0xE0000000u)
                {
                    chosen = layouts[i];
                    break;
                }
            }
        }
        if (chosen == IntPtr.Zero) return false;

        uint tid = GetWindowThreadProcessId(hwnd, out _);
        var gui = new GUITHREADINFO { cbSize = Marshal.SizeOf<GUITHREADINFO>() };
        bool sent = PostMessage(hwnd, WM_INPUTLANGCHANGEREQUEST, IntPtr.Zero, chosen);
        if (tid != 0 && GetGUIThreadInfo(tid, ref gui) && gui.hwndFocus != IntPtr.Zero && gui.hwndFocus != hwnd)
        {
            sent |= PostMessage(gui.hwndFocus, WM_INPUTLANGCHANGEREQUEST, IntPtr.Zero, chosen);
        }
        return sent;
    }
}
