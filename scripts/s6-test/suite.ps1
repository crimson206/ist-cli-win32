# S6 execution-policy suite (winbox + Surface). Run via loader:
#   & ([scriptblock]::Create((Get-Content C:\ist-s6-test\suite.ps1 -Raw))) -Case <id>
# Files in C:\ist-s6-test: install.ps1 (new), install-old.ps1 (05afb4e), ist-cli-setup.exe (+.sha256, new 0.6.3),
#   ist-cli-setup-0.6.2.exe (+.sha256, old). Every case ends with CU=RemoteSigned, GPO keys removed, record removed.
param([string]$Case)
$ErrorActionPreference='Continue'; $ProgressPreference='SilentlyContinue'
Remove-Item Env:\PSExecutionPolicyPreference -EA SilentlyContinue
$T='C:\ist-s6-test'; $NEW="$T\ist-cli-setup.exe"; $OLD="$T\ist-cli-setup-0.6.2.exe"
$PS1NEW="$T\install.ps1"; $PS1OLD="$T\install-old.ps1"
$gp='HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'; $rk='HKCU:\Software\IST-CLI'
$uk='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{5F3B6D2A-9C41-4E77-AE21-IST-CLI-WIN32}}_is1'
function SetCU($v){ Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy $v -Force -EA SilentlyContinue 2>$null }
function CU { [string](Get-ExecutionPolicy -Scope CurrentUser) }
function RecB { (Get-ItemProperty $rk -EA SilentlyContinue).ExecPolicyBefore }
function RecAt { (Get-ItemProperty $rk -EA SilentlyContinue).ExecPolicyBeforeAt }
function Inst { $p=Get-ItemProperty $uk -EA SilentlyContinue; if($p){"installed=$($p.DisplayVersion) SelectedTasks='$($p.'Inno Setup: Selected Tasks')'"}else{'installed=none'} }
function Gpo($v){ New-Item $gp -Force|Out-Null; Set-ItemProperty $gp EnableScripts 1 -Type DWord; Set-ItemProperty $gp ExecutionPolicy $v }
function Uninst { $un=Get-ChildItem "$env:ProgramFiles\IST-CLI\unins*.exe" -EA SilentlyContinue | Select -First 1; if($un){ $p=Start-Process $un.FullName -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' -Wait -PassThru; Start-Sleep 4; "uninstall rc=$($p.ExitCode)" } }
function RunExe([string]$exe,[string[]]$a){ $p=Start-Process $exe -ArgumentList $a -Wait -PassThru; "exe $(Split-Path $exe -Leaf) $($a -join ' ') rc=$($p.ExitCode)" }
function RunPs1([string]$ps1,[string]$exe,[string]$argstr,[hashtable]$envs){
  foreach($k in $envs.Keys){ Set-Item "env:$k" $envs[$k] }
  $cmd = "& ([scriptblock]::Create((Get-Content $ps1 -Raw))) -SetupPath $exe $argstr"
  $b64=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
  $o = & powershell.exe -NoProfile -EncodedCommand $b64 2>&1 | Out-String
  $rc=$LASTEXITCODE
  foreach($k in $envs.Keys){ Remove-Item "env:$k" -EA SilentlyContinue }
  "$(Split-Path $ps1 -Leaf) + $(Split-Path $exe -Leaf) $argstr $(($envs.Keys|%{"$_=$($envs[$_])"}) -join ' ') rc=$rc"
  ($o -split "`r?`n" | Where-Object { $_ -match 'ist-cli\]' }) | % { "  | $_" }
}
$script:fails=0
function Check([string]$what,[bool]$ok){ if(-not $ok){$script:fails++}; "  {0} {1}" -f ($(if($ok){'ok  '}else{'FAIL'})), $what }
# consented install of $exe, then the user reverts CU to Restricted (record kept) = start of every U case
function Prep([string]$exe){
  Uninst; Remove-Item $rk -Recurse -Force -EA SilentlyContinue; SetCU Restricted
  RunExe $exe @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/MERGETASKS=execpolicy')
  $script:A0=RecAt; Set-Content "$T\a0.txt" $script:A0   # IV-* runs in a separate process
  "  prep: CU=$(CU) before=$(RecB) at=$script:A0 $(Inst)"
  SetCU Restricted; "  prep: user reverted CU=$(CU)"
}
function Unchanged { Check "CU stays Restricted (CU=$(CU))" ((CU) -eq 'Restricted'); Check "record untouched (before=$(RecB) at=$(RecAt))" (((RecB) -eq 'Restricted') -and ((RecAt) -eq $script:A0)) }
function Consented { Check "CU=RemoteSigned (CU=$(CU))" ((CU) -eq 'RemoteSigned'); Check "before=Restricted (before=$(RecB))" ((RecB) -eq 'Restricted') }
function Fresh { Remove-Item $rk -Recurse -Force -EA SilentlyContinue; SetCU Restricted }
$q=@('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART')
"=== $Case  $(Get-Date -Format o)  $env:COMPUTERNAME"
switch($Case){
 # --- plain cases (new exe / new install.ps1), in-place upgrade over whatever is installed ---
 'E1' { Fresh; RunExe $NEW ($q+"/LOG=$T\E1.log"); Check "CU=Restricted ($(CU))" ((CU) -eq 'Restricted'); Check "no record" (-not (RecB)) }
 'E2' { Fresh; RunExe $NEW ($q+'/MERGETASKS=execpolicy'+"/LOG=$T\E2.log"); Consented }
 'E3' { Fresh; Gpo AllSigned; RunExe $NEW ($q+'/MERGETASKS=execpolicy'+"/LOG=$T\E3.log"); Check "CU=Restricted ($(CU))" ((CU) -eq 'Restricted') }
 'E4' { Fresh; RunPs1 $PS1NEW $NEW '' @{}; Check "CU=Restricted ($(CU))" ((CU) -eq 'Restricted'); Check "no record" (-not (RecB)) }
 'E5' { Fresh; RunPs1 $PS1NEW $NEW '' @{IST_SET_EXECUTION_POLICY='1'}; Consented }
 'E6' { Fresh; Gpo AllSigned; RunPs1 $PS1NEW $NEW '-SetExecutionPolicy' @{}; Check "CU=Restricted ($(CU))" ((CU) -eq 'Restricted') }
 'E7' { Fresh; RunPs1 $PS1NEW $NEW '-NoExecutionPolicy' @{IST_SET_EXECUTION_POLICY='1'}; Check "CU=Restricted ($(CU))" ((CU) -eq 'Restricted') }
 'E8' { Fresh; SetCU AllSigned; RunPs1 $PS1NEW $NEW '-SetExecutionPolicy' @{}; Check "CU=AllSigned ($(CU))" ((CU) -eq 'AllSigned') }
 # --- upgrade path: consented install, user reverts to Restricted, then a silent upgrade ---
 'U0a' { Prep $OLD; RunExe $OLD $q; Check "CONTROL (bug reproduces: old exe re-applies) CU=$(CU)" ((CU) -eq 'RemoteSigned') }
 'U0b' { Prep $OLD; RunPs1 $PS1OLD $OLD '' @{}; Check "CONTROL (bug reproduces: old install.ps1+old exe) CU=$(CU)" ((CU) -eq 'RemoteSigned') }
 'U1' { Prep $NEW; RunExe $NEW $q; Unchanged }
 'U2' { Prep $NEW; RunPs1 $PS1NEW $NEW '' @{}; Unchanged }
 'U3' { Prep $NEW; RunPs1 $PS1NEW $NEW '' @{IST_SET_EXECUTION_POLICY='1'}; Consented }
 'U4' { Prep $OLD; RunPs1 $PS1NEW $NEW '' @{}; Unchanged }
 'U5' { Prep $OLD; RunPs1 $PS1NEW $NEW '' @{IST_SET_EXECUTION_POLICY='1'}; Consented }
 'U6' { Prep $OLD; RunPs1 $PS1NEW $OLD '' @{}; Unchanged }
 'U7' { Prep $OLD; RunPs1 $PS1NEW $OLD '' @{IST_SET_EXECUTION_POLICY='1'}; Consented }
 'U8' { Prep $OLD; RunExe $NEW $q; Unchanged }
 # --- interactive: prep only; the [y/N] run is driven separately over ssh -tt, then 'IV-*' verifies ---
 'IP-fresh' { Fresh; "  prep fresh: CU=$(CU) $(Inst)" }
 'IP-old'   { Prep $OLD }
 'IV-y'      { Consented }
 'IV-n'      { Check "CU=Restricted ($(CU))" ((CU) -eq 'Restricted'); Check "no record ($(RecB))" (-not (RecB)) }
 'IV-n-old'  { $script:A0=(Get-Content "$T\a0.txt" -Raw).Trim(); "  prep at (from a0.txt)=$script:A0"; Unchanged }
 'END' { Uninst }
}
if($Case -match '^E[123]$'){ Select-String -Path "$T\$Case.log" -Pattern '\[execpolicy\]' | % { "  log: " + ($_.Line -replace '^\S+ \S+\s+','') } }
if($Case -notmatch '^IP-'){
  Remove-Item $gp -Recurse -Force -EA SilentlyContinue; SetCU RemoteSigned; Remove-Item $rk -Recurse -Force -EA SilentlyContinue
  "  restored: CU=$(CU) GPO=$(Test-Path $gp) record=$(Test-Path $rk) $(Inst)"
  "RESULT $Case $(if($script:fails){'FAIL'}else{'PASS'})"
}
