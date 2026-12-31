# Run the PUBLIC one-liner on winbox (non-interactive) and report what it installed.
# Run via: scripts/winbox-ssh.sh '& ([scriptblock]::Create((Get-Content C:\ist-s6-test\oneliner-winbox.ps1 -Raw)))'
$ErrorActionPreference='Continue'; $ProgressPreference='SilentlyContinue'
$uk='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{5F3B6D2A-9C41-4E77-AE21-IST-CLI-WIN32}}_is1'
"before: installed=$((Get-ItemProperty $uk -EA SilentlyContinue).DisplayVersion) CU=$(Get-ExecutionPolicy -Scope CurrentUser)"
$url='https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1'
$cmd="irm $url | iex"
$b64=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
$o = & powershell.exe -NoProfile -EncodedCommand $b64 2>&1 | Out-String
($o -split "`r?`n" | ? { $_ -match 'ist-cli\]' }) | % { "  | $_" }
"after: installed=$((Get-ItemProperty $uk -EA SilentlyContinue).DisplayVersion) CU=$(Get-ExecutionPolicy -Scope CurrentUser)"
"exe on disk: $((Get-Item "$env:ProgramFiles\IST-CLI\unins000.exe" -EA SilentlyContinue).LastWriteTime)"
