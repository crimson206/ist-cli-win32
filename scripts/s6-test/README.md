# S6 execution-policy test harness (winbox + Surface)

Stage in `C:\ist-s6-test\` on the target: `suite.ps1`, `t-classify.ps1`, `install.ps1` (new),
`install-old.ps1` (`git show 05afb4e:install.ps1`), `ist-cli-setup.exe` + `.sha256` (new),
`ist-cli-setup-0.6.2.exe` + `.sha256` (old, sha `3969a997…f198a`).
Then run `scripts/s6-test/full.sh <winbox|surface>` (T1–T9, E1–E8, U1–U8, I1–I3, IU-n, IU-y).
Controls that reproduce the 0.6.2 bug: `run.sh <host> U0a U0b`. Every case restores CU=RemoteSigned,
removes the GPO keys and deletes `HKCU\Software\IST-CLI`. Record the baseline yourself and restore it afterwards
(Path/npm_config_prefix and IST-CLI install state are not restored per case). Results: BUILD-NOTES.md (S6).
