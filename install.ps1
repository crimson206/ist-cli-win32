<#
.SYNOPSIS
  IST CLI — one-line Windows installer bootstrap.
  Downloads the signed-off release setup.exe from the canonical GitLab Release, verifies its
  SHA-256, installs it silently, and confirms `isesh` is on PATH.

.EXAMPLE
  irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex

.NOTES
  Unsigned installer (initial release): Windows SmartScreen may warn. This script downloads over
  HTTPS and verifies the SHA-256 before running, then Unblock-File's the payload to avoid the
  mark-of-the-web prompt. Idempotent — safe to re-run (the installer upgrades in place).
#>
[CmdletBinding()]
param(
  # Release tag to install, or 'latest'.
  [string] $Version = 'latest',
  # Canonical GitLab project releases base (owner may override to the GitHub mirror).
  [string] $ReleasesBase = 'https://gitlab.com/microwiseai/ist-cli-win32/-/releases',
  [string] $SetupName = 'ist-cli-setup.exe'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Info($m) { Write-Host "[ist-cli] $m" -ForegroundColor Cyan }
function Ok($m)   { Write-Host "[ist-cli] $m" -ForegroundColor Green }
function Fail($m) { Write-Host "[ist-cli] ERROR: $m" -ForegroundColor Red; exit 1 }

if ([Environment]::OSVersion.Platform -ne 'Win32NT') { Fail 'Windows only.' }

# --- resolve asset URLs (GitLab Release permalink) ---
if ($Version -eq 'latest') {
  $dl = "$ReleasesBase/permalink/latest/downloads"
} else {
  $dl = "$ReleasesBase/$Version/downloads"
}
$setupUrl = "$dl/$SetupName"
$shaUrl   = "$dl/$SetupName.sha256"

$tmp = Join-Path $env:TEMP ("ist-cli-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$setup = Join-Path $tmp $SetupName
$shaFile = "$setup.sha256"

try {
  Info "downloading $SetupName ($Version) from canonical GitLab Release…"
  Invoke-WebRequest -Uri $setupUrl -OutFile $setup -UseBasicParsing
  Invoke-WebRequest -Uri $shaUrl  -OutFile $shaFile -UseBasicParsing

  # --- SHA-256 verify ---
  $expected = ((Get-Content $shaFile -Raw) -split '\s+')[0].Trim().ToLower()
  if (-not $expected) { Fail 'could not read expected SHA-256.' }
  $actual = (Get-FileHash $setup -Algorithm SHA256).Hash.ToLower()
  if ($actual -ne $expected) { Fail "SHA-256 mismatch`n  expected $expected`n  actual   $actual" }
  Ok "SHA-256 verified ($actual)"

  # remove mark-of-the-web so SmartScreen won't block the (as-yet unsigned) installer
  Unblock-File -Path $setup -ErrorAction SilentlyContinue

  # --- silent install (needs admin; the installer itself is PrivilegesRequired=admin) ---
  Info 'installing (silent)…  a UAC prompt may appear'
  $p = Start-Process -FilePath $setup `
        -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART' `
        -Verb RunAs -Wait -PassThru
  if ($p.ExitCode -ne 0) { Fail "installer exited with code $($p.ExitCode)." }

  # --- verify install (fresh PATH from registry; this shell's PATH is stale) ---
  $machinePath = [Environment]::GetEnvironmentVariable('Path','Machine')
  $userPath    = [Environment]::GetEnvironmentVariable('Path','User')
  $env:Path = "$machinePath;$userPath"
  $isesh = Get-Command isesh -ErrorAction SilentlyContinue
  if (-not $isesh) { Fail 'installed, but ''isesh'' not found on PATH — open a NEW terminal and retry `isesh --version`.' }
  $ver = (& isesh --version) 2>$null
  Ok "installed. isesh $ver  ($($isesh.Source))"
  Info 'open a NEW terminal, then: isesh --help   /   imessenger --help'
  Info 'AI CLI is not bundled — install one, e.g.:  npm i -g @anthropic-ai/claude-code'
}
catch {
  Fail $_.Exception.Message
}
finally {
  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
