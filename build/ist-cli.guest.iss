; ============================================================================
; IST CLI — self-contained Windows installer (Inno Setup)
; Bundles: portable Node.js (+ npm) + assembled @ist/* node_modules (+ prebuilt
;          node-pty conpty.node) + isesh/imessenger .cmd shims.
; Does NOT bundle any AI CLI. Registers PATH so the user can, post-install, run:
;     npm i -g @anthropic-ai/claude-code   (or any AI CLI they choose)
; and have its global bin resolve on PATH.
;
; Silent install supported:  ist-cli-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART
; ============================================================================

#define MyAppName "IST CLI"
#define MyAppVersion "0.6.3"
#define MyAppPublisher "MicrowiseAI"

[Setup]
AppId={{5F3B6D2A-9C41-4E77-AE21-IST-CLI-WIN32}}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={autopf}\IST-CLI
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
DisableDirPage=no
UsePreviousAppDir=yes
; S6: never re-select a task (execpolicy) remembered from a previous install - consent is per run.
UsePreviousTasks=no
OutputDir=C:\ist-build
OutputBaseFilename=ist-cli-setup
Compression=lzma2/max
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
ChangesEnvironment=yes
WizardStyle=modern
UninstallDisplayName={#MyAppName}

[Tasks]
; S6 execution policy — unchecked by default (explicit consent). Shown only when the persistent
; policy is Restricted and NOT enforced by Group Policy. Silent installs never change it unless
; /MERGETASKS="execpolicy" is passed. See docs/execution-policy.md.
Name: "execpolicy"; Description: "Allow PowerShell scripts for my user (Set-ExecutionPolicy -Scope CurrentUser RemoteSigned). Needed for npm / claude in PowerShell; cmd works without it."; GroupDescription: "PowerShell execution policy is Restricted:"; Flags: unchecked; Check: ExecPolicyChangeable

[Files]
; Portable Node.js (includes npm/npx)
Source: "C:\ist-build\payload\node\*"; DestDir: "{app}\node"; Flags: recursesubdirs createallsubdirs ignoreversion
; Assembled @ist/* node_modules (+ node-pty prebuilt conpty.node)
Source: "C:\ist-build\payload\app\*";  DestDir: "{app}\app";  Flags: recursesubdirs createallsubdirs ignoreversion
; Entry-point shims
Source: "C:\ist-build\payload\bin\*";  DestDir: "{app}\bin";  Flags: recursesubdirs createallsubdirs ignoreversion

[UninstallDelete]
Type: filesandordirs; Name: "{app}"

[Code]
const
  ENV_HKLM = 'SYSTEM\CurrentControlSet\Control\Session Manager\Environment';
  ENV_HKCU = 'Environment';
  { S6 execution policy — byte-identical to install.ps1 $EpClassify / $EpSet
    (scripts/check-execpolicy-sync.sh). Exit codes: 0 allowed, 10 Restricted (changeable),
    20 enforced by Group Policy, 30 AllSigned explicit. }
  EP_CLASSIFY = '$l=@{};Get-ExecutionPolicy -List|ForEach-Object{$l[[string]$_.Scope]=[string]$_.ExecutionPolicy};$e=$null;$src=$null;foreach($s in ''MachinePolicy'',''UserPolicy'',''CurrentUser'',''LocalMachine''){if($l[$s] -and $l[$s] -ne ''Undefined''){$e=$l[$s];$src=$s;break}};if(-not $e){$src=''Default'';if($l[''Process''] -eq ''Undefined''){$e=[string](Get-ExecutionPolicy)}elseif($PSVersionTable.PSEdition -eq ''Core''){$e=''RemoteSigned''}elseif((Get-CimInstance Win32_OperatingSystem).ProductType -eq 1){$e=''Restricted''}else{$e=''RemoteSigned''}};Write-Output ($src+''=''+$e);if(@(''RemoteSigned'',''Unrestricted'',''Bypass'') -contains $e){exit 0};if(@(''MachinePolicy'',''UserPolicy'') -contains $src){exit 20};if($e -eq ''AllSigned''){exit 30};exit 10';
  EP_SET = '$k=''HKCU:\Software\IST-CLI'';if(-not(Test-Path $k)){New-Item -Path $k|Out-Null};$n=''ExecPolicyBefore'';if($PSVersionTable.PSEdition -eq ''Core''){$n=''ExecPolicyBeforePwsh''};Set-ItemProperty -Path $k -Name $n -Value ([string](Get-ExecutionPolicy -Scope CurrentUser));Set-ItemProperty -Path $k -Name ($n+''At'') -Value ((Get-Date).ToString(''o''));try{Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop}catch{};if([string](Get-ExecutionPolicy -Scope CurrentUser) -eq ''RemoteSigned''){exit 0};exit 1';

var
  EpChecked: Boolean;
  EpCode: Integer;       { Windows PowerShell 5.1 classify result }
  EpPwshCode: Integer;   { PowerShell 7 classify result (0 if absent) }

function PsExe: string;
begin
  Result := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
end;

function PwshExe: string;
begin
  Result := ExpandConstant('{commonpf64}\PowerShell\7\pwsh.exe');
end;

{ Run a PowerShell command as the ORIGINAL (non-elevated) user, so CurrentUser = the real user }
function RunPs(const Exe, Cmd: string): Integer;
var
  RC: Integer;
begin
  if not ExecAsOriginalUser(Exe, '-NoProfile -NonInteractive -Command "' + Cmd + '"', '',
                            SW_HIDE, ewWaitUntilTerminated, RC) then
    RC := -1;
  Result := RC;
end;

procedure EpEnsure;
begin
  if EpChecked then
    exit;
  EpChecked := True;
  EpCode := RunPs(PsExe, EP_CLASSIFY);
  if FileExists(PwshExe) then
    EpPwshCode := RunPs(PwshExe, EP_CLASSIFY)
  else
    EpPwshCode := 0;
  Log(Format('[execpolicy] classify: WindowsPowerShell=%d pwsh=%d (0 ok, 10 Restricted, 20 GroupPolicy, 30 AllSigned)', [EpCode, EpPwshCode]));
end;

function ExecPolicyChangeable: Boolean;
begin
  EpEnsure;
  Result := (EpCode = 10) or (EpPwshCode = 10);
end;

function EpGuidance: string;
begin
  Result := '';
  if (EpCode = 0) and (EpPwshCode = 0) then
    exit;
  if (EpCode = 20) or (EpPwshCode = 20) then
    Result := 'PowerShell execution policy is enforced by Group Policy and was not changed (ask your administrator).'
  else
    Result := 'PowerShell execution policy blocks .ps1 shims (npm, claude). To allow them for your user: Set-ExecutionPolicy -Scope CurrentUser RemoteSigned';
  Result := Result + #13#10 + 'In cmd (Command Prompt) isesh, imessenger, npm and claude work as-is.';
end;

procedure EpApply;
var
  RC: Integer;
begin
  EpEnsure;
  if not WizardIsTaskSelected('execpolicy') then
  begin
    Log('[execpolicy] task not selected — policy not changed');
    exit;
  end;
  if EpCode = 10 then
  begin
    RC := RunPs(PsExe, EP_SET);
    Log(Format('[execpolicy] WindowsPowerShell set CurrentUser RemoteSigned: rc=%d', [RC]));
    if RC = 0 then EpCode := 0;
  end;
  if EpPwshCode = 10 then
  begin
    RC := RunPs(PwshExe, EP_SET);
    Log(Format('[execpolicy] pwsh set CurrentUser RemoteSigned: rc=%d', [RC]));
    if RC = 0 then EpPwshCode := 0;
  end;
end;

procedure CurPageChanged(CurPageID: Integer);
var
  G: string;
begin
  if CurPageID = wpFinished then
  begin
    G := EpGuidance;
    if G <> '' then
      WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 + G;
  end;
end;

{ Case-insensitive substring test for a ';'-delimited path entry }
function PathContains(const PathList, Entry: string): Boolean;
begin
  Result := Pos(';' + Uppercase(Entry) + ';', ';' + Uppercase(PathList) + ';') > 0;
end;

{ Append Entry to a REG_EXPAND_SZ Path value under the given root/subkey if absent }
procedure AddToPath(RootKey: Integer; const SubKey, Entry: string);
var
  Cur: string;
begin
  if not RegQueryStringValue(RootKey, SubKey, 'Path', Cur) then
    Cur := '';
  if PathContains(Cur, Entry) then
    exit;
  if (Cur <> '') and (Cur[Length(Cur)] <> ';') then
    Cur := Cur + ';';
  Cur := Cur + Entry;
  RegWriteExpandStringValue(RootKey, SubKey, 'Path', Cur);
end;

{ Remove Entry from a ';'-delimited Path value }
procedure RemoveFromPath(RootKey: Integer; const SubKey, Entry: string);
var
  Cur, Rebuilt, Part: string;
  P: Integer;
begin
  if not RegQueryStringValue(RootKey, SubKey, 'Path', Cur) then
    exit;
  Rebuilt := '';
  Cur := Cur + ';';
  repeat
    P := Pos(';', Cur);
    Part := Copy(Cur, 1, P - 1);
    Cur := Copy(Cur, P + 1, Length(Cur));
    if (Part <> '') and (Uppercase(Part) <> Uppercase(Entry)) then
    begin
      if Rebuilt <> '' then Rebuilt := Rebuilt + ';';
      Rebuilt := Rebuilt + Part;
    end;
  until Cur = '';
  RegWriteExpandStringValue(RootKey, SubKey, 'Path', Rebuilt);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    { System PATH: portable node (node.exe, npm.cmd) + our CLI shims }
    AddToPath(HKLM, ENV_HKLM, ExpandConstant('{app}\node'));
    AddToPath(HKLM, ENV_HKLM, ExpandConstant('{app}\bin'));
    { Per-user npm global prefix: writable without admin, standard %APPDATA%\npm }
    RegWriteExpandStringValue(HKCU, ENV_HKCU, 'npm_config_prefix', '%APPDATA%\npm');
    { Per-user PATH: expose npm-installed global CLIs (e.g. the AI the user picks) }
    AddToPath(HKCU, ENV_HKCU, '%APPDATA%\npm');
    { S6: change the execution policy only with explicit consent (task) }
    EpApply;
    if EpGuidance <> '' then
      Log('[execpolicy] guidance: ' + EpGuidance);
  end;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usUninstall then
  begin
    RemoveFromPath(HKLM, ENV_HKLM, ExpandConstant('{app}\node'));
    RemoveFromPath(HKLM, ENV_HKLM, ExpandConstant('{app}\bin'));
    RemoveFromPath(HKCU, ENV_HKCU, '%APPDATA%\npm');
    RegDeleteValue(HKCU, ENV_HKCU, 'npm_config_prefix');
  end;
end;
