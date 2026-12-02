using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Automation;
using System.Windows.Automation.Text;
using System.Windows.Forms;
using Microsoft.Win32;

namespace Sammly.KeySwitch;

internal static class Program
{
    [STAThread] static void Main()
    {
        using var single=new Mutex(true,@"Local\SammlyKeySwitch",out bool first); if(!first)return;
        ApplicationConfiguration.Initialize();
        try { using var tray=new KeySwitchTray(); Application.Run(tray); }
        catch { MessageBox.Show("Sammly KeySwitch could not start. Please reinstall from the official release.","Sammly KeySwitch",MessageBoxButtons.OK,MessageBoxIcon.Error); }
    }
}

internal sealed class ShortcutWindow : NativeWindow,IDisposable
{
    internal event Action? Pressed;
    private bool registered;
    internal ShortcutWindow() => CreateHandle(new CreateParams{Caption="Sammly KeySwitch shortcut"});
    internal bool Enable(bool value) {
        if(registered){Native.UnregisterHotKey(Handle,1);registered=false;}
        if(!value)return true;
        return registered=Native.RegisterHotKey(Handle,1,0x0001|0x0002|0x4000,0x4C); // Alt+Ctrl+NoRepeat, L
    }
    protected override void WndProc(ref Message m) { if(m.Msg==Native.WM_HOTKEY && m.WParam.ToInt32()==1) Pressed?.Invoke(); else base.WndProc(ref m); }
    public void Dispose(){Enable(false);DestroyHandle();}
}

