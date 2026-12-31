# Start wizard.ps1 in the logged-on user's desktop session (scheduled task, interactive, elevated) and wait.
$ErrorActionPreference='Continue'
$a=New-ScheduledTaskAction -Execute 'powershell.exe' -Argument '-NoProfile -ExecutionPolicy Bypass -File C:\ist-ai-test\wizard.ps1'
$pr=New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Highest
Register-ScheduledTask -TaskName ist-ai-wizard -Action $a -Principal $pr -Force | Out-Null
Start-ScheduledTask ist-ai-wizard
$t0=Get-Date
while(((Get-Date)-$t0).TotalMinutes -lt 45){
  Start-Sleep 15
  if((Test-Path C:\ist-ai-test\IA\wizard.txt) -and (Select-String C:\ist-ai-test\IA\wizard.txt -Pattern 'DONE' -Quiet)){ break }
}
Get-Content C:\ist-ai-test\IA\wizard.txt
Unregister-ScheduledTask -TaskName ist-ai-wizard -Confirm:$false
'--- [ai] lines'; Select-String C:\ist-ai-test\IA\setup.log -Pattern '\[ai\]|\[execpolicy\]' | % { $_.Line -replace '^\S+ \S+\s+','' }
