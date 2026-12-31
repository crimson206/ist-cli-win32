#!/usr/bin/env bash
# full.sh <host> : T classifier + E1-E8 + U1-U8 + interactive I1-I3, IU-n, IU-y
H=$1; HERE="$(cd "$(dirname "$0")" && pwd)"
L='& ([scriptblock]::Create((Get-Content C:\ist-s6-test\t-classify.ps1 -Raw)))'
if [ "$H" = winbox ]; then WINBOX_TIMEOUT=600 "$HERE/../winbox-ssh.sh" "$L"; else T=600 "$HERE/surface-ps.sh" "$L"; fi 2>&1 | grep -v -E 'Warning: Perm|CLIXML|<Objs' | tee -a results-$H.txt
"$HERE/run.sh" $H E1 E2 E3 E4 E5 E6 E7 E8 U1 U2 U3 U4 U5 U6 U7 U8 > /dev/null
inter() { # name prep answer verify
  echo "=== $1 (interactive, answer=$3)" >> results-$H.txt
  "$HERE/run.sh" $H $2 > /dev/null
  python3 "$HERE/drive.py" $H $3 int-$H-$1.raw >> results-$H.txt
  sed -e 's/\x1b\[[0-9;?]*[a-zA-Z]//g' -e 's/\x1b\][^\x07]*\x07//g' int-$H-$1.raw | tr -d '\r' | grep -E 'ist-cli\]|SENT' | sed 's/^/  | /' >> results-$H.txt
  "$HERE/run.sh" $H $4 > /dev/null
}
inter I1 IP-fresh y IV-y
inter I2 IP-fresh empty IV-n
inter I3 IP-fresh n IV-n
inter IU-n IP-old n IV-n-old
inter IU-y IP-old y IV-y
echo DONE >> results-$H.txt
