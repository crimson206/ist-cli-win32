<#
.SYNOPSIS
  IST CLI - one-line Windows installer bootstrap.
  Downloads the signed-off release setup.exe from the canonical GitLab Release, verifies its
  SHA-256, installs it silently, and confirms `isesh` is on PATH.

.EXAMPLE
  irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex

.EXAMPLE
  # Non-interactive, explicitly allow PowerShell scripts for the current user (RemoteSigned):
  $env:IST_SET_EXECUTION_POLICY = '1'; irm <url>/install.ps1 | iex
  # or, passing parameters:
  & ([scriptblock]::Create((irm <url>/install.ps1))) -SetExecutionPolicy

.EXAMPLE
  # Also install AI CLIs (Claude Code / Codex) with the bundled npm - only when asked for explicitly:
  & ([scriptblock]::Create((irm <url>/install.ps1))) -WithAI claude,codex
  # or, through irm | iex:
  $env:IST_WITH_AI = 'claude,codex'; irm <url>/install.ps1 | iex

.NOTES
  Unsigned installer (initial release): Windows SmartScreen may warn. This script downloads over
  HTTPS and verifies the SHA-256 before running, then Unblock-File's the payload to avoid the
  mark-of-the-web prompt. Idempotent - safe to re-run (the installer upgrades in place).

  PowerShell execution policy (capability-matrix S6): when the persistent policy is Restricted,
  PowerShell blocks `.ps1` shims (npm.ps1, claude.ps1). This script asks for consent ([y/N],
  default No) in an interactive console and, only on yes, runs
  `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` as the current (non-elevated) user.
  Non-interactive runs never ask and never change it unless -SetExecutionPolicy /
  IST_SET_EXECUTION_POLICY=1 is given. A Group-Policy-enforced policy is never changed.
  See docs/execution-policy.md.

  AI CLI (owner 12/31): this script never asks and installs nothing by default (non-interactive,
  same rule as S6). -WithAI claude,codex (or IST_WITH_AI=claude,codex) passes the setup.exe tasks
  /MERGETASKS="claude,codex"; the exe installs each with the bundled npm into %APPDATA%\npm as the
  current user, skips one that is already on PATH, and never fails the install because of it.
  Log: %LOCALAPPDATA%\IST-CLI\ai-install.log
