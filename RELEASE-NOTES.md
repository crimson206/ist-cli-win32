# IST CLI v0.5.0 (win32)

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

**Assets** — verify before running:
- `ist-cli-setup.exe` (installer)
- `ist-cli-setup.exe.sha256` (checksum)
- `install.ps1` (one-line bootstrap)

**Note:** the installer is not code-signed yet — SmartScreen may warn (*More info → Run anyway*).
Requires Windows 10/11 x64 + admin. Bring your own AI CLI (e.g. `npm i -g @anthropic-ai/claude-code`).
