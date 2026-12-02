#define AppName "Sammly KeySwitch"
#define AppVersion "1"
[Setup]
AppId={{05E2C339-C7AF-49A9-8E7C-5A3BEE3CD382}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Sammly
AppPublisherURL=https://sammly.com/
AppSupportURL=https://github.com/SammlyCode/sammly-keyswitch/issues
DefaultDirName={localappdata}\Programs\Sammly KeySwitch
DefaultGroupName=Sammly KeySwitch
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Sammly-KeySwitch-1-Windows-x64-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\assets\sammly.ico
UninstallDisplayIcon={app}\SammlyKeySwitch.exe
AppMutex=Local\SammlyKeySwitch
CloseApplications=yes
RestartApplications=no
[Files]
Source: "..\dist\windows-x64\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
[Icons]
Name: "{autoprograms}\Sammly KeySwitch"; Filename: "{app}\SammlyKeySwitch.exe"
[Tasks]
Name: "autostart"; Description: "Start Sammly KeySwitch when I sign in"; Flags: checkedonce
[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "SammlyKeySwitch"; ValueData: """{app}\SammlyKeySwitch.exe"""; Tasks: autostart; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\Sammly\KeySwitch"; Flags: uninsdeletekey dontcreatekey
[Run]
Filename: "{app}\SammlyKeySwitch.exe"; Description: "Open Sammly KeySwitch"; Flags: nowait postinstall skipifsilent
