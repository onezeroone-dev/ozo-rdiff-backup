# Session log

Newest first. Use 3–6 lines per session.

## 2026-12-07 (release 2.0.1)

Agents: the consultant (merge-release).

- Squash-merged PR #5 into `main` (05f2aba) and released [v2.0.1](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.1), approved by the human. `development` rebuilt from the new `main`.
- Next: the human builds the RPMs on both RPMBuild VMs (STATUS step 1).

## 2026-12-07 (2.0.1: rpmlint doc-directory fix)

Agents: the consultant (coordination, docs), Linny (diagnosis, fix, regression test), Commela (wording), Contesta (official run and audit).

- The human's first 2.0.0 build stopped at rpmlint `non-standard-dir-perm` (doc and licence dirs 775). Linny: not umask; reproduced only with a default ACL on the build tree. Fix `%defattr(-,root,root,0755)` (D9), version 2.0.1, regression test in the package test.
- Contesta: Green and sound (unit 90/90 on both VMs, package 40/40); the test fails on 2.0.0 and on 2.0.1 without `%defattr`.
- The other three Linux tools' specs have the same gap (recorded in their STATUS files).

## 2026-12-07 (release 2.0.0)

Agents: the consultant (merge-release).

- Squash-merged PR #4 into `main` (bd76fe1) and released [v2.0.0](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.0), approved by the human. `development` rebuilt from the new `main`.
- Next: build the RPMs on both RPMBuild hosts (STATUS).

## 2026-12-07, later (the human's answers to the open questions; consultant's handoff)

Agents: the consultant (coordination, commits, package reruns), Linny (RB-7, R1-R4 fixes), PaulBlart (RB-7 review; found R1 in rdiff-backup itself), Lawra (disclosure check), Commela (docs pass, 2.0.0 renumbering), Contesta (audit and official run).

- Done: the human's decisions D4-D7 (log tag; RB-7 non-root reader through `ozo-rdiff-reader`; C1 deferred; 2.0.0).
- PaulBlart: RB-7 sound; R1 (rdiff-backup 2.0.0-2.2.6 unpickles peer data, High, upstream) documented, pending the human; upstream report drafted (private). Contesta: Green and sound (unit 90, integration 22/22 both ways, package 36/36); package rerun after the renumbering passes.
- Nothing merged or released; open questions for the human are in STATUS.md.

## 2026-12-07 (the human's cross-repo decisions)

Agents: the consultant (changes, commits), Contesta (audit and official run).

- The human decided: rename the log tags, refuse unsafe configuration files in every tool, and say "no Debian package yet". The log tag is now `ozo-rdiff-backup` (D4); `journalctl -t` finds it; README, CHANGELOG and spec updated.
- New unit test fails on the previous code. Contesta: units 82/82 on AlmaLinux 10 and Debian 13, journal-reading integration tests rerun; **Green and sound**.

## 2026-12-06 (development cycle to 1.0.2; consultant's handoff)

Agents: the consultant (coordination, commits), Linny (lab set-up, review, tests, fixes), PaulBlart (security review), Lawra (licence review), Commela (docs pass), Contesta (test audit and final run).

- The human approved the onboarding plan and asked for review, failing tests and fixes in one cycle, working independently (D2); no live deployments exist.
- Added `.gitattributes` (`* text=auto eol=lf`): the Windows checkout had turned LF into CRLF.
- Sequence: PaulBlart review → Linny review, tests, fixes → Lawra → Commela → Linny lab-verifies README claims and unifies `ozo-rpmbuild.sh` switches → Contesta audit → Linny fixes her findings → Contesta final run: Green and sound.
- Not released; see STATUS.md for the release steps and the human's open questions.

## 2026-12-06 (unmount on secure failure)

Agents: Linny (for the consultant).

- Fixed (1.0.2): `ozo-mount-uuid` now unmounts the volume when it mounted it and `ozo-secure-volume` then fails; before, `ozo-program-loop` skipped the unmount and left it mounted. A volume already mounted when the run started is still left mounted on that path (unchanged). CHANGELOG and spec `%changelog` lines added.
- Tests 78 → 81: two in `mount.bats`, one in `run.bats`; the two "unmounts" tests fail on `63d0ce3` and pass on the fix, the "left mounted" one passes on both (guards kept behaviour).
- Unit 81/81 on Alma 10 and Debian 13; integration 11/11 (Alma→Debian).

## 2026-12-06 (test-audit fixes)

Agents: Linny (for the consultant).

