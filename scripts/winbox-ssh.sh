#!/usr/bin/env bash
# winbox-ssh — run a PowerShell command on the winbox Windows guest over SSH.
#
# Uses SSH_ASKPASS for non-interactive password auth and PowerShell
# -EncodedCommand (base64 UTF-16LE) to avoid all quoting problems.
#
# Usage:   scripts/winbox-ssh.sh 'PowerShell command string'
# Env:     WINBOX_HOST (localhost) WINBOX_PORT (2222)
#          WINBOX_USER (docker)    WINBOX_PASS (admin)   WINBOX_TIMEOUT (120)
#
# NOTE: default creds match winbox .env.example (docker/admin) — a LOCAL dev VM.
#       Override via env for anything real. Never hardcode real secrets here.
set -uo pipefail

HOST="${WINBOX_HOST:-localhost}"
PORT="${WINBOX_PORT:-2222}"
USER_="${WINBOX_USER:-docker}"
PASS="${WINBOX_PASS:-admin}"
TIMEOUT="${WINBOX_TIMEOUT:-120}"
CMD="${1:?usage: winbox-ssh.sh <powershell-command>}"

ASKPASS="$(mktemp)"
printf '#!/usr/bin/env bash\necho "%s"\n' "$PASS" > "$ASKPASS"
chmod +x "$ASKPASS"
cleanup() { rm -f "$ASKPASS"; }
trap cleanup EXIT

B64="$(printf '%s' "$CMD" | iconv -f UTF-8 -t UTF-16LE | base64 -w0)"

SSH_ASKPASS="$ASKPASS" SSH_ASKPASS_REQUIRE=force \
  timeout "$TIMEOUT" setsid ssh -p "$PORT" \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=15 -o PreferredAuthentications=password \
    -o NumberOfPasswordPrompts=1 \
    "$USER_@$HOST" "powershell -NoProfile -OutputFormat Text -EncodedCommand $B64"
