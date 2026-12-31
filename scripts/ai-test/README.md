# AI CLI install test harness (installer 0.7.0, winbox)

Stage in `C:\ist-ai-test\` on the target: `ai-suite.ps1`, `install.ps1` (new), `ist-cli-setup.exe` + `.sha256`
(new), `ist-cli-setup-0.6.3.exe` + `.sha256` (previous release, cases S0/O1), `wizard.ps1`, `run-wizard.ps1`.

- Silent / install.ps1 cases (over ssh): `& C:\ist-ai-test\ai-suite.ps1 -Case <id>`
  - S1 `/VERYSILENT` no option → nothing installed · S2 `/MERGETASKS="claude,codex"` → both installed ·
    S2b rerun → both skipped (present) · S3 upgrade after S2 with plain `/VERYSILENT` → stored selection not revived
  - P1 install.ps1 no option → nothing · P2 `-WithAI claude,codex` → both · P3 `IST_WITH_AI=codex` → codex only
  - R1 already installed (real env, the user's claude) → skipped, version shown, real npm prefix unchanged
  - F1/F2 unreachable npm registry → Setup / install.ps1 still exit 0, warning + log
  - S0 upgrade from the published 0.6.3 (installs it first if absent) with a plain `/VERYSILENT` → nothing installed
  - PowerShell 7: `-PsHost C:\ist-ai-test\pwsh\pwsh.exe` (portable zip, unpacked only) runs install.ps1 cases under pwsh
  - O1 (info) new install.ps1 + previous exe 0.6.3: unknown task names are accepted, nothing installed, warning
- Wizard case IA (needs a logged-on desktop): `& C:\ist-ai-test\run-wizard.ps1` runs `wizard.ps1` as an
  interactive scheduled task, presses Enter on every page (= defaults) and saves screenshots in `C:\ist-ai-test\IA\`.

Isolation: "iso" cases run Setup with `APPDATA=C:\ist-ai-test\<case>\appdata` and a PATH without node / npm-global
dirs, so the npm prefix is a fresh folder and the user's own CLIs are untouched. Record a baseline before and restore
it after (Path / npm_config_prefix / installed IST-CLI version / `%LOCALAPPDATA%\IST-CLI`). Results: BUILD-NOTES.md.