- Fixed Contesta's findings (REVIEW-2026-12-06-TESTS.md): the hollow cron-mail test now runs `bash "$1"` and asserts success (with `echo LEAK` in `main` it fails with `actual: LEAK`); `ozo-rdiff-backup.sh` mode 100755; `shellcheck.bats` fails without shellcheck; integration opted in but not root fails (exit 1); journal test counts 6 successful runs; integration lab resources renamed `ozotest-rb-it-*`.
- New unit tests (63 → 78): config owner and symlink refusal for job files and the main configuration (`stub_stat_owner`), RHOSTUSER, RAGE=0, LBACKUP/LRESTORE_DIRNAME absolute or `..`, missing tool, fsck unmount failure, xfs_repair status 1, every LFSCK_DAY × weekday, maintenance status 4/6/8, backup directory creation failure, failed run's stdout. Each new check fails on a one-line mutation of the script (lab, scratch copies).
- `tests/package/build-old-rpm.sh` (old.rpm from a git ref) and `run-package-test.sh` (both builds and EL10/EL9 containers). No script behaviour changed.
- Tests: unit 78/78 Alma 10 and Debian 13; integration 11/11 both directions; package 18/18 ×2. Lab clean (no `ozotest-rb*` files, keys, loops); AlmaLinux 9/10 container images left pulled.

## 2026-12-06 (pre-audit pass, after Commela's docs rewrite)

Agents: Linny (for the consultant).

- Pre-audit pass. README "Set up SSH": replaced "connect once by hand, Ctrl+C the forced rdiff-backup server" with `ssh-keyscan` to a temp file, fingerprint comparison with the remote's `ssh-keygen -lf`, append to `known_hosts`, then `rdiff-backup ... test` (prints `Server OK`). Verified Alma to Debian; an empty `known_hosts` fails as expected.
- `ozo-rpmbuild.sh` switches unified across the four repos: `OZO_RPMBUILD_NOSIGN=1` skips signing (only the value `1`), `_topdir` always passed (default `/srv/rpmbuild`, same as the build hosts' `~/.rpmmacros`), `SOURCES`/`SPECS` created if missing, RPM path from `%{dist}`. Here: added `OZO_RPMBUILD_NOSIGN` (the KNOWLEDGE rpm-wrapper trick is no longer needed) and `tests/unit/rpmbuild.bats` (10 stub tests; the NOSIGN one fails on the old script).
- Tests: unit 63/63 on Alma 10 and Debian 13; package test 18/18 in `almalinux:10` and `almalinux:9` containers (1.0.1 from tag v1.0.1, CR stripped for the test build, to 1.0.2 built unsigned on EL10).

## 2026-12-06 (after Lawra's licence review)

Agents: Linny (for the consultant).

- Rebuilt the RPM on `ozo-lab-alma10` (EL10, rpmlint 2.8.0, unsigned) with Lawra's current GPLv2 LICENSE: `incorrect-fsf-address` is gone.
- Removed the `incorrect-fsf-address` filter from `ozo-rdiff-backup.rpmlintrc`; spec `%changelog` 1.0.2: `Security:` lines (volume, config files, `authorized_keys` step) and blank lines between entries. Spec Version unchanged.
- Tests after the licence and header changes: unit 53/53 on Alma 10 and Debian 13; package test 18/18 in an AlmaLinux 10 container (1.0.1 → 1.0.2); EL9 container build exit 0, rpmlint 1.11 0 errors.

## 2026-12-06 (development cycle, 1.0.2)

Agents: Linny (for the consultant).

- M2 review written (REVIEW-2026-12-06-CODE.md); every preliminary finding confirmed, several in the lab with real rdiff-backup 2.2.6 (selection order, `--force` placement, forced command vs `ssh true`); new: no lock, cron PATH, stdin-swallowing loop trap.
- Fixed all must/should fix and PaulBlart's RB-1 to RB-6, C-1, C-3 as 1.0.2 (patch: fixes only, no new settings); RB-7 proposed. Spec and `ozo-rpmbuild.sh` rewritten; builds on EL9 and EL10 with 0 rpmlint errors.
- Tests: unit 53/53 (44 fail on 1.0.1 + testability only), integration 11/11 both directions, package 18/18. Lab left clean.
- For Commela: README pass, Restore section, Acknowledgements, SECURITY.md. For Lawra: CHANGELOG security wording, LICENSE FSF address.

## 2026-12-05 (OZO Linux Lab ready)

Agents: the consultant.

- Orchestrator-level side quest, no work on this repo itself: the human declared the OZO Linux Lab ready, and Linny has root on both lab VMs by key. STATUS.md's note on the lab was updated to match (it had said "forthcoming").

## 2026-12-04

- Agents: consultant, Linny
- Onboarding: Linny read the whole repo (script, spec, cron file, configs, build script, README, changelog) and the matching spec in `ozo-rpmbuild`.
- Created `agents-documentation/` and the onboarding plan `plans/ozo-rdiff-backup-onboarding-plan-1.md`; added the agent-documentation block to the repo-root `CLAUDE.md`.
- Found, by reading only, that increment pruning never runs, a likely include/exclude ordering bug, an `fsck` day mismatch, and no test suite. No code changed.
- Left at: plan awaiting the human's approval; lint/test environment not yet chosen.
