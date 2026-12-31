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

## How to publish (after approval)
1. Owner creates the two public repos (or makes `ist-cli` public).
2. Tag & publish both channels (script is dry-run by default):
   ```
   IST_PUBLISH_CONFIRM=1 ./scripts/publish-release.sh v0.5.0
   ```
   (GitLab asset links use `direct_asset_path` so `/permalink/latest/downloads/<name>` resolves.)

## ★ Owner approval items (exactly what will happen)
1. **CREATE** GitLab public project `microwiseai/ist-cli-win32` (or flip `microwiseai/ist-cli` to public).
2. **CREATE** GitHub public repo `crimson206/ist-cli-win32`.
3. **PUSH** this `win32-installer` repo (source + README) to those remotes (adds `origin`/`mirror`).
4. **RELEASE** tag `v0.5.0` on BOTH, uploading assets `ist-cli-setup.exe` + `.sha256` + `install.ps1`.
5. (later) **CODE-SIGN** the installer to remove SmartScreen warnings.

Nothing above is done yet. `publish-release.sh` performs #4 only, and only with `IST_PUBLISH_CONFIRM=1`.
