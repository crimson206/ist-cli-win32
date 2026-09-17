#!/usr/bin/env bash
# winbox-pull — copy a file FROM the winbox Windows guest to local, via scp.
# Uses SSH_ASKPASS for non-interactive password auth (mirrors winbox-ssh.sh).
# Usage: winbox-pull.sh <remote-windows-path> <local-path>
#   e.g. winbox-pull.sh 'C:\e2e-int\nm.tgz' ./vendor/nm.tgz
set -euo pipefail
HOST="${WINBOX_HOST:-localhost}"
PORT="${WINBOX_PORT:-2222}"
USER_="${WINBOX_USER:-docker}"
PASS="${WINBOX_PASS:-admin}"
TIMEOUT="${WINBOX_TIMEOUT:-300}"
REMOTE="${1:?usage: winbox-pull.sh <remote-path> <local-path>}"
LOCAL="${2:?usage: winbox-pull.sh <remote-path> <local-path>}"

ASKPASS="$(mktemp)"
printf '#!/usr/bin/env bash\necho "%s"\n' "$PASS" > "$ASKPASS"
chmod +x "$ASKPASS"
cleanup() { rm -f "$ASKPASS"; }
trap cleanup EXIT

# scp remote path: convert backslashes; scp on Windows OpenSSH accepts forward or back.
SSH_ASKPASS="$ASKPASS" SSH_ASKPASS_REQUIRE=force \
  timeout "$TIMEOUT" setsid scp -P "$PORT" \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=15 -o PreferredAuthentications=password \
    -o NumberOfPasswordPrompts=1 \
    "$USER_@$HOST:$REMOTE" "$LOCAL"
echo "PULLED $REMOTE -> $LOCAL ($(du -h "$LOCAL" | cut -f1))"
