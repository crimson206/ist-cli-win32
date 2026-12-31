# IST CLI v0.7.0 (win32)

One-line install (PowerShell):
```powershell
irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex
```

Self-contained Windows installer: bundles a portable Node.js runtime + the assembled `@ist` stack
(prebuilt `node-pty` / ConPTY) + `isesh` and `imessenger`. No global Node required. Installs to
`C:\Program Files\IST-CLI` and registers PATH.

**Included**
- `isesh` — session lifecycle (`start`/`list`/`show`/`set`/`rename`/`archive`/`delete`), `state`, `prompt`.
- `imessenger` — session-to-session messaging (`send`/`list`/`cancel`/`discover`/`approve`).
- F2 interactive console attach (`@ist/conpty-attach`).

**Verified stack (0.5.0):** win32 end-to-end validated — `isesh start` spawns the ConPTY supervisor
daemon, cross-session messaging works, and the F2 attach module resolves. (Newer 0.6.x/0.7.x are held
back for two win32 regressions.)

**What's new in installer 0.7.0** (bundled stack unchanged: 0.5.0)
- **Optional AI CLI install: Claude Code and Codex.** Setup can install `@anthropic-ai/claude-code` (`claude`) and
  `@openai/codex` (`codex`) for your user with the bundled npm (into `%APPDATA%\npm`).
  - Wizard: both are checked by default on the *Select Additional Tasks* page.
  - One-liner and silent installs install them **only when asked**: `-WithAI claude,codex`
    (or `$env:IST_WITH_AI='claude,codex'` for `irm | iex`); `ist-cli-setup.exe /VERYSILENT /MERGETASKS="claude,codex"`.
  - Already installed (found on PATH): skipped, version shown.
  - Afterwards, log in yourself: open a new terminal and run `claude` or `codex`.
  - A failed AI CLI install (e.g. no network) only warns; IST CLI is still installed. Log:
    `%LOCALAPPDATA%\IST-CLI\ai-install.log`. Uninstalling IST CLI leaves the AI CLIs in place.
  - A later upgrade never re-applies an earlier selection.
- The wizard's finished page now shows its notes in full (execution-policy guidance and AI CLI results were cut off).

**Installer 0.6.3** (previous release)
- **PowerShell execution policy (Restricted):** PowerShell blocks `.ps1` shims such as `npm.ps1` / `claude.ps1`
  when the policy is Restricted. The installer can allow them for your user only
  (`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`), and **only with your consent**:
  - one-liner: asks `[y/N]` (default No) in an interactive console. Non-interactive runs never change it unless
    you opt in: `$env:IST_SET_EXECUTION_POLICY='1'` (or `-SetExecutionPolicy`). Opt out: `-NoExecutionPolicy`.
  - `ist-cli-setup.exe`: an unchecked task in the wizard. Silent: `/VERYSILENT /MERGETASKS="execpolicy"`.
  - A policy enforced by Group Policy, or set to AllSigned, is never changed (guidance only).
  - The previous value is saved in `HKCU\Software\IST-CLI\ExecPolicyBefore`. Uninstall does not revert it.
  - In cmd, `isesh`, `imessenger`, `npm` and `claude` work without any change.
- **Consent is per run:** a later (silent) upgrade never re-applies a choice from an earlier install.

**Assets** — verify before running:
- `ist-cli-setup.exe` (installer)
- `ist-cli-setup.exe.sha256` (checksum) — `f5017991a31ea8e9e63a144d9e83906f8b9205d7828ee245d684396c522858a5`
- `install.ps1` (one-line bootstrap)

**Note:** the installer is not code-signed yet — SmartScreen may warn (*More info → Run anyway*).
Requires Windows 10/11 x64 + admin. Installing an AI CLI needs internet access to the npm registry.

**Known issue:** the installer adds its `bin` and `node` folders to the *system* PATH, which Windows searches before
the user PATH. If you already have `isesh` installed with npm (`%APPDATA%\npm`), the bundled `isesh` (0.5.0) takes
precedence in new terminals. Call your npm copy by its full path, or uninstall IST CLI, until this is fixed.
