# IST CLI for Windows — `isesh` + `imessenger` (win32, one-line install)

> **Session orchestration for AI coding agents on Windows.** `isesh` manages agent sessions
> (start/list/rename/state/prompt) over a native **ConPTY** backend; `imessenger` sends messages
> between sessions (manager → worker). Self-contained: bundles a portable Node.js runtime and the
> full `@ist` stack — **no global Node required**. Bring your own AI CLI (Claude Code, etc.).

<!-- SEO: windows cli installer, isesh, imessenger, ist cli, conpty, ai agent session manager,
     claude code windows, terminal multiplexer windows, one line install powershell -->

## Install (one line, PowerShell)

**Canonical (GitLab):**
```powershell
irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex
```

**Mirror (GitHub):**
```powershell
irm https://github.com/crimson206/ist-cli-win32/releases/latest/download/install.ps1 | iex
```

The bootstrap downloads the release `ist-cli-setup.exe`, **verifies its SHA-256**, installs silently
(`/VERYSILENT`, a UAC prompt appears), and puts `isesh` / `imessenger` on your PATH. Then open a
**new terminal**:
```cmd
isesh --version
isesh --help
```

### PowerShell execution policy (Restricted)
Windows PowerShell defaults to **Restricted** on Windows 10/11, which blocks `.ps1` shims such as
`npm.ps1` and `claude.ps1`. In an interactive console the installer asks (default **No**):
```
[ist-cli] Change execution policy? [y/N]
```
**y** runs `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` for your user only. Otherwise
nothing changes, and you can either run that command later or just use **cmd**, where `isesh`,
`imessenger`, `npm` and `claude` work as-is. A policy enforced by Group Policy is never changed.
- Non-interactive opt-in: `$env:IST_SET_EXECUTION_POLICY='1'; irm <install.ps1 url> | iex`
  (or `& ([scriptblock]::Create((irm <url>))) -SetExecutionPolicy`; opt-out: `-NoExecutionPolicy`).
- `setup.exe`: an unchecked task in the wizard; silent installs change it only with
  `/VERYSILENT /MERGETASKS="execpolicy"`.
- The previous value is saved in `HKCU\Software\IST-CLI\ExecPolicyBefore`; uninstall does not revert it.
Details and decision logic: [docs/execution-policy.md](docs/execution-policy.md).

### ⚠️ SmartScreen (unsigned, initial release)
The installer is **not code-signed yet**, so Windows SmartScreen may show
*"Windows protected your PC."* This is expected for a new unsigned publisher. To proceed:
**More info → Run anyway**. (The one-line installer already verifies the SHA-256 over HTTPS and
clears the mark-of-the-web, so running via the script avoids most prompts.)

## What you get
- **`isesh`** — session lifecycle: `start --cli <agent>`, `list`, `show`, `set`, `rename`,
  `archive`, `delete`; `state` (get/set/list/delete); `prompt` templates.
- **`imessenger`** — session-to-session messaging: `send`, `list`, `cancel`, `discover`,
  `approve` / `approve-key`.
- **F2 interactive attach** — attach a real Windows console to a running session (raw/VT input,
  `Ctrl-]` to detach) via the bundled ConPTY attach bridge.
- Bundled **portable Node.js** + the assembled `@ist` stack + prebuilt `node-pty` (ConPTY).

## Requirements
- Windows 10/11 **x64** (win32). Admin rights for install (PATH registration).
- An AI CLI of your choice (not bundled), e.g.:
  ```cmd
  npm i -g @anthropic-ai/claude-code
  ```

## Quick start
```cmd
isesh start demo -d --cli claude --workspace C:\your\project
isesh list
imessenger list
```

## Manual install (no one-liner)
Download `ist-cli-setup.exe` from the [latest release](https://gitlab.com/microwiseai/ist-cli-win32/-/releases),
verify the SHA-256 against `ist-cli-setup.exe.sha256`, then run:
```cmd
ist-cli-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART
```
(add `/MERGETASKS="execpolicy"` to also allow PowerShell scripts for your user — see above.)
Installs to `C:\Program Files\IST-CLI`. Uninstall via *Apps & features* or
`"C:\Program Files\IST-CLI\unins000.exe" /VERYSILENT`.

## Links
- Canonical releases (GitLab): https://gitlab.com/microwiseai/ist-cli-win32/-/releases
- Mirror (GitHub): https://github.com/crimson206/ist-cli-win32

## License
MIT © MicrowiseAI
