#!/usr/bin/env bash
# run PowerShell command on surface via EncodedCommand
CMD="${1:?}"; B64="$(printf '%s' "$CMD" | iconv -f UTF-8 -t UTF-16LE | base64 -w0)"
timeout "${T:-600}" ssh -o BatchMode=yes surface "powershell -NoProfile -OutputFormat Text -EncodedCommand $B64"
