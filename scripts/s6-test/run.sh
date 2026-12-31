#!/usr/bin/env bash
# run.sh <winbox|surface> <case...> : run suite.ps1 cases (staged in C:\ist-s6-test), append to results-<host>.txt
H=$1; shift; HERE="$(cd "$(dirname "$0")" && pwd)"
for c in "$@"; do
  L="& ([scriptblock]::Create((Get-Content C:\\ist-s6-test\\suite.ps1 -Raw))) -Case $c"
  if [ "$H" = winbox ]; then WINBOX_TIMEOUT=1500 "$HERE/../winbox-ssh.sh" "$L"; else T=1500 "$HERE/surface-ps.sh" "$L"; fi 2>&1 \
    | grep -v -E 'Warning: Perm|CLIXML|<Objs' | tee -a "results-$H.txt"
done
