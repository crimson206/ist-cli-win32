#!/usr/bin/env bash
# publish-release.sh — publish the IST CLI win32 installer to BOTH release channels.
#   canonical = GitLab (microwiseai)   ·   mirror = GitHub (crimson206)
#
# ⚠️ OWNER-GATED. By default this script is a DRY-RUN: it prints the exact glab/gh commands and
#    performs NO create/upload. To actually publish (after owner approval), re-run with:
#        IST_PUBLISH_CONFIRM=1 ./scripts/publish-release.sh v0.5.0
#    Repo creation is NOT done here — the target repos must already exist (owner-gated), see
#    RELEASE.md "owner approval items".
#
# Usage: ./scripts/publish-release.sh <tag>            # dry-run
#        IST_PUBLISH_CONFIRM=1 ./scripts/publish-release.sh <tag>   # real publish
set -euo pipefail

TAG="${1:?usage: publish-release.sh <tag>  (e.g. v0.5.0)}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"

# --- targets (owner-confirmed; override via env) ---
GL_PROJECT="${IST_GL_PROJECT:-microwiseai/ist-cli-win32}"     # GitLab canonical
GH_REPO="${IST_GH_REPO:-crimson206/ist-cli-win32}"            # GitHub mirror

# --- assets ---
SETUP="$HERE/dist/ist-cli-setup.exe"
SHA="$HERE/dist/ist-cli-setup.exe.sha256"
INSTALL="$HERE/install.ps1"
NAME="ist-cli-setup.exe"

for f in "$SETUP" "$SHA" "$INSTALL"; do
  [ -f "$f" ] || { echo "FATAL: missing asset $f" >&2; exit 1; }
done

DRY=1; [ "${IST_PUBLISH_CONFIRM:-0}" = "1" ] && DRY=0
run() {
  if [ "$DRY" = "1" ]; then printf 'DRY-RUN $ %s\n' "$*"; else echo "+ $*"; "$@"; fi
}

echo "== IST CLI release $TAG  (DRY-RUN=$DRY) =="
echo "   GitLab canonical: $GL_PROJECT"
echo "   GitHub mirror   : $GH_REPO"
echo

# ---------------------------------------------------------------------------
# 1) GitLab (canonical). To make /-/releases/permalink/latest/downloads/<name>
#    resolve, each asset is (a) uploaded to the project, then (b) linked to the
#    release with direct_asset_path=/<name>. (2-step is required — a plain file
#    upload has no permalink path.)
# ---------------------------------------------------------------------------
GL_ID="${GL_PROJECT//\//%2F}"
run glab release create "$TAG" \
  --repo "$GL_PROJECT" \
  --name "IST CLI ${TAG} (win32)" \
  --notes-file "$HERE/RELEASE-NOTES.md"

gl_asset() { # <local-path> <permalink-name>
  local path="$1" fname="$2"
  if [ "$DRY" = "1" ]; then
    printf 'DRY-RUN $ glab api --method POST projects/%s/uploads -F file=@%s   # -> .full_path\n' "$GL_ID" "$path"
    printf 'DRY-RUN $ glab api --method POST projects/%s/releases/%s/assets/links -f name=%s -f url=https://gitlab.com<full_path> -f direct_asset_path=/%s -f link_type=package\n' "$GL_ID" "$TAG" "$fname" "$fname"
  else
    local up; up="$(glab api --method POST "projects/${GL_ID}/uploads" -F "file=@${path}" | python3 -c 'import sys,json;print(json.load(sys.stdin)["full_path"])')"
    glab api --method POST "projects/${GL_ID}/releases/${TAG}/assets/links" \
      -f "name=$fname" -f "url=https://gitlab.com${up}" -f "direct_asset_path=/$fname" -f "link_type=package"
  fi
}
gl_asset "$SETUP"   "$NAME"
gl_asset "$SHA"     "$NAME.sha256"
gl_asset "$INSTALL" "install.ps1"

# ---------------------------------------------------------------------------
# 2) GitHub (mirror). Flat asset filenames -> /releases/latest/download/<name>.
# ---------------------------------------------------------------------------
run gh release create "$TAG" \
  --repo "$GH_REPO" \
  --title "IST CLI ${TAG} (win32)" \
  --notes-file "$HERE/RELEASE-NOTES.md" \
  "$SETUP" "$SHA" "$INSTALL"

echo
echo "== done ($([ "$DRY" = 1 ] && echo 'dry-run — nothing published' || echo 'PUBLISHED')) =="
echo "one-liner (canonical): irm https://gitlab.com/${GL_PROJECT}/-/releases/permalink/latest/downloads/install.ps1 | iex"
