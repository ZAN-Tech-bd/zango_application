; Windows setup program. Built by .github/workflows/build.yml:
;   iscc /DVersion=1.2.0 /DArch=x64 windows\installer.iss
[Setup]
AppId={{7C0E5B1A-9B2D-4E5C-9D0F-2A6B8C1E4F37}
AppName=ZanGo
AppVersion={#Version}
AppPublisher=ZAN Tech
DefaultDirName={autopf}\ZanGo
DisableProgramGroupPage=yes
DisableDirPage=yes
; No administrator password needed: installs for the current user.
PrivilegesRequired=lowest
SetupIconFile=runner\resources\app_icon.ico
UninstallDisplayIcon={app}\zango.exe
OutputDir=..\out
OutputBaseFilename=ZanGo-windows-{#Arch}-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif

[Tasks]
Name: "desktopicon"; Description: "Put a ZanGo icon on the desktop"

[Files]
Source: "..\build\windows\{#Arch}\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{autoprograms}\ZanGo"; Filename: "{app}\zango.exe"
Name: "{autodesktop}\ZanGo"; Filename: "{app}\zango.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\zango.exe"; Description: "Start ZanGo"; Flags: nowait postinstall skipifsilent
