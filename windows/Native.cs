using System;
using System.Runtime.InteropServices;

namespace Sammly.KeySwitch;
internal static class Native
{
    internal const int WM_HOTKEY=0x0312, WM_INPUTLANGCHANGEREQUEST=0x0050;
    [DllImport("user32.dll",SetLastError=true)] [return:MarshalAs(UnmanagedType.Bool)] internal static extern bool RegisterHotKey(IntPtr hWnd,int id,uint mod,uint vk);
    [DllImport("user32.dll")] [return:MarshalAs(UnmanagedType.Bool)] internal static extern bool UnregisterHotKey(IntPtr hWnd,int id);
    [DllImport("user32.dll")] internal static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] internal static extern short GetAsyncKeyState(int key);
    [DllImport("user32.dll")] internal static extern int GetKeyboardLayoutList(int count,[Out] IntPtr[]? layouts);
    [DllImport("user32.dll")] [return:MarshalAs(UnmanagedType.Bool)] internal static extern bool PostMessage(IntPtr hwnd,int msg,IntPtr wp,IntPtr lp);
    [DllImport("user32.dll",SetLastError=true)] private static extern uint SendInput(uint count,[In] Input[] inputs,int size);
    [StructLayout(LayoutKind.Sequential)] private struct Input { public uint type; public InputUnion data; }
    [StructLayout(LayoutKind.Explicit)] private struct InputUnion {
        [FieldOffset(0)] public MouseInput mouse;
        [FieldOffset(0)] public KeyboardInput keyboard;
        [FieldOffset(0)] public HardwareInput hardware;
    }
    [StructLayout(LayoutKind.Sequential)] private struct MouseInput { public int dx,dy; public uint mouseData,flags,time; public UIntPtr extra; }
    [StructLayout(LayoutKind.Sequential)] private struct KeyboardInput { public ushort vk,scan; public uint flags,time; public UIntPtr extra; }
    [StructLayout(LayoutKind.Sequential)] private struct HardwareInput { public uint message; public ushort low,high; }
    internal static bool ModifiersReleased() {
        // Only check the shortcut modifiers; never observe arbitrary typed characters.
        foreach (var k in new[]{0x10,0x11,0x12,0x5B,0x5C}) if ((GetAsyncKeyState(k)&0x8000)!=0) return false;
        return true;
    }
    internal static bool TypeUnicode(string text) {
        var events=new Input[text.Length*2];
        for(int i=0;i<text.Length;i++) {
            events[i*2]=new Input { type=1, data=new InputUnion { keyboard=new KeyboardInput { scan=text[i],flags=0x4 } } };
            events[i*2+1]=new Input { type=1, data=new InputUnion { keyboard=new KeyboardInput { scan=text[i],flags=0x6 } } };
        }
        return SendInput((uint)events.Length,events,Marshal.SizeOf<Input>())==(uint)events.Length;
    }
    internal static bool RequestLayout(IntPtr hwnd,KeyboardConverter.Direction target) {
        // Only ask the focused app to switch to an already installed standard layout.
        int n=GetKeyboardLayoutList(0,null); if(n<=0 || n>256)return false;
        var layouts=new IntPtr[n];int actual=GetKeyboardLayoutList(n,layouts);
        uint wanted=target==KeyboardConverter.Direction.Arabic?0x04010401u:0x04090409u;
        for(int i=0;i<actual;i++) if(unchecked((uint)layouts[i].ToInt64())==wanted) return PostMessage(hwnd,WM_INPUTLANGCHANGEREQUEST,IntPtr.Zero,layouts[i]);
        return false;
    }
}
