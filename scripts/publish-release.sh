#!/usr/bin/env bash
# publish-release.sh — publish the IST CLI win32 installer to BOTH release channels, together.
#   canonical = GitLab (microwiseai)   ·   mirror = GitHub (crimson206)
#
# ⚠️ OWNER-GATED. Default is a DRY-RUN: it runs the read-only prechecks and prints the exact
#    commands, but creates/uploads/pushes NOTHING. To publish (after owner approval):
#        IST_PUBLISH_CONFIRM=1 ./scripts/publish-release.sh v0.6.3 <commit>
#    Prechecks must pass for BOTH channels before anything is written (no one-channel release).
#
# Method (same as the live v0.5.0 release):
#   GitLab: each asset -> generic package  projects/<id>/packages/generic/win32/<ver>/<name>,
#           then a release link (link_type=package, direct_asset_path=/<name>) so
#           /-/releases/permalink/latest/downloads/<name> resolves.
#   GitHub: release assets (flat names) -> /releases/latest/download/<name>.
#   Tag: annotated <tag> at <commit>, pushed to origin and mirror.
#
# Usage: ./scripts/publish-release.sh <tag> <commit>                       # dry-run
#        IST_PUBLISH_CONFIRM=1 ./scripts/publish-release.sh <tag> <commit> # real publish
set -euo pipefail

TAG="${1:?usage: publish-release.sh <tag> <commit>  (e.g. v0.6.3 d6e1cbc)}"
REF="${2:?usage: publish-release.sh <tag> <commit>}"
VER="${TAG#v}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
cd "$HERE"

GL_PROJECT="${IST_GL_PROJECT:-microwiseai/ist-cli-win32}"     # GitLab canonical
GH_REPO="${IST_GH_REPO:-crimson206/ist-cli-win32}"            # GitHub mirror
GL_ID="${GL_PROJECT//\//%2F}"
PKG="projects/${GL_ID}/packages/generic/win32/${VER}"

SETUP="dist/ist-cli-setup.exe"; SHA="dist/ist-cli-setup.exe.sha256"; INSTALL="install.ps1"
NOTES="RELEASE-NOTES.md"; NAME="ist-cli-setup.exe"
ASSETS=("$SETUP:$NAME" "$SHA:$NAME.sha256" "$INSTALL:install.ps1")

DRY=1; [ "${IST_PUBLISH_CONFIRM:-0}" = "1" ] && DRY=0
run() { if [ "$DRY" = "1" ]; then printf 'DRY-RUN $ %s\n' "$*"; else echo "+ $*"; "$@"; fi; }
fail() { echo "PRECHECK FAIL: $*" >&2; FAILED=1; }
# GitLab auth = the token saved in glpkg (not glab's own login). It is passed ONLY as an env var of
# the single glab process; never echoed, traced or written to a file.
glw() { GITLAB_TOKEN="$(glpkg config get 2>/dev/null)" glab "$@"; }

echo "== IST CLI release $TAG @ $REF  (DRY-RUN=$DRY) =="
echo "   GitLab canonical: $GL_PROJECT   GitHub mirror: $GH_REPO"

# ---------------------------------------------------------------------------
# 0) prechecks (read-only) — all must pass before any write
# ---------------------------------------------------------------------------
FAILED=0
for f in "$SETUP" "$SHA" "$INSTALL" "$NOTES"; do [ -f "$f" ] || fail "missing $f"; done
FULL="$(git rev-parse --verify "$REF^{commit}" 2>/dev/null)" || fail "unknown commit $REF"
EXPECTED="$(cut -d' ' -f1 "$SHA")"
ACTUAL="$(sha256sum "$SETUP" | cut -d' ' -f1)"
[ "$EXPECTED" = "$ACTUAL" ] && echo "ok   exe sha256 $ACTUAL" || fail "exe sha256 $ACTUAL != $EXPECTED"
# committed files at REF must equal what we upload
for f in "$SHA" "$INSTALL"; do
  git diff --quiet "$FULL" -- "$f" 2>/dev/null && echo "ok   $f == $REF" || fail "$f differs from $REF"
