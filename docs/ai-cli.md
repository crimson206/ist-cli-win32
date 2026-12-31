# Optional AI CLI install (Claude Code, Codex) — installer 0.7.0

Owner decision 12/31 (`architecture/owner-decisions-pending.md`, "AI CLI 함께 설치"): offer Claude Code and Codex
as Setup tasks, checked by default; install with the bundled Node/npm; skip one that is already installed and
show its version; the user logs in afterwards. When Setup cannot ask (`/VERYSILENT`, the one-line `install.ps1`),
rule **A**: install only on an explicit option. Same rule as S6 (execution policy), `UsePreviousTasks=no` kept.

## Behaviour

| Entry point | Default | Opt in |
|---|---|---|
| Wizard (double-click setup.exe) | both checked on the "Select Additional Tasks" page | uncheck to skip |
| `setup.exe /VERYSILENT` (or `/SILENT`) | **none** | `/MERGETASKS="claude,codex"` or `/TASKS="..."` |
| `install.ps1` (`irm … \| iex`) | **none**, never asks | `-WithAI claude,codex` or `$env:IST_WITH_AI='claude,codex'` |

- Silent rule: a default-checked task counts only when it is named on the command line (`/TASKS=` or
  `/MERGETASKS=`, `!name` deselects). `AiWanted()` in `build/ist-cli.iss`. Log: `[ai] <name>: silent install
  without an explicit /TASKS or /MERGETASKS entry - not installed`.
- `install.ps1` always passes every AI task explicitly: `/MERGETASKS="!execpolicy,claude,!codex"` etc.
- Upgrades: `UsePreviousTasks=no`, so a selection stored by an earlier install (`Inno Setup: Selected Tasks`
  in the uninstall key) is never read back. Note: Inno still *writes* the default-checked names there even for
  a silent run that installed nothing; it has no effect.

## How it installs
`build/ai-cli.cmd` is shipped to `{app}\lib\` (not on PATH) and run per task from `ssPostInstall` through
`ExecAsOriginalUser` (the user who started Setup, like the S6 policy change). A batch file, so the PowerShell
execution policy does not apply.
1. Detect: `where <name>` on that user's PATH plus `%APPDATA%\npm` and `%USERPROFILE%\.local\bin` (the native
   Claude installer location). First `.exe/.cmd/.bat` hit → run `<hit> --version` → **skipped**, exit 10.
2. Install: `{app}\node\npm.cmd install -g --prefix "%APPDATA%\npm" --no-fund --no-audit --fetch-retries=1
   --fetch-timeout=60000 <package>` → check `%APPDATA%\npm\<name>.cmd` → `--version`. Exit 0 installed,
   1 npm failed, 2 npm ok but shim missing.
3. Result line `state;version;path` to `{tmp}\ai-<name>.txt` (read by Setup), full npm output appended to
   `%LOCALAPPDATA%\IST-CLI\ai-install.log`.

The prefix `%APPDATA%\npm` is the one Setup registers (`npm_config_prefix`, user PATH), so the new CLI is on PATH
in a new terminal. Packages: `@anthropic-ai/claude-code` (bin `claude`), `@openai/codex` (bin `codex`).

## Failure never fails Setup
Any non-zero result is a warning: Setup exits 0, the finished page (wizard) / Setup log says
`WARNING: <title> could not be installed (...). Setup itself is complete. Details: <log>. Retry later in a new
terminal: npm i -g <package>`. `install.ps1` prints the same as `WARNING: AI CLI <name>: could not be installed`
and still exits 0.

## After install: login guidance
- Wizard: finished page lists each result and `To log in, open a NEW terminal and run: claude or codex`.
- `install.ps1`: `AI CLI claude: <version> (<path>)` per requested CLI, `AI CLI <name>: already installed (<v>)`
  for one that was present but not requested, and `To log in to the AI CLI, open a NEW terminal and run: …`.
  Without any AI CLI it prints how to opt in.
- Silent exe: Setup log only (`/LOG=`), `[ai] summary: …`.

## Limits
- Elevation: with UAC on the same account (normal case) the "original user" is that account. If an install is
  elevated with a *different* admin account (over-the-shoulder), or started already elevated (install.ps1 uses
  `-Verb RunAs`), npm runs as the elevated account, so the CLI goes to that account's `%APPDATA%\npm`. Same
  limitation class as S6, which is why install.ps1 handles S6 itself; for AI CLIs the spec routes through the
  exe tasks.
- Network: npm needs registry access. Codex downloads a native binary (~4 min on winbox); Claude Code similar.
  The wizard's status line shows "Installing … with npm (this can take a few minutes)".
- Uninstall does not remove the AI CLIs (they live in the user's npm prefix; remove with `npm rm -g <package>`).
- In PowerShell with a Restricted policy the `claude.ps1`/`codex.ps1` shims are blocked (S6 guidance applies);
  cmd works.
