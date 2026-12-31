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

---

# S6 — PowerShell execution policy (2026-12-29, installer 0.6.2)

Owner decision 11/03 = C. Design + decision logic: `docs/execution-policy.md`.
- `install.ps1`: `[y/N]` consent in an interactive console; non-interactive = no change + guidance;
  opt-in `-SetExecutionPolicy` / `IST_SET_EXECUTION_POLICY=1`, opt-out `-NoExecutionPolicy` / `=0`.
  New `-SetupPath <exe>` (needs `<exe>.sha256`) for testing without a release. File is now pure ASCII
  (an em-dash inside a double-quoted string broke parsing under PS 5.1's ANSI decode of `Get-Content -Raw`).
- `ist-cli.iss`: `[Tasks] execpolicy` (unchecked, shown only when classify = 10);
  `/VERYSILENT /MERGETASKS="execpolicy"` opts in. Runs via `ExecAsOriginalUser`. Log lines `[execpolicy]` (with `/LOG`).
- `EP_CLASSIFY`/`EP_SET` are byte-identical to `install.ps1` — `scripts/check-execpolicy-sync.sh`.

Build: winbox, ISCC 6.7.3, scheduled task (SYSTEM) — `Successful compile (2591 s)`.
`dist/ist-cli-setup.exe` sha256 `3969a997c4f9b450bfce0ea382fde834155ab18d9233b4c27d655544054f198a`.

## Verification (winbox, Win11 Pro, Windows PowerShell 5.1, no pwsh 7)
Baseline recorded first (`C:\ist-s6-test\baseline-policy.txt`): CurrentUser=RemoteSigned, all else
Undefined, no Policies keys. After every case: CurrentUser restored to RemoteSigned, GPO keys removed.

| Case | Scenario | Expect | Result |
|---|---|---|---|
| T1–T9 | classifier: CU RemoteSigned/Restricted/Undefined(+inherited Process Bypass)/AllSigned/Unrestricted; GPO Machine AllSigned / EnableScripts=0 / RemoteSigned; GPO User Restricted | 0/10/10/10/30/0/20/20/0/20 | all PASS |
| E1 | exe `/VERYSILENT`, CU=Restricted | unchanged | PASS (classify=10, "task not selected") |
| E2 | exe `/VERYSILENT /MERGETASKS=execpolicy`, CU=Restricted | RemoteSigned + record | PASS (ExecPolicyBefore=Restricted) |
| E3 | E2 + GPO MachinePolicy=AllSigned | unchanged | PASS (classify=20) |
| E4 | install.ps1 non-interactive, CU=Restricted | unchanged + guidance | PASS |
| E5 | install.ps1 `IST_SET_EXECUTION_POLICY=1` | RemoteSigned + record | PASS |
| E6 | install.ps1 `-SetExecutionPolicy` + GPO AllSigned | unchanged, GPO guidance | PASS |
| E7 | install.ps1 `-NoExecutionPolicy` + env=1 | unchanged | PASS |
| E8 | install.ps1 `-SetExecutionPolicy`, CU=AllSigned | unchanged (explicit) | PASS |
| I1 | install.ps1 interactive (ssh -tt console), answer `y` | RemoteSigned + record | PASS (ExecPolicyBefore=Restricted) |
| I2 | interactive, empty answer | unchanged | PASS |
| I3 | interactive, answer `n` | unchanged | PASS |

Found during verification (fixed in install.ps1, exe unaffected): `[Environment]::UserInteractive`
is False in an sshd session even with a TTY, so the first I1 run fell to the non-interactive path.
The check was dropped; ConsoleHost + non-redirected stdin + no `-NonInteractive` decide. E4 re-run
afterwards: still non-interactive (stdin redirected).

Not verified: the wizard UI (checkbox page / finished-page text) — needs a GUI session;
PowerShell 7 path (no pwsh on winbox); a separate admin account (over-the-shoulder UAC); Surface.

## Verification (Surface, 2026-12-31 — Win11 Home 26300, Windows PowerShell 5.1.26100, no pwsh 7)
Owner's real machine (`ssh surface`, user `sisun`, elevated sshd token). Owner already had isesh 0.12.0
and claude 2.1.318 from npm global (`%APPDATA%\npm`). IST-CLI was not installed. Same method as winbox:
before each case CU=Restricted and `HKCU\Software\IST-CLI` deleted; after each case CU restored to RemoteSigned.

Baseline (recorded first): MachinePolicy/UserPolicy/Process/LocalMachine=Undefined, **CurrentUser=RemoteSigned**,
no `Policies\...\PowerShell` keys, no `HKCU\Software\IST-CLI`, no `npm_config_prefix`. User and Machine `Path`
saved as raw REG_EXPAND_SZ strings (Export-Clixml).

| Case | Run | Result |
|---|---|---|
| E1 | exe `/VERYSILENT` (fresh) | PASS: classify=10, "task not selected", CU stays Restricted, no record |
| E2 | exe `/VERYSILENT /MERGETASKS=execpolicy` | PASS: rc=0, CU=RemoteSigned, ExecPolicyBefore=Restricted |
| E4 | install.ps1 non-interactive, **upgrade over E2** | **FAIL**: CU=RemoteSigned. The exe re-applied the remembered task |
| E5 | install.ps1 `IST_SET_EXECUTION_POLICY=1`, **upgrade** | **FAIL (record)**: CU=RemoteSigned, but ExecPolicyBefore=RemoteSigned (the original value Restricted is lost) |
| E4 | install.ps1 non-interactive, clean (uninstalled first) | PASS: unchanged + guidance |
| E5 | install.ps1 env=1, clean | PASS: RemoteSigned, ExecPolicyBefore=Restricted |
| I1 | install.ps1 interactive (ssh -tt pty, `y` sent when `[y/N]` appears), clean | PASS: RemoteSigned, ExecPolicyBefore=Restricted |

**Defect (exe, Inno `UsePreviousTasks` defaults to yes):** after one install with `execpolicy` selected,
`HKLM\...\Uninstall\{...}_is1` stores `Inno Setup: Selected Tasks = execpolicy`. Every later silent upgrade,
including the exe that install.ps1 starts, selects the task again. The exe then changes a Restricted
policy without consent and overwrites `ExecPolicyBefore`. winbox did not show it because E3 (GPO, Check=false)
ran between E2 and E4 and cleared the stored task.
Proposed fix: `[Setup] UsePreviousTasks=no` in `ist-cli*.iss` (needs a rebuild), plus
`/MERGETASKS="!execpolicy"` on install.ps1's exe call (fixes the one-liner path without a rebuild).

Restore: IST-CLI uninstalled; user and machine `Path` written back from the saved raw values (match=True,
ExpandString); `npm_config_prefix` absent; CU=RemoteSigned; `HKCU\Software\IST-CLI` absent. A re-run of the
baseline probe gave identical output, including isesh 0.12.0 and claude 2.1.318 resolving from `%APPDATA%\npm`.
`C:\ist-s6-test` and `%TEMP%\ist-cli-*` removed. While IST-CLI was installed, the owner's npm `isesh` was
shadowed. See "Known issue K1" below.

---

# S6 fix — consent is per run (2026-12-31, installer 0.6.3)

Fixes the Surface finding above (silent upgrade re-applied a task remembered from an earlier consented install):
- (a) `build/ist-cli*.iss`: `[Setup] UsePreviousTasks=no`, `MyAppVersion` 0.6.2 → 0.6.3. Inno still *stores*
  `Inno Setup: Selected Tasks` but no longer *reads* it back.
- (b) `install.ps1`: exe call adds `/MERGETASKS="!execpolicy"`. This also protects an upgrade when the release still
  serves an old exe (<= 0.6.2) over an install that remembers the task.

Build: winbox, ISCC 6.7.3, scheduled task (SYSTEM): `Successful compile (498.9 s)`.
`dist/ist-cli-setup.exe` 0.6.3 sha256 `1f31c91ec99b99d660f84fe4c91d15a986653bdbe99dacda05796125d7dc809c`
(0.6.2 kept locally as `dist/ist-cli-setup-0.6.2-prev.exe`, not committed).
Harness: `scripts/s6-test/` (`full.sh <winbox|surface>`, `suite.ps1`, `drive.py` for `[y/N]` via `ssh -tt`).

## Upgrade cases (new)
"Prep" = uninstall, CU=Restricted, run the given exe with `/VERYSILENT /MERGETASKS=execpolicy` (consent:
CU→RemoteSigned, record `ExecPolicyBefore=Restricted` at time A0, `Selected Tasks=execpolicy`), then the user
reverts CU to Restricted. Then a silent upgrade is run:

| Case | Prep exe | Upgrade | Expect |
|---|---|---|---|
| U0a (control) | 0.6.2 | 0.6.2 exe `/VERYSILENT` | bug reproduces (CU→RemoteSigned) |
| U0b (control) | 0.6.2 | old install.ps1 + 0.6.2 exe | bug reproduces |
| U1 | 0.6.3 | 0.6.3 exe `/VERYSILENT` | CU Restricted, record unchanged (A0) |
| U2 | 0.6.3 | new install.ps1 non-interactive (E4) | CU Restricted, record unchanged |
| U3 | 0.6.3 | new install.ps1 `IST_SET_EXECUTION_POLICY=1` (E5) | RemoteSigned, Before=Restricted |
| U4 | 0.6.2 | new install.ps1 + 0.6.3 exe, E4 | CU Restricted, record unchanged |
| U5 | 0.6.2 | new install.ps1 + 0.6.3 exe, E5 | RemoteSigned, Before=Restricted |
| U6 | 0.6.2 | new install.ps1 + **0.6.2 exe**, E4 (fix b alone) | CU Restricted, record unchanged |
| U7 | 0.6.2 | new install.ps1 + 0.6.2 exe, E5 | RemoteSigned, Before=Restricted |
| U8 | 0.6.2 | 0.6.3 exe `/VERYSILENT` (fix a alone) | CU Restricted, record unchanged |
| IU-n | 0.6.2 | new install.ps1 interactive, answer `n` | CU Restricted, record unchanged |
| IU-y | 0.6.2 | new install.ps1 interactive, answer `y` | RemoteSigned, Before=Restricted |

## Results — all PASS on both hosts
| Host | T1–T9 | E1–E8 | U0a/U0b (control) | U1–U8 | I1 (y) / I2 (empty) / I3 (n) | IU-n / IU-y |
|---|---|---|---|---|---|---|
| winbox (Win11 Pro, PS 5.1) | PASS | PASS | bug reproduced | PASS | PASS | PASS / PASS |
| Surface (Win11 Home 26300, PS 5.1) | PASS | PASS | bug reproduced | PASS | PASS | PASS / PASS |

The E1–E8 runs upgrade in place in sequence (no uninstall between), so E3–E8 also run after E2's consent.
Harness bug found and fixed: IU-n's first run "failed" because the record timestamp A0 lived in the IP process
and was lost before the separate verify process. The record was in fact unchanged (same timestamp). A0 is now
kept in `a0.txt`, and IU-n re-runs pass on both hosts.

Baselines and restore:
- Surface: baseline as above (CU=RemoteSigned, rest Undefined, no GPO keys / IST-CLI key / `npm_config_prefix`,
  IST-CLI not installed, owner isesh 0.12.0 + claude 2.1.318 via `%APPDATA%\npm`). After: uninstalled, raw Path
  values restored (match=True). Baseline probe identical (41 lines). `C:\ist-s6-test` removed.
- winbox: baseline CU=RemoteSigned, rest Undefined, IST-CLI 0.6.2 installed (Selected Tasks empty), empty
  `HKCU\Software\IST-CLI` key, `npm_config_prefix=%APPDATA%\npm`. After: 0.6.2 reinstalled, raw Path values +
  npm_config_prefix + empty key restored. Baseline probe identical (45 lines). winbox stopped.

## Known issue K1 — IST-CLI `bin` on the system PATH shadows an existing npm-global `isesh` (not fixed)
Seen on Surface: with IST-CLI installed, `isesh` resolves to `C:\Program Files\IST-CLI\bin\isesh.cmd` (0.5.0)
instead of the owner's `%APPDATA%\npm\isesh.cmd` (0.12.0).
Cause: `CurStepChanged(ssPostInstall)` appends `{app}\node` and `{app}\bin` to the **machine** PATH, while the
npm global prefix is on the **user** PATH. Windows builds a process PATH as machine first, then user, so the
bundled shim always wins, whatever the version. `{app}\node` likewise comes before a user-installed Node.
Fix options (not implemented): (1) put `{app}\bin` on the user PATH after `%APPDATA%\npm`, or (2) before adding
it, detect an existing `isesh` on PATH and skip or ask. Also (3) keep `{app}\node` off the PATH, or add it after
an existing Node, because the shims call `{app}\node\node.exe` by absolute path anyway.

---

# AI CLI install — Claude Code + Codex (2026-12-31, installer 0.7.0 — release candidate, NOT published)

Owner decision 12/31 (`architecture/owner-decisions-pending.md` P2, "AI CLI 함께 설치"). Design: `docs/ai-cli.md`.
- `build/ist-cli*.iss`: `[Tasks] claude`, `codex` (checked by default, no `unchecked` flag). `MyAppVersion` 0.6.3 → 0.7.0.
  `AiWanted()`: in a silent run a task counts only if named in `/TASKS=` or `/MERGETASKS=` on the command line
  (rule A). `AiInstall()` runs `{app}\lib\ai-cli.cmd` via `ExecAsOriginalUser` in `ssPostInstall`, after PATH and S6.
  Any failure → warning in the finished page / Setup log, Setup still exits 0. `UsePreviousTasks=no` unchanged.
- `build/ai-cli.cmd` (new, CRLF): detect on PATH (+ `%APPDATA%\npm`, `%USERPROFILE%\.local\bin`) → skip with version
  (exit 10), else `{app}\node\npm.cmd install -g --prefix "%APPDATA%\npm" <pkg>` (exit 0 / 1 / 2). A batch file, so the
  PowerShell execution policy does not matter. npm output → `%LOCALAPPDATA%\IST-CLI\ai-install.log`.
- `install.ps1`: `-WithAI claude,codex` / `IST_WITH_AI`; always passes every AI task explicitly
  (`/MERGETASKS="!execpolicy,claude,!codex"`); never asks. After install: version per CLI, warning on failure,
  login guidance (`open a NEW terminal and run: claude or codex`).
- Fix found by the wizard test: `CurPageChanged(wpFinished)` appended text to `FinishedLabel` without re-measuring, so
  everything after the default two paragraphs was clipped. That also hid the 0.6.3 S6 guidance (never GUI-tested
  before). Now `WizardForm.AdjustLabelHeight(FinishedLabel)`.

Build: winbox, ISCC 6.7.3, scheduled task (SYSTEM): `Successful compile (799.6 s)`.
`dist/ist-cli-setup.exe` 0.7.0 sha256 `f5017991a31ea8e9e63a144d9e83906f8b9205d7828ee245d684396c522858a5`
(0.6.3 kept locally as `dist/ist-cli-setup-0.6.3-prev.exe`, not committed). Harness: `scripts/ai-test/`.

## Verification (winbox, Win11 Pro, final build f5017991…)
Isolation: "iso" cases run Setup with `APPDATA=C:\ist-ai-test\<case>\appdata` (fresh npm prefix) and a PATH without
node / npm-global dirs, so claude and codex are absent for the case and docker's own claude 2.1.270 is untouched.
Packages resolved at test time: Claude Code 2.1.358, codex-cli 0.180.0.

| Case | Run | Expect | Result |
|---|---|---|---|
| IA | **wizard**, Enter on every page (defaults), iso | both checked by default; both installed; finished page shows results + login guidance | PASS (screenshots: tasks page both ☑, finished page text complete) |
| S1 | exe `/VERYSILENT`, no option, iso | nothing installed (rule A) | PASS (log: `silent install without an explicit … entry`) |
| S2 | exe `/VERYSILENT /MERGETASKS="claude,codex"`, iso | both installed into the iso `%APPDATA%\npm` | PASS (~5 min) |
| S2b | S2 again (both present) | skipped, version reported, no npm run | PASS (rc=10 ×2) |
| S3 | **upgrade** after S2 (`Selected Tasks=claude,codex` stored), plain `/VERYSILENT`, iso | previous selection not revived | PASS |
| P1 | install.ps1, no option, iso | nothing installed, exe gets `!claude,!codex` | PASS |
| P2 | install.ps1 `-WithAI claude,codex`, iso | both installed, versions + login guidance printed | PASS |
| P3 | install.ps1 `IST_WITH_AI=codex` (irm\|iex form), iso | codex only | PASS |
| R1 | install.ps1 `-WithAI claude`, **real** env (docker's claude 2.1.270 on PATH) | skipped, version shown, real npm prefix unchanged | PASS |
| F1 | exe `/MERGETASKS="codex"` with unreachable npm registry, iso | Setup rc=0, warning, IST CLI installed | PASS |
| F2 | install.ps1 `-WithAI codex`, unreachable registry, iso | rc=0, `WARNING: AI CLI codex: could not be installed` | PASS |
| O1 | new install.ps1 + **previous exe 0.6.3**, `-WithAI codex` (info, build 1) | — | exe accepts the unknown task names (rc=0), installs nothing; install.ps1 warns |
| unit | `ai-cli.cmd` alone: present / bad package / install / rerun | 10 / 1 / 0 / 10 | PASS |

All S/P/R/F cases also passed on the first build (before the finished-page fix); the final build was re-run in full.
Notes:
- Inno writes the default-checked task names to `Inno Setup: Selected Tasks` even in a silent run that installed
  nothing (S1). With `UsePreviousTasks=no` this is never read back (S3).
- In P cases install.ps1's report reads the registry PATH, so it shows docker's real claude first; correct for a
  real machine (an existing claude wins and is skipped).
- Over-the-shoulder elevation (another admin account) would install into that account's `%APPDATA%\npm`
  (docs/ai-cli.md "Limits"). Not tested (no second account on winbox).

Baseline and restore (winbox): baseline = IST-CLI 0.6.2 installed (Selected Tasks empty), CU=RemoteSigned, empty
`HKCU\Software\IST-CLI`, `npm_config_prefix=%APPDATA%\npm`, no `%LOCALAPPDATA%\IST-CLI`, npm global = claude + cowsay,
raw user/machine Path saved. After: uninstalled, 0.6.2 reinstalled, raw Path values written back (match=True),
key re-imported, `%LOCALAPPDATA%\IST-CLI` and `C:\ist-ai-test` removed, build task unregistered. Baseline probe
identical (diff empty).

Not verified on winbox: a second admin account (known limit, deferred); the wizard with an already-installed CLI
(covered by S2b/R1 on the silent path, same code). Surface and PowerShell 7: see below.

## Verification (Surface + PowerShell 7, 2026-12-31 evening — same exe f5017991…, commit cd57066)
Surface = owner's machine (Win11 Home 26300, Windows PowerShell 5.1.26100, no pwsh). Same iso method (per-case
APPDATA + PATH without node / npm-global dirs); the owner's isesh / claude 2.1.318 / codex 0.162.0 in
`%APPDATA%\npm` and their logins were not touched (only `--version` was run on them by install.ps1's report).
PowerShell 7 = official portable zip `PowerShell-7.7.1-win-x64.zip` (GitHub release v7.7.1, sha256
`8f4c3878…132a48` = release digest), unpacked to `C:\ist-ai-test\pwsh`, not installed, not on PATH, deleted afterwards.
Suite additions: `-PsHost <pwsh.exe>` runs install.ps1 under that host and checks `$PSVersionTable` (Core 7 / Desktop 5);
case S0 = upgrade from the published 0.6.3 with a plain `/VERYSILENT`.

| Case | Surface (PS 5.1) | Surface (pwsh 7.7.1) | winbox (pwsh 7.7.1) |
|---|---|---|---|
| S0 upgrade 0.6.3 → 0.7.0, plain `/VERYSILENT` | PASS (nothing installed, 0.7.0) | — | — |
| S1 `/VERYSILENT` no option | PASS | — | — |
| S2 `/MERGETASKS="claude,codex"` | PASS (2.1.358 / 0.180.0, 26 s) | — | — |
| S2b rerun → skipped | PASS | — | — |
| S3 upgrade after S2, stored `claude,codex` not revived | PASS | — | — |
| P1 install.ps1 no option | PASS | PASS | PASS |
| P2 install.ps1 `-WithAI claude,codex` | PASS | PASS | PASS |
| P3 `IST_WITH_AI=codex` | PASS | — | — |
| F1 unreachable registry → Setup rc=0 + warning | PASS | — | — |

Notes:
- Surface did not have IST-CLI installed (the S6 restore had removed it), so S0 first installed the published 0.6.3
  exe (`1f31c91e…`) as test prep, then upgraded; the restore removed it again.
- Under pwsh, install.ps1's report showed the owner's existing claude 2.1.318 / codex 0.162.0 (first on the registry
  PATH) — correct; the iso prefix got the fresh installs.
- Side effect left in place: npm's download cache (`%LOCALAPPDATA%\npm-cache`) on both hosts now also holds the
  claude-code 2.1.358 / codex 0.180.0 tarballs. Cache only, no installed files.
- Different-admin elevation (over-the-shoulder): not tested, by instruction — known limit (docs/ai-cli.md).

Baseline and restore: Surface baseline = IST-CLI not installed, no `npm_config_prefix`, no `HKCU\Software\IST-CLI`,
no `%LOCALAPPDATA%\IST-CLI`, CU=RemoteSigned, raw user/machine Path saved. After: uninstalled, raw Path values written
back (match=True), baseline probe identical (diff empty). winbox: same as above (0.6.2 reinstalled, probe identical).
`C:\ist-ai-test` (incl. the portable pwsh) removed on both; no pwsh on either system; winbox stopped.