#>
[CmdletBinding()]
param(
  # Release tag to install, or 'latest'.
  [string] $Version = 'latest',
  # Canonical GitLab project releases base (owner may override to the GitHub mirror).
  [string] $ReleasesBase = 'https://gitlab.com/microwiseai/ist-cli-win32/-/releases',
  [string] $SetupName = 'ist-cli-setup.exe',
  # Install from a local setup.exe instead of downloading (requires "<SetupPath>.sha256" next to it).
  [string] $SetupPath,
  # Explicit consent: set CurrentUser execution policy to RemoteSigned without asking.
  [switch] $SetExecutionPolicy,
  # Explicit refusal: never ask, never change the execution policy (guidance only).
  [switch] $NoExecutionPolicy,
  # Explicit opt-in: also install these AI CLIs (claude, codex). Default: none.
  [string[]] $WithAI
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Info($m) { Write-Host "[ist-cli] $m" -ForegroundColor Cyan }
function Ok($m)   { Write-Host "[ist-cli] $m" -ForegroundColor Green }
function Warn($m) { Write-Host "[ist-cli] WARNING: $m" -ForegroundColor Yellow }
function Fail($m) { Write-Host "[ist-cli] ERROR: $m" -ForegroundColor Red; exit 1 }

if ([Environment]::OSVersion.Platform -ne 'Win32NT') { Fail 'Windows only.' }

# ============================================================================
# Execution policy (S6). The two command strings below are the SSOT and are kept
# byte-identical to build/ist-cli.iss (EP_CLASSIFY / EP_SET) - scripts/check-execpolicy-sync.sh.
# Both use single quotes only, so the literal text is valid in PowerShell AND Inno Pascal.
#
# EP_CLASSIFY prints "<source>=<policy>" and exits:
#   0  scripts allowed (RemoteSigned/Unrestricted/Bypass) - nothing to do
#   10 Restricted (not by Group Policy)           - may change with consent
#   20 Restricted/AllSigned enforced by Group Policy (MachinePolicy/UserPolicy) - guidance only
#   30 AllSigned set explicitly (CurrentUser/LocalMachine) - deliberate, guidance only
# EP_SET records the previous CurrentUser value in HKCU\Software\IST-CLI
#   (ExecPolicyBefore = Windows PowerShell, ExecPolicyBeforePwsh = PowerShell 7) and sets RemoteSigned.
# ============================================================================
$EpClassify = '$l=@{};Get-ExecutionPolicy -List|ForEach-Object{$l[[string]$_.Scope]=[string]$_.ExecutionPolicy};$e=$null;$src=$null;foreach($s in ''MachinePolicy'',''UserPolicy'',''CurrentUser'',''LocalMachine''){if($l[$s] -and $l[$s] -ne ''Undefined''){$e=$l[$s];$src=$s;break}};if(-not $e){$src=''Default'';if($l[''Process''] -eq ''Undefined''){$e=[string](Get-ExecutionPolicy)}elseif($PSVersionTable.PSEdition -eq ''Core''){$e=''RemoteSigned''}elseif((Get-CimInstance Win32_OperatingSystem).ProductType -eq 1){$e=''Restricted''}else{$e=''RemoteSigned''}};Write-Output ($src+''=''+$e);if(@(''RemoteSigned'',''Unrestricted'',''Bypass'') -contains $e){exit 0};if(@(''MachinePolicy'',''UserPolicy'') -contains $src){exit 20};if($e -eq ''AllSigned''){exit 30};exit 10'
$EpSet = '$k=''HKCU:\Software\IST-CLI'';if(-not(Test-Path $k)){New-Item -Path $k|Out-Null};$n=''ExecPolicyBefore'';if($PSVersionTable.PSEdition -eq ''Core''){$n=''ExecPolicyBeforePwsh''};Set-ItemProperty -Path $k -Name $n -Value ([string](Get-ExecutionPolicy -Scope CurrentUser));Set-ItemProperty -Path $k -Name ($n+''At'') -Value ((Get-Date).ToString(''o''));try{Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction Stop}catch{};if([string](Get-ExecutionPolicy -Scope CurrentUser) -eq ''RemoteSigned''){exit 0};exit 1'

function Get-PsHosts {
  # Windows PowerShell 5.1 always; PowerShell 7 if present.
  $h = @()
  $wps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  if (Test-Path $wps) { $h += [pscustomobject]@{ Name = 'Windows PowerShell'; Exe = $wps } }
  $pwsh = Get-Command pwsh.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if (-not $pwsh) {
    $p7 = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
    if (Test-Path $p7) { $pwsh = [pscustomobject]@{ Source = $p7 } }
  }
  if ($pwsh) { $h += [pscustomobject]@{ Name = 'PowerShell 7'; Exe = $pwsh.Source } }
  return $h
}

function Invoke-PsChild([string] $Exe, [string] $Command) {
  # Run in a fresh child WITHOUT an inherited Process-scope policy, so we see the persistent one.
  $b64 = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Command))
  $saved = $env:PSExecutionPolicyPreference
  $ErrorActionPreference = 'Continue'   # child stderr must not become a terminating error
  try {
    Remove-Item Env:\PSExecutionPolicyPreference -ErrorAction SilentlyContinue
    $out = & $Exe -NoProfile -NonInteractive -EncodedCommand $b64 2>&1 | Out-String
    $code = $LASTEXITCODE
  } finally {
    if ($null -ne $saved) { $env:PSExecutionPolicyPreference = $saved }
  }
  [pscustomobject]@{ Code = $code; Out = $out.Trim() }
}

function Get-ExecPolicyState {
  foreach ($h in Get-PsHosts) {
    $r = Invoke-PsChild $h.Exe $EpClassify
    [pscustomobject]@{ Name = $h.Name; Exe = $h.Exe; Code = $r.Code; Detail = $r.Out }
  }
}

function Test-Interactive {
  if ($env:IST_NONINTERACTIVE -eq '1') { return $false }
  # NOTE: [Environment]::UserInteractive is not used - it is False in an sshd session even with a TTY.
  if ([Environment]::GetCommandLineArgs() | Where-Object { $_ -match '^-noni' }) { return $false }
  if ($Host.Name -ne 'ConsoleHost') { return $false }
  try { if ([Console]::IsInputRedirected) { return $false } } catch { return $false }
  return $true
}

