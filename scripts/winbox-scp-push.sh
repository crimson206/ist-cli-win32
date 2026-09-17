#!/usr/bin/env bash
# winbox-scp-push — copy a LOCAL file TO the winbox guest via scp (fast, for large files).
# Usage: winbox-scp-push.sh <local-file> <remote-windows-path-forward-slashes>
#   e.g. winbox-scp-push.sh ./payload.tgz 'C:/ist-build/payload.tgz'
set -euo pipefail
HOST="${WINBOX_HOST:-localhost}"; PORT="${WINBOX_PORT:-2222}"
USER_="${WINBOX_USER:-docker}"; PASS="${WINBOX_PASS:-admin}"
TIMEOUT="${WINBOX_TIMEOUT:-300}"
LOCAL="${1:?usage: winbox-scp-push.sh <local-file> <remote-path>}"
REMOTE="${2:?usage: winbox-scp-push.sh <local-file> <remote-path>}"
ASKPASS="$(mktemp)"; printf '#!/usr/bin/env bash\necho "%s"\n' "$PASS" > "$ASKPASS"; chmod +x "$ASKPASS"
trap 'rm -f "$ASKPASS"' EXIT
SSH_ASKPASS="$ASKPASS" SSH_ASKPASS_REQUIRE=force \
  timeout "$TIMEOUT" setsid scp -P "$PORT" \
    -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
    -o ConnectTimeout=15 -o PreferredAuthentications=password \
    -o NumberOfPasswordPrompts=1 \
    "$LOCAL" "$USER_@$HOST:$REMOTE"
echo "PUSHED $LOCAL -> $REMOTE"
