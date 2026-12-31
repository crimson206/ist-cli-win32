# Interactive wizard case IA (installer 0.7.0): runs the real wizard in the logged-on desktop session,
# accepts every page with Enter (= the defaults), and screenshots each page.
# Start it as a scheduled task in the interactive session (see run-wizard.ps1); results in C:\ist-ai-test\IA\.
# Isolated like the suite's "iso" cases: APPDATA=C:\ist-ai-test\IA\appdata, PATH without node/npm dirs.
$ErrorActionPreference='Continue'
$T='C:\ist-ai-test'; $D="$T\IA"
Remove-Item $D -Recurse -Force -EA SilentlyContinue; New-Item -ItemType Directory "$D\appdata" -Force | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$out="$D\wizard.txt"
function Say($m){ "$(Get-Date -Format HH:mm:ss) $m" | Add-Content $out }
function Shot([string]$name){
  $b=[System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp=New-Object System.Drawing.Bitmap $b.Width,$b.Height; $g=[System.Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.Location,[System.Drawing.Point]::Empty,$b.Size); $bmp.Save("$D\$name.png",[System.Drawing.Imaging.ImageFormat]::Png); $g.Dispose(); $bmp.Dispose()
  Say "shot $name"
}
$env:APPDATA="$D\appdata"
$env:PATH=(($env:PATH -split ';') | Where-Object { $_ -and $_ -notmatch 'nodejs|nvm|\\npm\\?$|IST-CLI' }) -join ';'
Say "iso APPDATA=$env:APPDATA claude=$([bool](Get-Command claude -EA SilentlyContinue)) codex=$([bool](Get-Command codex -EA SilentlyContinue))"
$log="$D\setup.log"
$p=Start-Process "$T\ist-cli-setup.exe" -ArgumentList "/LOG=$log" -PassThru
$ws=New-Object -ComObject WScript.Shell
function Enter([string]$why){ [void]$ws.AppActivate($p.Id); Start-Sleep -Milliseconds 400; $ws.SendKeys('{ENTER}'); Say "Enter ($why)" }
function LogHas([string]$re){ (Test-Path $log) -and (Select-String -Path $log -Pattern $re -Quiet) }
Start-Sleep 12; Shot '1-first-page'
# pages: Select Destination -> Select Additional Tasks -> Ready -> (installing) -> Finished
Enter 'destination: Next'; Start-Sleep 4; Shot '2-tasks-page'
Enter 'tasks: Next (defaults)'; Start-Sleep 4; Shot '3-ready-page'
Enter 'ready: Install'
$t0=Get-Date
while(-not (LogHas '\[ai\] summary|Need to restart Windows') -and ((Get-Date)-$t0).TotalMinutes -lt 40){ Start-Sleep 10 }
# ("Installation process succeeded" is logged BEFORE ssPostInstall, where the AI CLIs install)
Start-Sleep 8; Shot '4-finished-page'
Enter 'finished: Finish'
if(-not $p.WaitForExit(60000)){ Say 'setup did not exit'; } else { Say "setup exit=$($p.ExitCode)" }
Say "claude.cmd=$(Test-Path "$D\appdata\npm\claude.cmd") codex.cmd=$(Test-Path "$D\appdata\npm\codex.cmd")"
Say 'DONE'