function Show-ExecPolicyGuidance($states) {
  foreach ($s in $states) {
    switch ($s.Code) {
      10 { Warn "$($s.Name) execution policy is Restricted ($($s.Detail)): PowerShell blocks .ps1 shims such as npm.ps1 and claude.ps1." }
      20 { Warn "$($s.Name) execution policy is enforced by Group Policy ($($s.Detail)). Not changed - ask your administrator." }
      30 { Warn "$($s.Name) execution policy is AllSigned ($($s.Detail)): unsigned .ps1 shims (npm, claude) are blocked. Left as is (explicit setting)." }
    }
  }
  if ($states | Where-Object { $_.Code -eq 10 -or $_.Code -eq 30 }) {
    Info 'To allow them for your user only:  Set-ExecutionPolicy -Scope CurrentUser RemoteSigned'
  }
  Info 'In cmd (Command Prompt) isesh, imessenger, npm and claude work as-is, with no change needed.'
  Info 'In PowerShell you can also call the .cmd directly, e.g.  npm.cmd i -g @anthropic-ai/claude-code  /  claude.cmd'
}

# --- execution policy: decide BEFORE the UAC step, apply AFTER a successful install ---
$epStates = @(Get-ExecPolicyState)
$epTargets = @($epStates | Where-Object { $_.Code -eq 10 })
$epConsent = $false
$epEnv = $env:IST_SET_EXECUTION_POLICY
if ($epTargets.Count -gt 0) {
  if ($NoExecutionPolicy -or $epEnv -eq '0') {
    $epConsent = $false
  } elseif ($SetExecutionPolicy -or $epEnv -eq '1') {
    $epConsent = $true
    Info 'execution policy: explicit option given - will set CurrentUser RemoteSigned after install.'
  } elseif (Test-Interactive) {
    Show-ExecPolicyGuidance $epTargets
    Write-Host ''
    Write-Host '[ist-cli] Allow PowerShell scripts for your user now?' -ForegroundColor Cyan
    Write-Host '          This runs: Set-ExecutionPolicy -Scope CurrentUser RemoteSigned' -ForegroundColor Cyan
    Write-Host '          (local scripts run; downloaded scripts must be signed. Only your user is affected.)' -ForegroundColor Cyan
    $ans = Read-Host '[ist-cli] Change execution policy? [y/N]'
    $epConsent = ($ans -match '^\s*(y|yes)\s*$')
    if (-not $epConsent) { Info 'execution policy: not changed (default No).' }
  } else {
    Info 'execution policy: non-interactive - not changed (use -SetExecutionPolicy or IST_SET_EXECUTION_POLICY=1 to opt in).'
  }
}

# --- AI CLI (opt-in only): -WithAI / IST_WITH_AI -> setup.exe tasks ---
$AiKnown = [ordered]@{ claude = '@anthropic-ai/claude-code'; codex = '@openai/codex' }
$aiReq = @()
$aiRaw = @($WithAI)
if (-not $WithAI -and $env:IST_WITH_AI) { $aiRaw = @($env:IST_WITH_AI) }
foreach ($a in ($aiRaw -join ',') -split '[,\s]+') {
  $n = $a.Trim().ToLower()
  if (-not $n) { continue }
  if ($AiKnown.Contains($n)) { if ($aiReq -notcontains $n) { $aiReq += $n } }
  else { Warn "-WithAI: unknown AI CLI '$a' ignored (known: $($AiKnown.Keys -join ', '))." }
}
$tasks = @('!execpolicy')
foreach ($n in $AiKnown.Keys) { if ($aiReq -contains $n) { $tasks += $n } else { $tasks += "!$n" } }
if ($aiReq.Count -gt 0) { Info "AI CLI: will install if missing: $($aiReq -join ', ')" }

