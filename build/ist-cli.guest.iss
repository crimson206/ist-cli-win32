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
#define MyAppVersion "0.6.1"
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
OutputDir=C:\ist-build
OutputBaseFilename=ist-cli-setup
Compression=lzma2/max
SolidCompression=yes
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
ChangesEnvironment=yes
WizardStyle=modern
UninstallDisplayName={#MyAppName}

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
