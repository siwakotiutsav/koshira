; Koshira Traditional Windows Setup Installer (x64 & ARM64)
; Build with: ISCC.exe /DArch=x64 /DSourceDir="..." /DOutputDir="..." windows\installer\koshira-setup.iss

#ifndef Arch
  #define Arch "x64"
#endif
#ifndef AppVersion
  #define AppVersion "5.1.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\release-artifacts"
#endif

[Setup]
AppId={{8E92D6F4-4B7C-4D39-9E55-1A9B3F22C7A1}
AppName=Koshira
AppVersion={#AppVersion}
AppVerName=Koshira {#AppVersion}
AppPublisher=Utsav Siwakoti
AppPublisherURL=https://github.com/siwakotiutsav/koshira
AppSupportURL=https://github.com/siwakotiutsav/koshira/issues
AppUpdatesURL=https://github.com/siwakotiutsav/koshira/releases
DefaultDirName={autopf}\Koshira
DefaultGroupName=Koshira
LicenseFile=..\..\LICENSE
OutputDir={#OutputDir}
OutputBaseFilename=Koshira-Setup-Windows-{#Arch}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\koshira.exe
UninstallDisplayName=Koshira ({#Arch})
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
PrivilegesRequiredOverridesAllowed=dialog
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Koshira"; Filename: "{app}\koshira.exe"
Name: "{autodesktop}\Koshira"; Filename: "{app}\koshira.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\koshira.exe"; Description: "{cm:LaunchProgram,Koshira}"; Flags: nowait postinstall skipifsilent
