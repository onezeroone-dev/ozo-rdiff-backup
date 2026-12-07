# Status: resume here

Last handoff: 2026-12-07

Version **2.0.0** is finished on `development`, not merged or released. It
was prepared as 1.0.2, then 1.1.0 for RB-7's new setting; the human
renumbered it 2.0.0 on 2026-12-07 (D7). Existing configurations keep
working.

- **2026-12-06 cycle (D2, D3):** review, first test suite, every confirmed
  bug and PaulBlart's security items fixed; increment pruning runs (upgrade
  warning first); excludes honoured; the volume is mounted
  `nosuid,nodev,noexec`. Reviews: [CODE](REVIEW-2026-12-06-CODE.md),
  [SECURITY](REVIEW-2026-12-06-SECURITY.md),
  [LICENCE](REVIEW-2026-12-06-LICENCE.md), [TESTS](REVIEW-2026-12-06-TESTS.md).
- **2026-12-07, the human's decisions:** log tag `ozo-rdiff-backup` (D4);
  RB-7, an optional non-root reader on the remotes (D5): the
  `ozo-rdiff-reader` wrapper (copied to each remote, not in the RPM) keeps
  only CAP_DAC_READ_SEARCH and runs the read-only server; new per-host
  `RHOST_SERVER_COMMAND`. A non-root backup equals a root backup except
  `trusted.*` xattrs. C1 (systemd timer) deferred (D6).
- **PaulBlart's review of RB-7:** design sound; R2 (overclaiming wording),
  R3 (root-owned key files, `PYTHONNOUSERSITE`) and R4 (README warning) fixed.
  **R1, High, upstream and pending the human:** rdiff-backup 2.0.0 to 2.2.6
  unpickles whatever its peer sends, so a compromised remote can run code as
  root on the backup server, and the key holder can run code on the remote.
  Documented in the README "Trust model" and SECURITY.md (Lawra checked the
  disclosure wording). Details: D5 and KNOWLEDGE.md.

**Contesta's official run (2026-12-07): Green and sound.** Unit 90/90 on
AlmaLinux 10, Debian 13 and a clean non-root container; integration 22/22
in both directions; package test 36/36 on EL10 and EL9 (1.0.1 to the new
build). The R3 test fails on the old README steps, as PaulBlart asked.
After the renumbering: units 90/90 on both VMs (Linny), package test passes
(consultant).

## Blocker

None. Release waits on the human (steps 1 and 2).

## Next steps

1. **The human, same day as the push (Lawra):** send the private report to
   rdiff-backup upstream through GitHub private vulnerability reporting
   (https://github.com/rdiff-backup/rdiff-backup/security/advisories/new).
   Draft: `~/Git/Orchestrator/claude/global-projects/ozo-systems-automation/private/rdiff-backup-upstream-report.md`
   (and `.json` for `gh api -X POST repos/rdiff-backup/rdiff-backup/security-advisories/reports --input ...`).
   It asks them for a GHSA and a CVE so Debian and EPEL backport 2.2.7's fix.
2. **The human decides:** R1 (accept and document, or require rdiff-backup
   2.2.7 or later once verified end to end); R4 script-side check (fail a run
   whose backup of `/etc` lacks `etc/shadow`: a new error); whether the
   `trusted.*` gap meets "entire filesystem" (design A, full root behind
   read-only mode, is the complete fallback).
3. **Release:** run `merge-release` (2.0.0), then build on both RPMBuild
   hosts with `bash ozo-rpmbuild.sh` (first real signing run: watch it).
   Release notes: CHANGELOG's security paragraph; operators add
   `restrict,from=` to each remote's `authorized_keys` by hand. Optional
   after release: a GHSA for 1.0.x's own weaknesses (Lawra).

## Done but unverified

- `ozo-rpmbuild.sh` with signing on the real build hosts.
- rdiff-backup 2.2.7 end to end (only its unpickler logic was tested on its
  own: it refused PaulBlart's payload).
- Remotes with util-linux older than 2.36, sshd without PAM, Ubuntu, and
  rdiff-backup outside `/usr/bin` (the wrapper hard-codes the path).

## Open questions

- R5 (Low): publish `ozo-rdiff-reader` with a checksum, or ship it in the
  RPM for operators to copy (Contesta asked whether leaving it out of the
  RPM is intended: yes, it belongs on the remotes).