internal sealed class KeySwitchTray : ApplicationContext
{
    private const string Name="Sammly KeySwitch", SettingsPath=@"Software\Sammly\KeySwitch", RunPath=@"Software\Microsoft\Windows\CurrentVersion\Run";
    private const string RunName="SammlyKeySwitch";
    private readonly ShortcutWindow window=new();
    private readonly NotifyIcon tray=new();
    private readonly ContextMenuStrip menu=new();
    private readonly ToolStripMenuItem status=new("Ready · جاهز") {Enabled=false};
    private readonly ToolStripMenuItem enable=new("Enabled · تفعيل");
    private readonly ToolStripMenuItem layout=new("Switch keyboard · تبديل اللغة");
    private readonly ToolStripMenuItem startup=new("Start with Windows · بدء التشغيل");
    private readonly KeyboardConverter converter;
    private readonly Icon icon;
    private bool enabled,switchLayout,busy;
    internal KeySwitchTray() {
        converter=new(File.ReadAllText(Path.Combine(AppContext.BaseDirectory,"layout.json")));
        enabled=ReadSetting("Enabled",true);switchLayout=ReadSetting("SwitchLayout",true);
        string iconPath=Path.Combine(AppContext.BaseDirectory,"sammly.ico");
        icon=File.Exists(iconPath)?new Icon(iconPath):(Icon)SystemIcons.Application.Clone();
        tray.Icon=icon;tray.Text=Name;tray.ContextMenuStrip=menu;
        menu.Items.Add(new ToolStripMenuItem(Name+" · 1"){Enabled=false});menu.Items.Add(status);menu.Items.Add(new ToolStripSeparator());
        enable.Click+=(_,_)=>{enabled=!enabled;SetEnabled();WriteSetting("Enabled",enabled);};
        layout.Checked=switchLayout;layout.Click+=(_,_)=>{switchLayout=!switchLayout;layout.Checked=switchLayout;WriteSetting("SwitchLayout",switchLayout);};
        startup.Click+=(_,_)=>ToggleStartup();
        menu.Items.AddRange(new ToolStripItem[]{enable,layout,startup,new ToolStripMenuItem("Select text → Ctrl + Alt + L"){Enabled=false},new ToolStripSeparator()});
        menu.Items.Add("About · صمملي",null,(_,_)=>About());menu.Items.Add("Visit sammly.com",null,(_,_)=>OpenSite());
        menu.Items.Add("Uninstall · إزالة البرنامج",null,(_,_)=>MessageBox.Show("Quit this app, then use Settings → Apps → Installed apps → Sammly KeySwitch → Uninstall.",Name));
        menu.Items.Add("Quit · خروج",null,(_,_)=>ExitThread());
        window.Pressed+=async ()=>await CorrectAsync();tray.DoubleClick+=(_,_)=>About();
        startup.Checked=StartupEnabled();SetEnabled();tray.Visible=true;
    }
    private void SetEnabled(){if(!window.Enable(enabled)){enabled=false;status.Text="Shortcut in use";}else status.Text=enabled?"Ready · جاهز":"Paused · متوقف";enable.Checked=enabled;tray.Text=Name+(enabled?"":" (paused)");}
    private static bool ReadSetting(string key,bool fallback){try{using var k=Registry.CurrentUser.OpenSubKey(SettingsPath);return k?.GetValue(key) is int v?v!=0:fallback;}catch{return fallback;}}
    private static void WriteSetting(string key,bool val){try{using var k=Registry.CurrentUser.CreateSubKey(SettingsPath);k.SetValue(key,val?1:0,RegistryValueKind.DWord);}catch{}}
    private static bool StartupEnabled(){try{using var k=Registry.CurrentUser.OpenSubKey(RunPath);return string.Equals(k?.GetValue(RunName) as string,"\""+Environment.ProcessPath+"\"",StringComparison.OrdinalIgnoreCase);}catch{return false;}}
    private void ToggleStartup(){try{using var k=Registry.CurrentUser.CreateSubKey(RunPath);if(StartupEnabled())k.DeleteValue(RunName,false);else k.SetValue(RunName,"\""+Environment.ProcessPath+"\"",RegistryValueKind.String);startup.Checked=StartupEnabled();}catch{status.Text="Startup setting unavailable";}}
    private static void OpenSite(){try{Process.Start(new ProcessStartInfo("https://sammly.com/"){UseShellExecute=true});}catch{}}
    private static void About(){
        using var form=new Form{Text=Name+" · 1",Width=390,Height=330,FormBorderStyle=FormBorderStyle.FixedDialog,MaximizeBox=false,MinimizeBox=false,StartPosition=FormStartPosition.CenterScreen};
        var panel=new FlowLayoutPanel{Dock=DockStyle.Fill,FlowDirection=FlowDirection.TopDown,WrapContents=false,Padding=new Padding(16),AutoScroll=true};
        string logo=Path.Combine(AppContext.BaseDirectory,"sammly-logo.png");
        if(File.Exists(logo)){try{using var img=Image.FromFile(logo);panel.Controls.Add(new PictureBox{Image=new Bitmap(img),Width=96,Height=96,BackColor=Color.White,SizeMode=PictureBoxSizeMode.Zoom});}catch{}}
        panel.Controls.Add(new Label{AutoSize=true,MaximumSize=new Size(320,0),Text="Sammly KeySwitch · 1\nتصحيح لغة الكيبورد العربي والإنجليزي\nFree open-source utility by Sammly · صمملي\nSelect text and press Ctrl + Alt + L.\nNo clipboard access or typed-text logging."});
        var link=new LinkLabel{AutoSize=true,Text="sammly.com"};link.LinkClicked+=(_,_)=>OpenSite();panel.Controls.Add(link);
        var close=new Button{Text="OK",AutoSize=true};close.Click+=(_,_)=>form.Close();panel.Controls.Add(close);form.Controls.Add(panel);form.ShowDialog();
        foreach(var pic in panel.Controls.OfType<PictureBox>())pic.Image?.Dispose();
    }
    private sealed record Selection(AutomationElement Element,TextPatternRange Range,string Text);
    private static Selection? GetSelection(){
        var el=AutomationElement.FocusedElement;if(el==null)return null;
        // Unknown, protected, disabled and non-editable providers are not accepted.
        if(el.GetCurrentPropertyValue(AutomationElement.IsPasswordProperty,true) is not bool password || password || !el.Current.IsEnabled)return null;
        if(el.Current.ControlType!=ControlType.Edit && el.Current.ControlType!=ControlType.Document)return null;
        if(!el.TryGetCurrentPattern(TextPattern.Pattern,out var obj) || obj is not TextPattern pattern)return null;
        var ranges=pattern.GetSelection();if(ranges.Length!=1)return null;
        if(ranges[0].GetAttributeValue(TextPattern.IsReadOnlyAttribute) is not bool readOnly || readOnly)return null;
        string text=ranges[0].GetText(4097);
        // No multiline injection; keep the first release deliberately conservative.
        if(text.Length is 0 or >4096 || text.Any(char.IsControl))return null;
        return new(el,ranges[0],text);
    }
    private async Task CorrectAsync(){
        if(!enabled||busy)return;busy=true;
        try {
            var hwnd=Native.GetForegroundWindow();if(hwnd==IntPtr.Zero)return;
            // Capture the focused target immediately, then wait for the shortcut modifiers to be released.
            var before=GetSelection();if(before==null){status.Text="Select supported editable text";return;}
            var result=converter.Convert(before.Text);if(result==null){status.Text="No safe conversion";return;}
            for(int i=0;i<30&&!Native.ModifiersReleased();i++)await Task.Delay(25);
            if(!Native.ModifiersReleased()||!enabled||Native.GetForegroundWindow()!=hwnd){status.Text="Target changed; try again";return;}
            var now=GetSelection();
            if(now==null||!before.Element.GetRuntimeId().SequenceEqual(now.Element.GetRuntimeId())||now.Text!=before.Text||before.Range.CompareEndpoints(TextPatternRangeEndpoint.Start,now.Range,TextPatternRangeEndpoint.Start)!=0||before.Range.CompareEndpoints(TextPatternRangeEndpoint.End,now.Range,TextPatternRangeEndpoint.End)!=0||Native.GetForegroundWindow()!=hwnd){status.Text="Selection changed; try again";return;}
            if(!Native.TypeUnicode(result.Text)){status.Text="Input blocked or incomplete; check your text";return;}
            if(switchLayout && Native.GetForegroundWindow()==hwnd) status.Text=Native.RequestLayout(hwnd,result.Target)?"Converted · layout requested":"Converted · add target keyboard";
            else status.Text="Converted · تم التصحيح";
        } catch { status.Text="Editor unsupported or blocked"; }
        finally {busy=false;}
    }
    protected override void ExitThreadCore(){window.Enable(false);tray.Visible=false;base.ExitThreadCore();}
    protected override void Dispose(bool disposing){if(disposing){tray.Visible=false;tray.Dispose();menu.Dispose();icon.Dispose();window.Dispose();}base.Dispose(disposing);}
}
