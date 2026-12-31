# Public distribution — prep & dry-run (OWNER-GATED)

Everything here is **prepared, not published**. No release/create/push was performed. Actual
publish requires the owner-approval items below.

## Confirmed one-liners
**Canonical (GitLab, microwiseai):**
```
irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex
```
**Mirror (GitHub, crimson206):**
```
irm https://github.com/crimson206/ist-cli-win32/releases/latest/download/install.ps1 | iex
```

## Target repos (current state)
| Channel | Repo | Exists? | Visibility | Action needed |
|---|---|---|---|---|
| Canonical | `microwiseai/ist-cli-win32` | **No** | — | **CREATE public** (owner) |
| (alt) | `microwiseai/ist-cli` | Yes | **private**, 0 releases | or make public + release here |
| Mirror | `crimson206/ist-cli-win32` | **No** | — | **CREATE public** (owner) |

Local git: `win32-installer` is its own repo (`git init`, no remote). `git remote -v` = empty.
glab = `sisung.kim1` (microwiseai). gh = `crimson206`.

## Assets (in `dist/` + package root)
- `dist/ist-cli-setup.exe` — verified 0.5.0 proven-stack build + S6 execution-policy task (installer 0.6.3, ~31.9 MB).
- `dist/ist-cli-setup.exe.sha256` — `1f31c91ec99b99d660f84fe4c91d15a986653bdbe99dacda05796125d7dc809c`.
- `install.ps1` — one-line bootstrap (download → SHA-256 verify → `/VERYSILENT` → PATH check).
- `README.md` (GitHub SEO), `RELEASE-NOTES.md` (release body), `scripts/publish-release.sh`.

## Published
- `v0.5.0` (2026-09-17), both channels: installer 0.6.1 (exe sha256 `8f1bae57...`), before S6. Kept as is.

## Next: v0.6.3 (prepared, owner-approved, waiting for GitLab re-auth)
Tag `v0.6.3` at `d6e1cbc` on both remotes. Assets are the 0.6.3 exe (sha256 `1f31c91e...809c`), its `.sha256`, and
the S6 `install.ps1`. Notes: `RELEASE-NOTES.md`. Both channels are published together, never one alone.
```
./scripts/publish-release.sh v0.6.3 d6e1cbc                        # dry-run + read-only prechecks
IST_PUBLISH_CONFIRM=1 ./scripts/publish-release.sh v0.6.3 d6e1cbc  # publish (aborts if any precheck fails)
./scripts/verify-release.sh v0.6.3                                 # download from both channels, sha256 check
```
GitLab method (same as v0.5.0): generic package `packages/generic/win32/<ver>/<name>` + release link
(`link_type=package`, `direct_asset_path=/<name>`) so `permalink/latest/downloads/<name>` resolves.
GitHub: release assets, `--verify-tag --latest`.
One-liner check on winbox: `scripts/s6-test/oneliner-winbox.ps1` (runs the public one-liner and reports the installed version).
