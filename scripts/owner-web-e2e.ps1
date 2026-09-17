# owner-web-e2e.ps1 — run INSIDE the web VSCode integrated terminal to prove the owner's real
# one-liner path: measure admin/integrity, run the published canonical one-liner, then smoke isesh.
# Writes structured results to C:\Users\Public\owner_web.txt (SSH-readable; canvas terminal isn't).
$OUT = 'C:\Users\Public\owner_web.txt'
Remove-Item $OUT -Force -ErrorAction SilentlyContinue
function L($m){ $m | Out-File -FilePath $OUT -Append -Encoding utf8 }

L ("whoami=" + (whoami))
$adm = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
L ("IsAdmin=" + $adm)
L ("integrity=" + (whoami /groups | Select-String 'Mandatory Label' | ForEach-Object { $_.ToString().Trim() }))

L '=== ONE-LINER (irm canonical | iex) ==='
try {
  irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex
  L 'ONELINER_RETURNED_OK'
} catch {
  L ('ONELINER_ERR ' + $_.Exception.Message)
}

# fresh PATH from registry (this shell's PATH is stale after install)
$env:Path = [Environment]::GetEnvironmentVariable('Path','Machine') + ';' + [Environment]::GetEnvironmentVariable('Path','User')
L ('where_isesh=' + (((where.exe isesh 2>$null) | Select-Object -First 1)))
L ('isesh_version=' + ((& isesh --version 2>&1) | Out-String).Trim())

L '=== SMOKE ==='
& isesh delete demo --all 2>$null | Out-Null
L ('start=' + (((& isesh start demo -d --cli claude --workspace C:\ist-test 2>&1) | Select-Object -First 5) -join ' | '))
L ('state=' + ((& isesh state set k hi --scope profile -p d 2>&1) | Out-String).Trim())
L ('prompt=' + ((& isesh prompt list 2>&1) | Out-String).Trim())
& isesh kill demo 2>$null | Out-Null
& isesh delete demo --all 2>$null | Out-Null

L '=== DONE_OWNER_WEB ==='
