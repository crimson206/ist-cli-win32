#!/usr/bin/env bash
# check-execpolicy-sync — the S6 execution-policy command strings must be byte-identical in
# install.ps1 ($EpClassify/$EpSet) and both Inno scripts (EP_CLASSIFY/EP_SET).
# Both languages escape ' as '', so the literal source text is compared directly.
set -euo pipefail
cd "$(dirname "$0")/.."
x() { grep -oP "^\s*$2 = '\K.*(?=';?$)" "$1"; }
rc=0
for pair in 'EpClassify:EP_CLASSIFY' 'EpSet:EP_SET'; do
  ps="${pair%%:*}"; iss="${pair##*:}"
  ref="$(x install.ps1 "\\\$$ps")"
  [ -n "$ref" ] || { echo "MISSING \$$ps in install.ps1"; rc=1; continue; }
  for f in build/ist-cli.iss build/ist-cli.guest.iss; do
    if [ "$(x "$f" "$iss")" == "$ref" ]; then echo "OK   $iss == \$$ps  ($f)"
    else echo "DIFF $iss != \$$ps  ($f)"; rc=1; fi
  done
done
exit $rc
