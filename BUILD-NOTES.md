# win32-installer — one-touch install E2E build notes (2026-09-17)

One-touch: `ist-cli-setup.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART` → installs portable Node +
full `@ist` stack + `isesh`/`imessenger` shims → registers system PATH. No bypass (no `C:\e2e-int`).

## Verdict — ✅ PASS (clean install on winbox, official PATH)
`isesh`/`imessenger` from `C:\Program Files\IST-CLI\bin` work end-to-end on win32:
- `isesh start --cli claude` → **`✅ Session started`** + supervisor daemon spawns (`sessions.json`
  populated) — the decisive win32 proof.
- Matrix: start / list / show / set / rename / archive / delete / state(set·get·list·delete) /
  prompt list / `imessenger list` — all PASS.
- F2 attach payload complete: `@ist/conpty-attach` resolves in the install layout
  (`import('@ist/conpty-attach') → attach: function`); `ConPtyBackend(0.2.0).attachInteractive`
  dynamic-imports it. (Interactive keystroke test is console-only; see F2 note.)

## ★ Payload completion done here
1. **`@ist/conpty-attach` 0.1.0 added** to the payload (was missing → F2 attach unresolvable).
   Pure JS; dep `@ist/conpty-supervisor` already bundled; no native deps. `node-pty` prebuilt
   win32-x64 `conpty.node` already present. terminal-backend `optionalDependencies` NOT touched
   (SSOT core / sesh-mgr gate) — ConPtyBackend resolves it via runtime dynamic `import()`.
2. **Payload pinned to the PROVEN "e2e-int" stack** (see finding) instead of the newer 0.6.x stack.

## ★★ FINDING — the shipped (Sep16) payload's newer stack is BROKEN on win32 (2 core regressions)
The Sep16 `setup.exe` bundled the newer stack (sesh 0.6.0, loggable-core 0.5.3, terminal-backend
0.2.1, conpty-supervisor 0.2.1). On a clean install it FAILS `isesh start` on win32:
- **R1 — sesh 0.6.0 CLI which-only preflight.** `@ist/sesh/dist/cli.js` (+`index.js`) inlined
  `execSync(\`which ${cmd}\`)` — win32 has no `which` → "CLI 'claude' … not installed or not in
  PATH" even when `where claude` resolves. (The where-fix in sesh-session/loggable-core is bypassed
  by this earlier CLI-level check.)
- **R2 — terminal-backend/conpty-supervisor 0.2.1 daemon spawn.** After R1 is worked around, start
  throws `The argument 'filename' must be a file URL … Received undefined` from the daemon path
  resolution (`createRequire(import.meta.url)` / `fileURLToPath(new URL('./daemon.js',
  import.meta.url))` where `import.meta.url` is `undefined` in the bundled CJS load) → `sessions.json`
  stays `[]`, no daemon.

The **e2e-int stack (sesh 0.5.0, loggable-core 0.5.2, terminal-backend 0.2.0, conpty-supervisor
0.2.0)** — the same stack M-B PASSED with — has neither regression: `isesh start` prints
`✅ Session started` and the daemon spawns. It ALSO already carries the F2 attach wiring
(`terminal-backend 0.2.0 ConPtyBackend.attachInteractive → '@ist/conpty-attach'`). So the payload is
pinned to it. **R1/R2 are core issues for sesh-mgr to fix in the 0.6.x line** (not patched in core
here — governance).

## Build recipe (guest = winbox; ISCC = Inno Setup 6.7.3)
1. Assemble payload on the guest at `C:\ist-build\payload\{node,app,bin}`; `app\node_modules` = the
   e2e-int proven stack + `@ist\conpty-attach` + `app\BUILD-INFO.txt`.
2. Compile: `ISCC C:\ist-build\ist-cli.guest.iss` (run via a scheduled task so it survives the
   180s SSH-exec cap; lzma2/max on ~174MB takes a few minutes). Output `C:\ist-build\ist-cli-setup.exe`.
3. Pull to `dist/ist-cli-setup.exe` (scp, forward-slash remote path).

Installer facts (`build/ist-cli.iss` / `.guest.iss`, `MyAppVersion` bumped 0.6.0→0.6.1):
- DefaultDir `C:\Program Files\IST-CLI`; `/VERYSILENT` supported; HKLM PATH += `{app}\node`,`{app}\bin`;
  HKCU `npm_config_prefix=%APPDATA%\npm` + PATH += `%APPDATA%\npm`.
- shims: `bin\isesh.cmd`/`imessenger.cmd` run `{app}\node\node.exe {app}\app\…\cli.js %*`.

## Clean install + verify (winbox)
- Uninstalled prior `C:\Program Files\IST-CLI` via its `unins000.exe /VERYSILENT`; removed a stray
  machine-PATH prepend; `/VERYSILENT` installed the new setup.exe. `where isesh` →
  `C:\Program Files\IST-CLI\bin\isesh.cmd`, `isesh --version` = 0.5.0.

## Reboot persistence
The installer writes PATH to the **registry** (HKLM `…\Session Manager\Environment`, HKCU
`Environment`) — reboot-persistent by nature; the uninstaller removes them. (Not reboot-tested to
avoid disrupting the live winbox; registry PATH survives reboot inherently.)

## F2 interactive attach note
Full F2 attach = raw/VT console + live keystroke forwarding + `Ctrl-]` detach — inherently
interactive; not scriptable over SSH (no TTY). Automated proof here = the module RESOLVES + the
wiring is present. The keystroke round-trip is validated in a real console (owner / `attach-doctor`).

## Remaining for release (owner-gated — NOT done here)
- Fix R1/R2 in the 0.6.x core (sesh-mgr) so the LATEST stack ships, then re-pin payload to it.
- Sign the installer; publish `ist-cli-setup.exe` to the distribution channel (owner approval).
- Local `payload/app/node_modules` is NOT committed (large; and the working copy differs from the
  shipped proven stack). The authoritative payload is regenerated per the recipe above.

## Artifacts / hashes
- `dist/ist-cli-setup.exe` — proven-stack build (~31.9 MB). sha256 in `dist/ist-cli-setup.exe.sha256`.
