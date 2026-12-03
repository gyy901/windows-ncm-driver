#ifndef PayloadDir
  #error PayloadDir is required
#endif
#ifndef OutputDir
  #error OutputDir is required
#endif
#ifndef BuildVersion
  #define BuildVersion "1.0.0"
#endif

#ifndef TargetLabel
  #error Target profile definitions are required; use scripts/build_installer.ps1
#endif

[Setup]
AppId={#TargetAppId}
AppName=BeeOne NCM Host 驱动（Windows 10 {#TargetLabel} 测试版）
AppVersion={#BuildVersion}
AppPublisher=Windows NCM Driver Project
DefaultDirName={autopf}\{#InstallDirectory}
DefaultGroupName={#InstallDirectory}
DisableProgramGroupPage=yes
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.{#MinimumBuild}
OutputDir={#OutputDir}
OutputBaseFilename={#OutputStem}-x64-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
InfoBeforeFile={#NoticeFile}
UninstallDisplayName=BeeOne NCM Host 驱动（Windows 10 {#TargetLabel} 测试版）
CloseApplications=no
RestartApplications=no
SetupLogging=yes
UsePreviousTasks=no
UsePreviousLanguage=no
ShowLanguageDialog=no

[Languages]
Name: "zhcn"; MessagesFile: "ChineseSimplified.isl"

[Tasks]
Name: "trusttestcert"; Description: "在此测试机上信任本次构建的测试证书（测试版安装必选）"; Flags: unchecked

[Files]
Source: "{#PayloadDir}\*"; DestDir: "{app}\payload"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "Manage-Driver.ps1"; DestDir: "{app}\installer"; Flags: ignoreversion

[Icons]
Name: "{group}\驱动包与日志"; Filename: "{app}"
Name: "{group}\卸载 BeeOne NCM 测试驱动"; Filename: "{uninstallexe}"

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
    SuppressibleMsgBox('此测试签名驱动需要您明确同意信任测试证书。请仅在专用测试机上勾选测试证书任务后继续。', mbError, MB_OK, IDOK);
    Result := False;
  end;
end;

procedure DriverOutput(const S: String; const Error, FirstLine: Boolean);
var
  Stage, Caption: String;
begin
  Log(S);
  if Pos('BEEONE_STAGE|', S) <> 1 then Exit;
  Stage := Copy(S, 14, Length(S));
  Caption := '';
  if Stage = 'Startup' then Caption := '正在启动驱动安装组件...';
  if Stage = 'ValidatePayload' then Caption := '正在校验驱动包完整性...';
  if Stage = 'FindExisting' then Caption := '正在检查已有的目标驱动包...';
  if Stage = 'TrustCertificate' then Caption := '正在添加您已同意的测试证书...';
  if Stage = 'InstallDriver' then Caption := 'Windows 正在安装驱动并更新匹配设备，请稍候。此步骤可能需要较长时间。';
  if Stage = 'VerifyDriver' then Caption := '正在验证 Windows 驱动存储中的安装结果...';
  if Stage = 'SaveState' then Caption := '正在保存驱动与证书归属记录...';
  if Stage = 'RemoveDriver' then Caption := '正在验证归属并移除本安装器拥有的驱动包...';
  if Stage = 'RemoveCertificates' then Caption := '正在清理本安装器新增的测试证书...';
  if Stage = 'Complete' then Caption := '驱动操作已完成。';
  if Caption <> '' then
    if IsUninstaller then
      UninstallProgressForm.StatusLabel.Caption := Caption
    else
      WizardForm.StatusLabel.Caption := Caption;
end;

function RunDriverAction(Action: String): Boolean;
var
  Code: Integer;
  Params: String;
begin
  Code := -1;
  Log('Driver action starting: ' + Action + '; language=' + ActiveLanguage);
  if not IsUninstaller then
  begin
    WizardForm.ProgressGauge.Style := npbstMarquee;
    WizardForm.StatusLabel.Caption := '文件复制完成，正在启动 Windows 驱动安装，请稍候...';
    WizardForm.FilenameLabel.Caption := '详细步骤和耗时记录在安装目录的 logs 文件夹中。';
  end;
  Params := '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + ExpandConstant('{app}\installer\Manage-Driver.ps1') + '" -Action ' + Action;
  Result := ExecAndLogOutput(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'), Params, ExpandConstant('{app}'), SW_HIDE, ewWaitUntilTerminated, Code, @DriverOutput);
  if not IsUninstaller then WizardForm.ProgressGauge.Style := npbstNormal;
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
      RaiseException('驱动安装失败。请查看安装目录中 logs 文件夹内的 Install.log，了解具体步骤和耗时。');
    DriverFailed := False;
    WizardForm.FinishedLabel.Caption := '驱动包已加入 Windows 驱动存储，Windows 已尝试更新匹配设备。设备绑定、加载和联网仍需连接兼容设备另行验证。';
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
      SuppressibleMsgBox('驱动卸载失败，已保留安装文件以供排查。请查看安装目录 logs 文件夹中的 Uninstall.log。', mbError, MB_OK, IDOK);
      { Stop before Inno removes files; event exceptions alone are not a reliable exit status. }
      ExitProcess(1);
    end;
end;

function UninstallNeedRestart: Boolean;
begin
  Result := RestartNeeded;
end;
