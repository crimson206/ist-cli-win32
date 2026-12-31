; ============================================================================
; IST CLI — self-contained Windows installer (Inno Setup)
; Bundles: portable Node.js (+ npm) + assembled @ist/* node_modules (+ prebuilt
;          node-pty conpty.node) + isesh/imessenger .cmd shims.
; Does NOT bundle any AI CLI. Optional tasks (0.7.0) install Claude Code / Codex with the bundled
; npm into the user's %APPDATA%\npm after the main install (build/ai-cli.cmd); skipped if already
; on PATH; a failure never fails Setup. Registers PATH so npm global CLIs resolve.
;
; Silent install supported:  ist-cli-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART
; Silent installs add an AI CLI only when named explicitly:  /MERGETASKS="claude,codex"
; ============================================================================

#define MyAppName "IST CLI"
#define MyAppVersion "0.7.0"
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
; S6: never re-select a task (execpolicy, claude, codex) remembered from a previous install - consent is per run.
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
; AI CLI (owner 12/31) — checked by default in the WIZARD. Silent installs (/VERYSILENT, install.ps1) install one
; only when it is named in /TASKS or /MERGETASKS (AiWanted below), same rule as execpolicy. Skipped if already on PATH.
Name: "claude"; Description: "Claude Code  (npm i -g @anthropic-ai/claude-code)"; GroupDescription: "AI CLI - installed for your user with the bundled npm, skipped if already installed. You log in yourself afterwards:"
Name: "codex"; Description: "Codex  (npm i -g @openai/codex)"; GroupDescription: "AI CLI - installed for your user with the bundled npm, skipped if already installed. You log in yourself afterwards:"

[Files]
; Portable Node.js (includes npm/npx)
Source: "C:\ist-build\payload\node\*"; DestDir: "{app}\node"; Flags: recursesubdirs createallsubdirs ignoreversion
; Assembled @ist/* node_modules (+ node-pty prebuilt conpty.node)
Source: "C:\ist-build\payload\app\*";  DestDir: "{app}\app";  Flags: recursesubdirs createallsubdirs ignoreversion
; Entry-point shims
Source: "C:\ist-build\payload\bin\*";  DestDir: "{app}\bin";  Flags: recursesubdirs createallsubdirs ignoreversion
; AI CLI install helper (run as the original user; not on PATH)
Source: "C:\ist-build\ai-cli.cmd"; DestDir: "{app}\lib"; Flags: ignoreversion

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
  AiSummary: string;     { AI CLI results for the finished page }
  AiReady: string;       { AI CLIs that are installed now, e.g. "claude" / "claude or codex" }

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
  H: Integer;
begin
  if CurPageID = wpFinished then
  begin
    G := EpGuidance;
    if AiSummary <> '' then
    begin
      if G <> '' then G := G + #13#10#13#10;
      G := G + AiSummary;
    end;
    if G <> '' then
    begin
      WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 + G;
      { the label keeps the height of the default two paragraphs unless re-measured (text was clipped) }
      H := WizardForm.AdjustLabelHeight(WizardForm.FinishedLabel);
    end;
  end;
end;

{ ---------------------------------------------------------------------------
  AI CLI (owner 12/31). Wizard: tasks checked by default. Silent: only when named in /TASKS or
  /MERGETASKS on the command line, so a default-checked task never installs unattended.
  --------------------------------------------------------------------------- }
function CmdLineNamesTask(const Name: string): Boolean;
var
  I, P: Integer;
  A, L, Item: string;
begin
  Result := False;
  for I := 1 to ParamCount do
  begin
    A := ParamStr(I);
    L := '';
    if CompareText(Copy(A, 1, 7), '/TASKS=') = 0 then
      L := Copy(A, 8, Length(A))
    else if CompareText(Copy(A, 1, 12), '/MERGETASKS=') = 0 then
      L := Copy(A, 13, Length(A));
    StringChangeEx(L, '"', '', True);
    while L <> '' do
    begin
      P := Pos(',', L);
      if P = 0 then P := Length(L) + 1;
      Item := Trim(Copy(L, 1, P - 1));
      L := Copy(L, P + 1, Length(L));
      if (Item <> '') and (Item[1] = '*') then
        Item := Copy(Item, 2, Length(Item));
      if CompareText(Item, Name) = 0 then
        Result := True
      else if CompareText(Item, '!' + Name) = 0 then
        Result := False;
    end;
  end;
end;

function AiWanted(const Name: string): Boolean;
begin
  Result := WizardIsTaskSelected(Name);
  if not Result then
    Log(Format('[ai] %s: task not selected - not installed', [Name]))
  else if WizardSilent and not CmdLineNamesTask(Name) then
  begin
    Log(Format('[ai] %s: silent install without an explicit /TASKS or /MERGETASKS entry - not installed', [Name]));
    Result := False;
  end;
end;

function NextField(var L: string): string;
var
  P: Integer;
begin
  P := Pos(';', L);
  if P = 0 then
  begin
    Result := L;
    L := '';
  end else begin
    Result := Copy(L, 1, P - 1);
    L := Copy(L, P + 1, Length(L));
  end;
end;

procedure AiAddSummary(const Line: string);
begin
  if AiSummary <> '' then AiSummary := AiSummary + #13#10;
  AiSummary := AiSummary + Line;
end;

procedure AiInstall(const Name, Title, Pkg: string);
var
  RC: Integer;
  LogPath, ResPath, Line, State, Ver, Where: string;
  S: AnsiString;
begin
  if not AiWanted(Name) then
    exit;
  LogPath := ExpandConstant('{localappdata}\IST-CLI\ai-install.log');
  ResPath := ExpandConstant('{tmp}\ai-' + Name + '.txt');
  DeleteFile(ResPath);
  WizardForm.StatusLabel.Caption := 'Installing ' + Title + ' with npm (this can take a few minutes)...';
  Log(Format('[ai] %s: running ai-cli.cmd (%s), log %s', [Name, Pkg, LogPath]));
  if not ExecAsOriginalUser(ExpandConstant('{cmd}'),
      '/d /c ""' + ExpandConstant('{app}\lib\ai-cli.cmd') + '" ' + Name + ' ' + Pkg + ' "' +
      ExpandConstant('{app}\node') + '" "' + LogPath + '" "' + ResPath + '""',
      '', SW_HIDE, ewWaitUntilTerminated, RC) then
    RC := -1;
  Line := '';
  if LoadStringFromFile(ResPath, S) then
    Line := Trim(String(S));
  Log(Format('[ai] %s: rc=%d result=%s', [Name, RC, Line]));
  State := NextField(Line);
  Ver := NextField(Line);
  Where := Trim(Line);
  if Where <> '' then
    Log(Format('[ai] %s: %s %s at %s', [Name, State, Ver, Where]));
  if (RC = 0) or (RC = 10) then
  begin
    if RC = 0 then
      AiAddSummary(Format('%s installed: %s', [Title, Ver]))
    else
      AiAddSummary(Format('%s is already installed: %s (skipped)', [Title, Ver]));
    if AiReady <> '' then AiReady := AiReady + ' or ';
    AiReady := AiReady + Name;
  end else begin
    if Ver = '' then Ver := Format('exit code %d', [RC]);
    AiAddSummary(Format('WARNING: %s could not be installed (%s). Setup itself is complete. ' +
      'Details: %s. Retry later in a new terminal: npm i -g %s', [Title, Ver, LogPath, Pkg]));
    Log(Format('[ai] %s: WARNING install failed - setup continues', [Name]));
  end;
end;

procedure AiApply;
begin
  AiInstall('claude', 'Claude Code', '@anthropic-ai/claude-code');
  AiInstall('codex', 'Codex', '@openai/codex');
  if AiReady <> '' then
    AiAddSummary('To log in, open a NEW terminal and run: ' + AiReady + '  (it opens the sign-in on first start).');
  if AiSummary <> '' then
    Log('[ai] summary: ' + AiSummary);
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
    { AI CLI: optional, never fails Setup }
    AiApply;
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