done
[ -z "$(git status --porcelain -- "$SHA" "$INSTALL" build)" ] || fail "uncommitted changes in assets/build"
# S6: install.ps1 always deselects the exe's execpolicy task. <=0.6.3 had a literal MERGETASKS="!execpolicy";
# 0.7.0+ builds the list dynamically, starting with $tasks = @('!execpolicy').
grep -Eq "MERGETASKS=\"!execpolicy\"|^\\\$tasks = @\('!execpolicy'\)" "$INSTALL" && echo "ok   install.ps1 has S6 (!execpolicy)" || fail "install.ps1 lacks S6 fix"
grep -q "^#define MyAppVersion \"$VER\"" build/ist-cli.iss && echo "ok   iss MyAppVersion=$VER" || fail "iss MyAppVersion != $VER"
grep -q "^# IST CLI $TAG " "$NOTES" && echo "ok   notes title = $TAG" || fail "$NOTES title is not '$TAG'"
scripts/check-execpolicy-sync.sh >/dev/null && echo "ok   execpolicy SSOT sync" || fail "check-execpolicy-sync failed"
for r in origin mirror; do
  [ "$(git ls-remote "$r" refs/heads/main | cut -f1)" = "$(git rev-parse HEAD)" ] || echo "warn $r/main != HEAD (tag still points to $REF)"
  git merge-base --is-ancestor "$FULL" "$(git ls-remote "$r" refs/heads/main | cut -f1)" 2>/dev/null \
    && echo "ok   $REF is on $r/main" || fail "$REF not on $r/main"
  [ -z "$(git ls-remote --tags "$r" "refs/tags/$TAG")" ] && echo "ok   tag $TAG absent on $r" || fail "tag $TAG already on $r"
done
GLOUT="$(glw api user 2>&1)"
GLUSER="$(printf '%s' "$GLOUT" | python3 -c 'import sys,json;print(json.load(sys.stdin).get("username") or "")' 2>/dev/null)"
if [ -n "$GLUSER" ]; then echo "ok   GitLab auth via glpkg token ($GLUSER)"
else fail "GitLab auth via glpkg token: $(printf '%s' "$GLOUT" | head -1 | sed -E 's/glpat-[A-Za-z0-9_.-]+/glpat-***/g')"; fi
unset GLOUT
gh auth status >/dev/null 2>&1 && echo "ok   gh auth" || fail "gh auth"
GLREL="$(curl -s -o /dev/null -w '%{http_code}' "https://gitlab.com/api/v4/projects/${GL_ID}/releases/${TAG}")"
[ "$GLREL" = 404 ] && echo "ok   GitLab release $TAG absent" || fail "GitLab release $TAG check: HTTP $GLREL (exists?)"
GLPKG="$(curl -s -o /dev/null -w '%{http_code}' "https://gitlab.com/api/v4/${PKG}/install.ps1")"
[ "$GLPKG" != 200 ] && echo "ok   GitLab package win32/$VER absent ($GLPKG)" || fail "GitLab package win32/$VER already has install.ps1"
gh release view "$TAG" --repo "$GH_REPO" >/dev/null 2>&1 && fail "GitHub release $TAG exists" || echo "ok   GitHub release $TAG absent"
if [ "$FAILED" = 1 ]; then
  echo "== prechecks FAILED — nothing published =="; [ "$DRY" = 1 ] || exit 1
fi

# ---------------------------------------------------------------------------
# 1) tag (both remotes)
# ---------------------------------------------------------------------------
run git tag -a "$TAG" "$FULL" -m "IST CLI $TAG (win32) - installer $VER"
run git push origin "refs/tags/$TAG"
run git push mirror "refs/tags/$TAG"

# ---------------------------------------------------------------------------
# 2) GitLab canonical: generic packages + release + package links
# ---------------------------------------------------------------------------
for a in "${ASSETS[@]}"; do run glw api --method PUT "$PKG/${a#*:}" --input "${a%%:*}"; done
# REST API, not `glab release create` (glab 1.36 fails with "rate: Wait(n=1) exceeds limiter's burst 0")
run glw api --method POST "projects/${GL_ID}/releases" -f "tag_name=$TAG" -f "name=IST CLI ${TAG} (win32)" -F "description=@$NOTES"
for a in "${ASSETS[@]}"; do
  n="${a#*:}"
  run glw api --method POST "projects/${GL_ID}/releases/${TAG}/assets/links" \
    -f "name=$n" -f "url=https://gitlab.com/api/v4/$PKG/$n" -f "direct_asset_path=/$n" -f "link_type=package"
done

# ---------------------------------------------------------------------------
# 3) GitHub mirror: release on the pushed tag (flat asset names)
# ---------------------------------------------------------------------------
run gh release create "$TAG" --repo "$GH_REPO" --verify-tag --latest \
  --title "IST CLI ${TAG} (win32)" --notes-file "$NOTES" "$SETUP" "$SHA" "$INSTALL"

echo "== done ($([ "$DRY" = 1 ] && echo 'dry-run - nothing published' || echo 'PUBLISHED')) =="
echo "verify: scripts/verify-release.sh $TAG"
