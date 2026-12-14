; AuraDay Traditional Windows Setup Installer (x64 & ARM64)
; Build with: ISCC.exe /DArch=x64 /DSourceDir="..." /DOutputDir="..." windows\installer\auraday-setup.iss

#ifndef Arch
  #define Arch "x64"
#endif
#ifndef AppVersion
  #define AppVersion "2.0.0"
#endif
#ifndef SourceDir
  #define SourceDir "..\..\build\windows\x64\runner\Release"
#endif
#ifndef OutputDir
  #define OutputDir "..\..\release-artifacts"
#endif

[Setup]
AppId={{8E92D6F4-4B7C-4D39-9E55-1A9B3F22C7A1}
AppName=AuraDay
AppVersion={#AppVersion}
AppVerName=AuraDay {#AppVersion}
AppPublisher=Utsav Siwakoti
AppPublisherURL=https://github.com/siwakotiutsav/auraday
AppSupportURL=https://github.com/siwakotiutsav/auraday/issues
AppUpdatesURL=https://github.com/siwakotiutsav/auraday/releases
DefaultDirName={autopf}\AuraDay
DefaultGroupName=AuraDay
LicenseFile=..\..\LICENSE
OutputDir={#OutputDir}
OutputBaseFilename=AuraDay-Setup-Windows-{#Arch}
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\auraday.exe
UninstallDisplayName=AuraDay ({#Arch})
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
Name: "{autoprograms}\AuraDay"; Filename: "{app}\auraday.exe"
Name: "{autodesktop}\AuraDay"; Filename: "{app}\auraday.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\auraday.exe"; Description: "{cm:LaunchProgram,AuraDay}"; Flags: nowait postinstall skipifsilent
