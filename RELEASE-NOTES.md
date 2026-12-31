# IST CLI v0.6.3 (win32)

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

**What's new in installer 0.6.3** (bundled stack unchanged: 0.5.0)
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
- `ist-cli-setup.exe.sha256` (checksum) — `1f31c91ec99b99d660f84fe4c91d15a986653bdbe99dacda05796125d7dc809c`
- `install.ps1` (one-line bootstrap)

**Note:** the installer is not code-signed yet — SmartScreen may warn (*More info → Run anyway*).
Requires Windows 10/11 x64 + admin. Bring your own AI CLI (e.g. `npm i -g @anthropic-ai/claude-code`).

**Known issue:** the installer adds its `bin` and `node` folders to the *system* PATH, which Windows searches before
the user PATH. If you already have `isesh` installed with npm (`%APPDATA%\npm`), the bundled `isesh` (0.5.0) takes
precedence in new terminals. Call your npm copy by its full path, or uninstall IST CLI, until this is fixed.
