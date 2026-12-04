; Compile with Inno Setup 6 after staging target/package/windows.
#ifndef AppVersion
  #error AppVersion must be supplied
#endif
#ifndef NativeVersion
  #error NativeVersion must be supplied
#endif
#ifndef Arch
  #error Arch must be supplied: x64 or arm64
#endif
; x64compatible also admits Arm64 Windows 11, which runs x64 apps under
; emulation; the arm64 installer is native there.
#if Arch == "x64"
  #define Architectures "x64compatible"
#elif Arch == "arm64"
  #define Architectures "arm64"
#else
  #error Arch must be x64 or arm64
#endif

[Setup]
AppId={{2F3BF8A5-8BA6-449F-B3EE-1064D116D982}
AppName=Mail Fork
AppVersion={#AppVersion}
VersionInfoVersion={#NativeVersion}
AppPublisher=Mail Fork
AppPublisherURL=https://github.com/DavidWarcraft/flectar-mail-fork
DefaultDirName={localappdata}\Programs\Mail Fork
PrivilegesRequired=lowest
ArchitecturesAllowed={#Architectures}
ArchitecturesInstallIn64BitMode={#Architectures}
MinVersion=10.0
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\mail-fork.exe
SetupIconFile=..\..\resources\app-icon\flectar-mail.ico
OutputDir=..\..\target
OutputBaseFilename=flectar-mail-windows-{#Arch}-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
; Tell Windows about the mail link handler below on install and uninstall.
ChangesAssociations=yes

[Files]
Source: "..\..\target\package\windows\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

; Offered as the default email app in Settings > Apps > Default apps. Only
; the user can make it the default, so the shared mailto key is left alone.
; The link is the whole command line after the option, as
; src/mailto_links.rs requires. src/default_email_app.rs writes the same
; layout under other names for the portable build.
[Registry]
Root: HKA; Subkey: "Software\Classes\MailFork.Url.mailto"; ValueType: string; ValueName: ""; ValueData: "Mail Fork email link"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\MailFork.Url.mailto"; ValueType: string; ValueName: "FriendlyTypeName"; ValueData: "Mail Fork email link"
Root: HKA; Subkey: "Software\Classes\MailFork.Url.mailto\DefaultIcon"; ValueType: string; ValueName: ""; ValueData: """{app}\mail-fork.exe"",0"
Root: HKA; Subkey: "Software\Classes\MailFork.Url.mailto\shell\open\command"; ValueType: string; ValueName: ""; ValueData: """{app}\mail-fork.exe"" --mailto ""%1"""
Root: HKA; Subkey: "Software\Clients\Mail\Mail Fork"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Clients\Mail\Mail Fork\Capabilities"; ValueType: string; ValueName: "ApplicationName"; ValueData: "Mail Fork"
Root: HKA; Subkey: "Software\Clients\Mail\Mail Fork\Capabilities"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "Native, offline-first email client"
Root: HKA; Subkey: "Software\Clients\Mail\Mail Fork\Capabilities"; ValueType: string; ValueName: "ApplicationIcon"; ValueData: """{app}\mail-fork.exe"",0"
Root: HKA; Subkey: "Software\Clients\Mail\Mail Fork\Capabilities\URLAssociations"; ValueType: string; ValueName: "mailto"; ValueData: "MailFork.Url.mailto"
Root: HKA; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "Mail Fork"; ValueData: "Software\Clients\Mail\Mail Fork\Capabilities"; Flags: uninsdeletevalue
; Windows that open links belong to the app's taskbar button.
Root: HKA; Subkey: "Software\Classes\MailFork.Url.mailto"; ValueType: string; ValueName: "AppUserModelID"; ValueData: "MailFork.Desktop"

; New-mail notifications: the class Windows starts the app through when a
; notification or one of its buttons is clicked, also after the app has quit.
; The Start menu shortcut below names it with the app id the toasts use; the
; app checks this command to tell the installed copy from a portable one.
; Both are in src/notifications/windows.rs.
Root: HKA; Subkey: "Software\Classes\CLSID\{{8bfc1b89-9dfe-46ec-9f31-2932b7d45720}"; Flags: uninsdeletekey
Root: HKA; Subkey: "Software\Classes\CLSID\{{8bfc1b89-9dfe-46ec-9f31-2932b7d45720}\LocalServer32"; ValueType: string; ValueName: ""; ValueData: """{app}\mail-fork.exe"" --toast-activated"

[Icons]
Name: "{userprograms}\Mail Fork"; Filename: "{app}\mail-fork.exe"; AppUserModelID: "MailFork.Desktop"; AppUserModelToastActivatorCLSID: "8bfc1b89-9dfe-46ec-9f31-2932b7d45720"

[Run]
Filename: "{app}\mail-fork.exe"; Description: "Open Mail Fork"; Flags: nowait postinstall skipifsilent

[Code]
// The app registers its own per-user sign-in entry; remove it with the app so
// Windows does not keep a startup item that points at a deleted executable.
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
  begin
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'Mail Fork');
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run', 'Mail Fork');
  end;
end;
