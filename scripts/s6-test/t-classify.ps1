# S6 classifier unit cases on winbox. Restores CurrentUser + GPO keys at end.
$ErrorActionPreference='Continue'; $ProgressPreference='SilentlyContinue'
$src = Get-Content C:\ist-s6-test\install.ps1 -Raw
$m = [regex]::Match($src, "(?m)^\`$EpClassify = '(.*)'\r?$"); $cls = $m.Groups[1].Value.Replace("''","'")
$ps = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
function C([string]$envEp) {
  $b64=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cls))
  if ($envEp) { $env:PSExecutionPolicyPreference=$envEp } else { Remove-Item Env:\PSExecutionPolicyPreference -EA SilentlyContinue }
  $o = & $ps -NoProfile -NonInteractive -EncodedCommand $b64 2>&1 | Out-String; $c=$LASTEXITCODE
  Remove-Item Env:\PSExecutionPolicyPreference -EA SilentlyContinue
  "{0} | {1}" -f $c, $o.Trim()
}
$gp='HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'; $gu='HKCU:\SOFTWARE\Policies\Microsoft\Windows\PowerShell'
function SetCU($v){ Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy $v -Force -EA SilentlyContinue }
$r=@()
SetCU RemoteSigned; $r+="T1 CU=RemoteSigned          expect 0  : " + (C)
SetCU Restricted;   $r+="T2 CU=Restricted            expect 10 : " + (C)
SetCU Undefined;    $r+="T3 all Undefined (Win11)    expect 10 : " + (C)
SetCU Undefined;    $r+="T3b all Undef + Process=Bypass (inherited env) expect 10 : " + (C 'Bypass')
SetCU AllSigned;    $r+="T4 CU=AllSigned             expect 30 : " + (C)
SetCU Unrestricted; $r+="T5 CU=Unrestricted          expect 0  : " + (C)
SetCU Restricted
New-Item $gp -Force | Out-Null; Set-ItemProperty $gp EnableScripts 1 -Type DWord; Set-ItemProperty $gp ExecutionPolicy AllSigned
$r+="T6 GPO Machine=AllSigned,CU=Restricted expect 20 : " + (C)
Set-ItemProperty $gp EnableScripts 0 -Type DWord
$r+="T7 GPO Machine EnableScripts=0 expect 20 : " + (C)
Set-ItemProperty $gp EnableScripts 1 -Type DWord; Set-ItemProperty $gp ExecutionPolicy RemoteSigned
$r+="T8 GPO Machine=RemoteSigned,CU=Restricted expect 0 : " + (C)
Remove-Item $gp -Recurse -Force
New-Item $gu -Force | Out-Null; Set-ItemProperty $gu EnableScripts 1 -Type DWord; Set-ItemProperty $gu ExecutionPolicy Restricted
$r+="T9 GPO User=Restricted expect 20 : " + (C)
Remove-Item $gu -Recurse -Force
SetCU RemoteSigned
$r+="RESTORED: " + ((Get-ExecutionPolicy -List | % { "$($_.Scope)=$($_.ExecutionPolicy)" }) -join ' ')
$r+="GPO keys present after: HKLM=" + (Test-Path $gp) + " HKCU=" + (Test-Path $gu)
$r | Tee-Object C:\ist-s6-test\t-classify.result.txt
