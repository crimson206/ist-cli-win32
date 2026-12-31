#!/usr/bin/env bash
# verify-release.sh <tag> — after publishing: download every asset from BOTH channels (versioned URL
# and the "latest" permalink the one-liner uses) and compare with the local files / expected sha256.
set -uo pipefail
TAG="${1:?usage: verify-release.sh <tag>}"; HERE="$(cd "$(dirname "$0")/.." && pwd)"; cd "$HERE"
GL="https://gitlab.com/microwiseai/ist-cli-win32/-/releases"; GH="https://github.com/crimson206/ist-cli-win32/releases"
EXP_EXE="$(cut -d' ' -f1 dist/ist-cli-setup.exe.sha256)"; EXP_PS1="$(sha256sum install.ps1 | cut -d' ' -f1)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT; bad=0
chk() { # <label> <url> <expected-sha> <name>
  local f="$T/$(echo "$1" | tr ' /' '__')"
  if ! curl -fsSL --retry 3 -o "$f" "$2"; then echo "FAIL $1: download $2"; bad=1; return; fi
  local s; s="$(sha256sum "$f" | cut -d' ' -f1)"
  if [ "$s" = "$3" ]; then echo "ok   $1  $s"; else echo "FAIL $1  $s != $3"; bad=1; fi
  [ "$4" = sha ] && { local c; c="$(cut -d' ' -f1 "$f" | tr -d '\r\n')"; [ "$c" = "$EXP_EXE" ] && echo "ok   $1 content = $c" || { echo "FAIL $1 content $c"; bad=1; }; }
}
SHA_FILE="$(sha256sum dist/ist-cli-setup.exe.sha256 | cut -d' ' -f1)"
for ch in "GitLab-tag|$GL/$TAG/downloads" "GitLab-latest|$GL/permalink/latest/downloads" "GitHub-tag|$GH/download/$TAG" "GitHub-latest|$GH/latest/download"; do
  l="${ch%%|*}"; u="${ch#*|}"
  chk "$l exe"    "$u/ist-cli-setup.exe"        "$EXP_EXE"  exe
  chk "$l sha256" "$u/ist-cli-setup.exe.sha256" "$SHA_FILE" sha
  chk "$l ps1"    "$u/install.ps1"              "$EXP_PS1"  ps1
done
[ "$bad" = 0 ] && echo "== verify PASS ($TAG) ==" || { echo "== verify FAIL ($TAG) =="; exit 1; }
