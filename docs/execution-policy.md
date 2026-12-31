# PowerShell execution policy (capability-matrix S6)

Owner decision (11/03) = **C**: with the user's consent, set
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`. Deleting `.ps1` shims (B) is forbidden.
A policy enforced by Group Policy is never changed — guidance only.

## Why it matters
Windows PowerShell 5.1 on Windows client SKUs defaults to **Restricted**, which blocks every
`.ps1` file. This installer's own `isesh`/`imessenger` shims are `.cmd` (unaffected), but:
- the bundled Node ships `npm.ps1` / `npx.ps1` → `npm i -g @anthropic-ai/claude-code` fails in PowerShell;
- npm creates `claude.ps1` → `claude` fails in PowerShell.

`cmd` is unaffected; in PowerShell `npm.cmd` / `claude.cmd` also work.
`irm … | iex` is **not** blocked (it is not a script file), so `install.ps1` can run the check.

## Behaviour

| Entry point | Interactive | Non-interactive (default) | Explicit opt-in | Explicit opt-out |
|---|---|---|---|---|
| `install.ps1` (one-liner) | asks `[y/N]` (empty = No) | no change + guidance | `-SetExecutionPolicy` or `IST_SET_EXECUTION_POLICY=1` | `-NoExecutionPolicy` or `IST_SET_EXECUTION_POLICY=0` |
| `ist-cli-setup.exe` wizard | task checkbox, **unchecked** by default | — | check the box | leave unchecked |
| `ist-cli-setup.exe /VERYSILENT` | — | no change (logged with `/LOG`) | `/MERGETASKS="execpolicy"` | (default) |

- `install.ps1` asks *before* the UAC step and applies *after* a successful install, as the
  non-elevated user. It explicitly deselects the exe's task (`/MERGETASKS="!execpolicy"`).
- Consent is per run: the exe sets `UsePreviousTasks=no` (0.6.3+), so a task chosen in an earlier
  install is never re-selected by a later (silent) upgrade. Exes up to 0.6.2 remembered it
  (`Inno Setup: Selected Tasks` in the Uninstall key). An upgrade then changed a Restricted policy
  without consent and overwrote `ExecPolicyBefore`. `install.ps1`'s `!execpolicy` also covers
  that case when it runs an old exe.
- The exe runs the change via `ExecAsOriginalUser` (the non-elevated original user), so
  CurrentUser is the real user, not the elevating admin.
- The exe's checkbox only appears when a change is possible (result `10`). With a Group Policy
  or an explicit AllSigned, it is hidden and `/MERGETASKS` has no effect.
- Both targets are handled: Windows PowerShell 5.1, and PowerShell 7 (`pwsh.exe`) when present.
- Before changing, the previous CurrentUser value is saved:
  `HKCU\Software\IST-CLI\ExecPolicyBefore` (+`ExecPolicyBeforeAt`) for 5.1,
  `ExecPolicyBeforePwsh` (+`…At`) for PowerShell 7.
- **Uninstall does not revert** the policy (claude etc. still need it). To revert by hand:
  `Set-ExecutionPolicy -Scope CurrentUser <ExecPolicyBefore value>` (`Undefined` = back to default).

Guidance text (both entry points): the policy state, the command
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`, and "in cmd isesh / imessenger / npm /
claude work as-is". For Group Policy: "enforced by Group Policy, not changed — ask your administrator".

## Decision logic (function by function — reuse for `sesh doctor`)

SSOT text: `$EpClassify` / `$EpSet` in `install.ps1`, copied byte-identically into
`EP_CLASSIFY` / `EP_SET` in `build/ist-cli*.iss`. Check with `scripts/check-execpolicy-sync.sh`.
Both run in a **fresh child** `powershell.exe -NoProfile -NonInteractive` (and `pwsh.exe`);
`install.ps1` also removes an inherited `PSExecutionPolicyPreference` for the child.

### `classify()` → exit code
1. **Read scopes**: `Get-ExecutionPolicy -List` → map Scope → Policy.
2. **Ignore `Process`.** It is per-session (e.g. `powershell -ExecutionPolicy Bypass`, inherited
   by children through `PSExecutionPolicyPreference`) and says nothing about the next terminal.
3. **Persistent effective value** = first non-`Undefined` in precedence order
   `MachinePolicy` → `UserPolicy` → `CurrentUser` → `LocalMachine`. Remember which scope won (`src`).
4. **All undefined → platform default** (`src=Default`): if `Process` is `Undefined`, use
   `Get-ExecutionPolicy` (the real default). Otherwise: PowerShell 7 → `RemoteSigned`;
   Windows PowerShell → `Restricted` on client (`Win32_OperatingSystem.ProductType = 1`),
   `RemoteSigned` on server.
5. **Verdict**
   - `RemoteSigned` / `Unrestricted` / `Bypass` → **0** (nothing to do).
   - `src` is `MachinePolicy` or `UserPolicy` (Group Policy) → **20**: never change, guidance only.
     (GPO "Turn on script execution = Disabled" shows as MachinePolicy `Restricted`.)
   - `AllSigned` (set explicitly at CurrentUser/LocalMachine) → **30**: deliberate, guidance only.
   - otherwise (`Restricted`) → **10**: may change, with consent.
   It prints `<src>=<policy>` for messages.

### `set()` (only after consent, only when classify = 10)
1. Save `Get-ExecutionPolicy -Scope CurrentUser` to `HKCU\Software\IST-CLI\ExecPolicyBefore[Pwsh]` + timestamp.
2. `Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force`. (If a Process
   scope overrides it, PowerShell still writes the value but raises an error — ignored.)
3. Success = `Get-ExecutionPolicy -Scope CurrentUser` is now `RemoteSigned` → exit 0, else 1.

### `consent()` (`install.ps1`)
explicit opt-out → no · explicit opt-in → yes · interactive console → `[y/N]` (only `y`/`yes`) ·
otherwise → no. "Interactive" = not `-NonInteractive`, `ConsoleHost`, stdin not redirected, and
`IST_NONINTERACTIVE` ≠ `1`. (`[Environment]::UserInteractive` is deliberately not used: it is
False in an sshd session even with a TTY.)