$tmp = Join-Path $env:TEMP ("ist-cli-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
$setup = Join-Path $tmp $SetupName
$shaFile = "$setup.sha256"

try {
  if ($SetupPath) {
    Info "using local $SetupPath"
    Copy-Item -LiteralPath $SetupPath -Destination $setup
    Copy-Item -LiteralPath "$SetupPath.sha256" -Destination $shaFile
  } else {
    # --- resolve asset URLs (GitLab Release permalink) ---
    if ($Version -eq 'latest') { $dl = "$ReleasesBase/permalink/latest/downloads" }
    else { $dl = "$ReleasesBase/$Version/downloads" }
    Info "downloading $SetupName ($Version) from canonical GitLab Release..."
    Invoke-WebRequest -Uri "$dl/$SetupName" -OutFile $setup -UseBasicParsing
    Invoke-WebRequest -Uri "$dl/$SetupName.sha256" -OutFile $shaFile -UseBasicParsing
  }

  # --- SHA-256 verify ---
  $expected = ((Get-Content $shaFile -Raw) -split '\s+')[0].Trim().ToLower()
  if (-not $expected) { Fail 'could not read expected SHA-256.' }
  $actual = (Get-FileHash $setup -Algorithm SHA256).Hash.ToLower()
  if ($actual -ne $expected) { Fail "SHA-256 mismatch`n  expected $expected`n  actual   $actual" }
  Ok "SHA-256 verified ($actual)"

  # remove mark-of-the-web so SmartScreen won't block the (as-yet unsigned) installer
  Unblock-File -Path $setup -ErrorAction SilentlyContinue

  # --- silent install (needs admin; the installer itself is PrivilegesRequired=admin) ---
  # The exe's own execution-policy task is explicitly DESELECTED: the policy is handled here, as
  # the non-elevated user, so HKCU is the right account. "!execpolicy" also overrides a task that
  # an older exe (<= 0.6.2, UsePreviousTasks=yes) remembered from an earlier consented install.
  # AI CLI tasks are named explicitly either way: "claude" when requested, "!claude" otherwise.
  Info 'installing (silent)...  a UAC prompt may appear'
  $p = Start-Process -FilePath $setup `
        -ArgumentList '/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',('/MERGETASKS="' + ($tasks -join ',') + '"') `
        -Verb RunAs -Wait -PassThru
  if ($p.ExitCode -ne 0) { Fail "installer exited with code $($p.ExitCode)." }

  # --- verify install (fresh PATH from registry; this shell's PATH is stale) ---
  $machinePath = [Environment]::GetEnvironmentVariable('Path','Machine')
  $userPath    = [Environment]::GetEnvironmentVariable('Path','User')
  $env:Path = "$machinePath;$userPath"
  $isesh = Get-Command isesh -ErrorAction SilentlyContinue
  if (-not $isesh) { Fail 'installed, but ''isesh'' not found on PATH - open a NEW terminal and retry `isesh --version`.' }
  $ver = (& isesh --version) 2>$null
  Ok "installed. isesh $ver  ($($isesh.Source))"

  # --- execution policy: apply (consented) + final state ---
  if ($epConsent) {
    foreach ($t in $epTargets) {
      $r = Invoke-PsChild $t.Exe $EpSet
      if ($r.Code -eq 0) { Ok "$($t.Name): execution policy set to RemoteSigned (CurrentUser). Previous value saved in HKCU\Software\IST-CLI." }
      else { Warn "$($t.Name): could not set the execution policy. $($r.Out)" }
    }
    $epStates = @(Get-ExecPolicyState)
  }
  $epLeft = @($epStates | Where-Object { $_.Code -ne 0 })
  if ($epLeft.Count -gt 0) { Show-ExecPolicyGuidance $epLeft }

  # --- AI CLI: report what is on PATH now (the exe installed / skipped the requested ones) ---
  $aiLog = Join-Path $env:LOCALAPPDATA 'IST-CLI\ai-install.log'
  $aiReady = @()
  foreach ($n in $AiKnown.Keys) {
    $c = Get-Command "$n.cmd","$n.exe" -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $v = $null
    if ($c) {
      try { $v = & { $ErrorActionPreference = 'Continue'; & $c.Source --version 2>$null | Select-Object -First 1 } } catch {}
      $aiReady += $n
    }
    if ($aiReq -contains $n) {
      if ($c) { Ok "AI CLI ${n}: $v  ($($c.Source))" }
      else { Warn "AI CLI ${n}: could not be installed (IST CLI itself is installed). Details: $aiLog  - retry in a new terminal: npm i -g $($AiKnown[$n])" }
    } elseif ($c) {
      Info "AI CLI ${n}: already installed ($v)"
    }
  }

  Info 'open a NEW terminal, then: isesh --help   /   imessenger --help'
  if ($aiReady.Count -gt 0) {
    Info "To log in to the AI CLI, open a NEW terminal and run: $($aiReady -join ' or ')  (sign-in starts on first run)"
  } else {
    Info 'AI CLI is not bundled - add one with -WithAI claude,codex (or IST_WITH_AI=claude,codex), or: npm i -g @anthropic-ai/claude-code'
  }
}
catch {
  Fail $_.Exception.Message
}
finally {
  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
}
