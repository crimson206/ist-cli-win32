# AI CLI install suite (installer 0.7.0, owner 12/31). Run on the target via:
#   & C:\ist-ai-test\ai-suite.ps1 -Case <id>
# Staged in C:\ist-ai-test: ai-suite.ps1, install.ps1 (new), ist-cli-setup.exe + .sha256 (new 0.7.0),
#   ist-cli-setup-0.6.3.exe + .sha256 (previous release, for the old-exe case).
# Isolation: an "iso" case runs Setup with APPDATA=C:\ist-ai-test\<case>\appdata (so the npm prefix
# %APPDATA%\npm is a fresh folder) and a PATH without any existing node / npm-global dir, so claude and
# codex are "not installed" for it. The user's real npm prefix, PATH and CLIs are not touched.
# A "real" case keeps the real APPDATA/PATH (existing claude => "already installed").
# -PsHost: the PowerShell that runs install.ps1 in P cases (default Windows PowerShell 5.1; e.g. a portable
#   pwsh.exe unzipped to C:\ist-ai-test\pwsh for PowerShell 7).
param([string]$Case,[string]$PsHost='powershell.exe')
$ErrorActionPreference='Continue'; $ProgressPreference='SilentlyContinue'
$T='C:\ist-ai-test'; $NEW="$T\ist-cli-setup.exe"; $OLD="$T\ist-cli-setup-0.6.3.exe"; $PS1="$T\install.ps1"
$uk='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{5F3B6D2A-9C41-4E77-AE21-IST-CLI-WIN32}}_is1'
$AILOG = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'IST-CLI\ai-install.log'
$q=@('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
$script:fails=0
function Check([string]$what,[bool]$ok){ if(-not $ok){$script:fails++}; "  {0} {1}" -f ($(if($ok){'ok  '}else{'FAIL'})), $what }
function Inst { $p=Get-ItemProperty $uk -EA SilentlyContinue; if($p){"installed=$($p.DisplayVersion) SelectedTasks='$($p.'Inno Setup: Selected Tasks')'"}else{'installed=none'} }
function SelTasks { [string](Get-ItemProperty $uk -EA SilentlyContinue).'Inno Setup: Selected Tasks' }
$script:saved=$null
function Iso([string]$name){
  $script:saved=@{ APPDATA=$env:APPDATA; PATH=$env:PATH }
  $d="$T\$name"; Remove-Item $d -Recurse -Force -EA SilentlyContinue; New-Item -ItemType Directory "$d\appdata" -Force | Out-Null
  $env:APPDATA="$d\appdata"
  $env:PATH=(($env:PATH -split ';') | Where-Object { $_ -and $_ -notmatch 'nodejs|nvm|\\npm\\?$|IST-CLI' }) -join ';'
  $script:pfx="$d\appdata\npm"
  "  iso: APPDATA=$env:APPDATA ; claude on PATH=$([bool](Get-Command claude -EA SilentlyContinue)) codex on PATH=$([bool](Get-Command codex -EA SilentlyContinue))"
}
function UnIso { if($script:saved){ $env:APPDATA=$script:saved.APPDATA; $env:PATH=$script:saved.PATH; $script:saved=$null } }
function Has([string]$n){ Test-Path "$script:pfx\$n.cmd" }
function Ver([string]$n){ if(Has $n){ ((& "$script:pfx\$n.cmd" --version 2>$null) | Select-Object -First 1) } }
function LogMark { if(Test-Path $AILOG){ (Get-Item $AILOG).Length } else { 0 } }
function AiLogSince([long]$m){ if(Test-Path $AILOG){ $fs=[IO.File]::Open($AILOG,'Open','Read','ReadWrite'); [void]$fs.Seek($m,'Begin'); $r=(New-Object IO.StreamReader $fs).ReadToEnd(); $fs.Close(); $r } }
function RunExe([string]$exe,[string[]]$a){
  $sw=[Diagnostics.Stopwatch]::StartNew(); $p=Start-Process $exe -ArgumentList $a -Wait -PassThru
  $script:rc=$p.ExitCode; "  exe $(Split-Path $exe -Leaf) $($a -join ' ') rc=$($p.ExitCode) ($([int]$sw.Elapsed.TotalSeconds)s)"
}
function SetupLogAi([string]$f){ if(Test-Path $f){ Select-String -Path $f -Pattern '\[ai\]' | ForEach-Object { '  log| ' + ($_.Line -replace '^\S+ \S+\s+','') } } }
function RunPs1([string]$argstr,[hashtable]$envs){
  foreach($k in $envs.Keys){ Set-Item "env:$k" $envs[$k] }
  $cmd = "Write-Host ('[ist-cli] host: ' + `$PSVersionTable.PSEdition + ' ' + `$PSVersionTable.PSVersion); & ([scriptblock]::Create((Get-Content $PS1 -Raw))) -SetupPath $NEW $argstr"
  $b64=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
  $sw=[Diagnostics.Stopwatch]::StartNew()
  $o = & $PsHost -NoProfile -NonInteractive -EncodedCommand $b64 2>&1 | Out-String
  $script:rc=$LASTEXITCODE
  foreach($k in $envs.Keys){ Remove-Item "env:$k" -EA SilentlyContinue }
  "  [$(Split-Path $PsHost -Leaf)] install.ps1 $argstr $(($envs.Keys|%{"$_=$($envs[$_])"}) -join ' ') rc=$script:rc ($([int]$sw.Elapsed.TotalSeconds)s)"
  $script:out = ($o -split "`r?`n" | Where-Object { $_ -match 'ist-cli\]' })
  $script:out | ForEach-Object { "  | $_" }
}
function OutHas([string]$re){ [bool]($script:out | Where-Object { $_ -match $re }) }
function HostOk { if($PsHost -match 'pwsh'){ Check "ran under PowerShell 7 (Core)" (OutHas 'host: Core 7\.') } else { Check "ran under Windows PowerShell (Desktop)" (OutHas 'host: Desktop 5\.') } }
"=== $Case  $(Get-Date -Format o)  $env:COMPUTERNAME  before: $(Inst)"
$m = LogMark
switch($Case){
 # upgrade from the published 0.6.3 (installed first if absent; it has no AI tasks) with a plain /VERYSILENT
 'S0' { if((Inst) -notmatch 'installed=0\.6\.3'){ RunExe $OLD ($q+'/MERGETASKS="!execpolicy"'); "  prep: $(Inst)" }
        Check "start from 0.6.3 ($(Inst))" ((Inst) -match 'installed=0\.6\.3')
        Iso S0; RunExe $NEW ($q+"/LOG=$T\S0.log"); UnIso; SetupLogAi "$T\S0.log"
        Check "setup rc=0" ($script:rc -eq 0); Check "upgraded to 0.7.0" ((Inst) -match 'installed=0\.7\.0')
        Check "claude not installed" (-not (Has claude)); Check "codex not installed" (-not (Has codex)) }
 # /VERYSILENT without any task option: the default-checked AI tasks must NOT install (A rule)
 'S1' { Iso S1; RunExe $NEW ($q+"/LOG=$T\S1.log"); UnIso; SetupLogAi "$T\S1.log"
        Check "setup rc=0" ($script:rc -eq 0); Check "claude not installed" (-not (Has claude)); Check "codex not installed" (-not (Has codex))
        Check "log: silent without explicit entry (claude, codex)" ((Select-String "$T\S1.log" -Pattern 'silent install without an explicit' | Measure-Object).Count -eq 2) }
 # /VERYSILENT /MERGETASKS="claude,codex": both installed with the bundled npm into %APPDATA%\npm
 'S2' { Iso S2; RunExe $NEW ($q+'/MERGETASKS="claude,codex"'+"/LOG=$T\S2.log"); UnIso; SetupLogAi "$T\S2.log"
        Check "setup rc=0" ($script:rc -eq 0); Check "claude installed: $(Ver claude)" (Has claude); Check "codex installed: $(Ver codex)" (Has codex)
        Check "npm prefix = isolated APPDATA" ((AiLogSince $m) -match [regex]::Escape("prefix=$script:pfx")) }
 # rerun S2 (both now present in that prefix): skipped, version reported
 'S2b' { $script:saved=@{ APPDATA=$env:APPDATA; PATH=$env:PATH }; $env:APPDATA="$T\S2\appdata"; $script:pfx="$T\S2\appdata\npm"
        $env:PATH=(($env:PATH -split ';') | Where-Object { $_ -and $_ -notmatch 'nodejs|nvm|\\npm\\?$|IST-CLI' }) -join ';'
        RunExe $NEW ($q+'/MERGETASKS="claude,codex"'+"/LOG=$T\S2b.log"); UnIso; SetupLogAi "$T\S2b.log"
        Check "setup rc=0" ($script:rc -eq 0)
        Check "claude skipped (rc=10, present)" ((Select-String "$T\S2b.log" -Pattern '\[ai\] claude: rc=10 result=present;' | Measure-Object).Count -eq 1)
        Check "codex skipped (rc=10, present)" ((Select-String "$T\S2b.log" -Pattern '\[ai\] codex: rc=10 result=present;' | Measure-Object).Count -eq 1)
        Check "no npm install in this run" (-not ((AiLogSince $m) -match 'installing:')) }
 # upgrade after S2 (Selected Tasks=claude,codex stored): plain /VERYSILENT must not revive them
 'S3' { $st=SelTasks; Check "stored Selected Tasks before = '$st' (contains claude,codex)" (($st -match 'claude') -and ($st -match 'codex'))
        Iso S3; RunExe $NEW ($q+"/LOG=$T\S3.log"); UnIso; SetupLogAi "$T\S3.log"
        Check "setup rc=0" ($script:rc -eq 0); Check "claude not installed" (-not (Has claude)); Check "codex not installed" (-not (Has codex))
        Check "no npm install in this run" (-not ((AiLogSince $m) -match 'installing:')) }
 # install.ps1 without an option: nothing installed, hint printed
 'P1' { Iso P1; RunPs1 '' @{}; UnIso; HostOk
        Check "rc=0" ($script:rc -eq 0); Check "claude not installed" (-not (Has claude)); Check "codex not installed" (-not (Has codex))
        Check "no AI CLI warning (nothing requested)" (-not (OutHas 'WARNING: AI CLI')); Check "exe got !claude,!codex (Selected Tasks='$(SelTasks)')" ((SelTasks) -notmatch 'claude|codex') }
 # install.ps1 -WithAI claude,codex
 'P2' { Iso P2; RunPs1 '-WithAI claude,codex' @{}; UnIso; HostOk
        Check "rc=0" ($script:rc -eq 0); Check "claude installed: $(Ver claude)" (Has claude); Check "codex installed: $(Ver codex)" (Has codex)
        Check "report: AI CLI claude/codex versions" ((OutHas 'AI CLI claude: \S') -and (OutHas 'AI CLI codex: \S'))
        Check "login guidance printed" (OutHas 'To log in to the AI CLI') }
 # install.ps1 via env (irm | iex form): IST_WITH_AI=codex => codex only
 'P3' { Iso P3; RunPs1 '' @{IST_WITH_AI='codex'}; UnIso
        Check "rc=0" ($script:rc -eq 0); Check "claude NOT installed" (-not (Has claude)); Check "codex installed: $(Ver codex)" (Has codex)
        Check "login guidance names codex" (OutHas 'run: .*codex') }
 # already installed (real env: the user's existing claude) => skipped, version shown, nothing written to the real prefix
 'R1' { $before=@(Get-ChildItem "$env:APPDATA\npm" -Name -EA SilentlyContinue)
        RunPs1 '-WithAI claude' @{}
        $after=@(Get-ChildItem "$env:APPDATA\npm" -Name -EA SilentlyContinue)
        $lg=AiLogSince $m
        Check "rc=0" ($script:rc -eq 0); Check "log: already installed - skipped" ($lg -match 'already installed: .*claude.* - skipped')
        Check "report shows the existing claude version" (OutHas 'AI CLI claude: \d'); Check "no npm install" (-not ($lg -match 'installing:'))
        Check "real npm prefix unchanged ($($before.Count) entries)" ((Compare-Object $before $after | Measure-Object).Count -eq 0) }
 # npm failure (unreachable registry): Setup still succeeds, warning + log
 'F1' { Iso F1; $env:npm_config_registry='http://127.0.0.1:9/'; RunExe $NEW ($q+'/MERGETASKS="codex"'+"/LOG=$T\F1.log"); Remove-Item env:npm_config_registry; UnIso; SetupLogAi "$T\F1.log"
        Check "setup rc=0 despite npm failure" ($script:rc -eq 0); Check "codex not installed" (-not (Has codex))
        Check "log: WARNING install failed - setup continues" ((Select-String "$T\F1.log" -Pattern 'WARNING install failed - setup continues' | Measure-Object).Count -eq 1)
        Check "isesh still installed: $(Inst)" ((Inst) -match 'installed=0.7.0') }
 'F2' { Iso F2; RunPs1 '-WithAI codex' @{npm_config_registry='http://127.0.0.1:9/'}; UnIso
        Check "install.ps1 rc=0 despite npm failure" ($script:rc -eq 0); Check "warning printed" (OutHas 'WARNING: AI CLI codex: could not be installed')
        Check "isesh installed line" (OutHas 'installed\. isesh') }
 # previous release exe (0.6.3, no AI tasks) + new install.ps1 -WithAI: does Inno accept unknown task names? (info)
 'O1' { Iso O1; $sv=$NEW; $NEW=$OLD; RunPs1 '-WithAI codex' @{}; $NEW=$sv; UnIso
        "  info: rc=$script:rc codex installed=$(Has codex) $(Inst)" }
 default { "unknown case $Case"; $script:fails++ }
}
"  after: $(Inst)"
"RESULT $Case fails=$script:fails"
