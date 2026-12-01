#ifndef PayloadDir
  #error PayloadDir is required
#endif
#ifndef OutputDir
  #error OutputDir is required
#endif
#ifndef BuildVersion
  #define BuildVersion "1.0.0"
#endif

[Setup]
AppId={{274496E7-9B53-4368-BA4A-95432154BB81}
AppName=BeeOne NCM Host Driver (Test Build)
AppVersion={#BuildVersion}
AppPublisher=Windows NCM Driver Project
DefaultDirName={autopf}\BeeOne NCM Test Driver
DefaultGroupName=BeeOne NCM Test Driver
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.19041
OutputDir={#OutputDir}
OutputBaseFilename=windows-ncm-driver-windows10-2004-x64-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
InfoBeforeFile=INSTALLER-NOTICE.txt
UninstallDisplayName=BeeOne NCM Host Driver (Test Build)
CloseApplications=no
RestartApplications=no
SetupLogging=yes
UsePreviousTasks=no

[Tasks]
Name: "trusttestcert"; Description: "Trust this build's test certificate on this test machine (required for this test build)"; Flags: unchecked

[Files]
Source: "{#PayloadDir}\*"; DestDir: "{app}\payload"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "Manage-Driver.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion

[Icons]
Name: "{group}\Driver package and logs"; Filename: "{app}"
Name: "{group}\Uninstall BeeOne NCM Test Driver"; Filename: "{uninstallexe}"

[UninstallDelete]
Type: files; Name: "{app}\driver-install-state.json"
Type: filesandordirs; Name: "{app}\logs"

[Code]
var
  RestartNeeded: Boolean;
  DriverFailed: Boolean;

procedure ExitProcess(ExitCode: Cardinal);
  external 'ExitProcess@kernel32.dll stdcall';

function NextButtonClick(CurPageID: Integer): Boolean;
begin
  Result := True;
  if (CurPageID = wpReady) and not WizardIsTaskSelected('trusttestcert') then
  begin
    SuppressibleMsgBox('This test-signed driver requires explicit certificate trust. Select the test certificate task to continue on a dedicated test machine.', mbError, MB_OK, IDOK);
    Result := False;
  end;
end;

function RunDriverAction(Action: String): Boolean;
var
  Code: Integer;
  Params: String;
begin
  Params := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\installer\Manage-Driver.ps1') + '" -Action ' + Action;
  Result := Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), Params, ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, Code);
  if Result then Result := (Code = 0) or (Code = 3010);
  if Result then RestartNeeded := Code = 3010;
  Log('Driver action ' + Action + ' exit code: ' + IntToStr(Code));
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    DriverFailed := True;
    if not RunDriverAction('Install') then
      RaiseException('Driver installation failed. See the logs folder in the installation directory.');
    DriverFailed := False;
    WizardForm.FinishedLabel.Caption := 'The driver package was added to the Windows Driver Store. Matching devices are updated when eligible. Device binding and network operation require a compatible device; they have not been verified here.';
  end;
end;

function GetCustomSetupExitCode: Integer;
begin
  if DriverFailed then Result := 1 else Result := 0;
end;

function NeedRestart: Boolean;
begin
  Result := RestartNeeded;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
    if not RunDriverAction('Uninstall') then
    begin
      SuppressibleMsgBox('Driver removal failed. Files were retained for diagnosis. See the installation logs.', mbError, MB_OK, IDOK);
      { Stop before Inno removes files; event exceptions alone are not a reliable exit status. }
      ExitProcess(1);
    end;
end;

function UninstallNeedRestart: Boolean;
begin
  Result := RestartNeeded;
end;
