# Test audit and official run: ozo-rdiff-backup 1.0.2 (2026-12-06)

Auditor: Contesta. Branch `development` at `2117d3b`, working tree clean.
Tests written by Linny.

**Verdict: Green but hollow.** Everything passed on both lab VMs and the
headline fixes' tests fail on 1.0.1 for the right reason, but one unit test
("nothing is written to standard output") passes without running the script,
so the "no cron mail" promise is unguarded. Small fix; everything else sound.

## The run

| Suite | Command (from `/root/work/ozo-rdiff-backup`) | Host | Exit | Result |
|---|---|---|---|---|
| Unit | `bats tests/unit` (as root) | `ozo-lab-alma10` (AlmaLinux 10.3, bash 5.2.26, Bats 1.11.1, ShellCheck 0.10.0) | 0 | 63/63 pass, 0 skip |
| Unit | `bats tests/unit` (as root) | `ozo-lab-debian13` (Debian 13, bash 5.2.37, Bats 1.11.1, ShellCheck 0.10.0) | 0 | 63/63 pass, 0 skip |
| Unit, clean machine | `bats tests/unit` as non-root in a `debian:13` container (no rdiff-backup, ssh, rpmbuild) | container on Alma | 0 | 63/63 pass |
| Integration | `OZO_RDIFF_INTEGRATION=1 bats tests/integration` (Alma backs up Debian, rdiff-backup 2.2.6) | Alma | 0 | 11/11 pass |
| Integration, reversed | `OZO_RDIFF_INTEGRATION=1 OZO_IT_REMOTE=ozo-lab-alma10 bats tests/integration` | Debian | 0 | 11/11 pass |
| Test build | `OZO_RPMBUILD_TOPDIR=<scratch> OZO_RPMBUILD_NOSIGN=1 bash ozo-rpmbuild.sh` | Alma | 0 | 1.0.2 el10 RPM; spec 0 errors, RPM 0 errors 1 warning (5 filtered) |
| Package | `tests/package/install-upgrade-remove.sh` in `quay.io/almalinuxorg/almalinux:10`, old = 1.0.1 RPM I built from `02f9546`, new = above | Alma podman | 0 | 18/18 PASS |
| Package | same in `almalinux:9` | Alma podman | 0 | 18/18 PASS |

Lab left as found: no loop devices, no `ozorb-*` key lines in either VM's
`authorized_keys`, no `/var/tmp/ozorb*`, scratch files and pulled images removed.

## Fails on the old code? (spot checks)

Against `02f9546:ozo-rdiff-backup.sh` (1.0.1) with testability edits only
(`LCONF_DIR`, `LMOUNTPOINT`, `CONFIGURATION` overridable; a `return` guard
before `# MAIN`), via `OZO_RDIFF_SCRIPT`, scratch copy on Alma:

- `selection.bats`: 6 of 8 fail; "an exclude under an include
  (/var/lib/mysql under /var) comes first" fails at `ex < inc`, the right
  reason. The 2 that pass guard unchanged behaviour, as Linny says.
- `maintenance.bats`: 3 of 4 fail (pruning never ran / `--force` position);
  "warning status 2 is a success" passes on 1.0.1, as Linny says.

Linny's claims hold for pruning and selection order.

## Findings

1. **Hollow** `tests/unit/run.bats:104-107` ("nothing is written to standard
   output (cron would mail it)"). It runs `"$1"` directly, but
   `ozo-rdiff-backup.sh` is mode 100644 in git (the sync gives 0644), so the
   run fails with exit 126, "Permission denied" goes to the discarded stderr,
   and stdout is empty. **Verified:** with `echo LEAK-TO-STDOUT` added to
   `main` in a scratch copy the test still passed; after `chmod 0755` it
   failed with `actual: LEAK-TO-STDOUT`. Fix: `run bash -c 'bash "$1"
   2>/dev/null' _ "${SCRIPT}"` and also `assert_success` (or check the exit
   status), so a failure to start can't pass. Separately: should the script be
   100755 in git, as ozo-virt-install's now is (its review item 13)? The RPM
   installs it 0755 either way. Linny.
2. **Missing:**
   - Config not owned by root refused: untestable today because
     `ozo-check-config-file` also accepts `EUID`; add a `stat` stub (as in
     ozo-znap-and-zhip) and test both owner and symlink refusal, for job files
     **and** the main configuration.
   - `RHOSTUSER` invalid; `RAGE=0` (code requires 1 or more; only `""` and
     text are tested); `LBACKUP_DIRNAME` absolute or containing `..`; a missing
     tool (`rdiff-backup`, `findmnt`, ...) reported.
   - fsck: volume still mounted and `umount` fails ("not unmounted; unable to
     fsck"); `xfs_repair -n` non-zero is a failure; no check on a non-fsck day
     for every day value.
   - maintenance: status bit 4 (only 1 and 2 are tested).
   - `ozo-secure-volume` failure (mkdir/chmod fails) stops the run.
   For each: a stub exit status or config line, assert exit 1 and the named
   `local0.err` line. Linny.
3. **Fragile** `tests/integration/backup-restore.bats`: tests share one
   volume and run in order (declared in the file). Running one with `-f`
   gives misleading results. Acceptable as documented; note for anyone
   filtering. Linny.
4. **Hollow (name claims more)** `tests/integration/backup-restore.bats:118`
   "the journal shows each run's success": checks that at least one success
   line exists and no "finished with errors" since setup. The refute does
   cover "every run succeeded"; rename, or count 6 success lines. Linny.
5. **Fragile** `tests/unit/shellcheck.bats:9,15,21`: skips when shellcheck
   is missing, so a machine without it reports green. README lists shellcheck
   as required; fail instead (ozo-znap-and-zhip and ozo-virt-install do). Linny.
6. **Note** `tests/integration/integration_helper.bash:37`: opted in but not
   root gives all skips and exit 0; should fail. Linny.
7. **Note:** `REVIEW-2026-12-06-CODE.md` says 53 unit tests; there are 63
   (KNOWLEDGE.md is right). Linny.

## Documented commands

- README unit and integration commands, KNOWLEDGE.md commands, the package
  test's header command and the test-build command all work as written.
- README says only "see the comments" for the package test, and neither
  README nor the header says how to get `old.rpm` (1.0.1's own
  `ozo-rpmbuild.sh` signs and hard-codes `/srv/rpmbuild`). I built it with
  `git archive --prefix=ozo-rdiff-backup-1.0.1/ 02f9546` as Source0 and
  `rpmbuild --define "_topdir <dir>" -bb` on the old spec. Worth writing down
  (Linny, then Commela).
- Unit tests need no production environment: confirmed in a clean container
  as non-root with no rdiff-backup, ssh or block devices.

## What I read

In full: `ozo-rdiff-backup.sh`, `ozo-rpmbuild.sh`, every file under `tests/`,
README "Testing", KNOWLEDGE.md test sections, REVIEW-2026-12-06-CODE.md.
Not read: the security and licence reviews. Not checked: signing on the real
build hosts.

## Fixes (Linny, 2026-12-06, after this audit)

Not yet re-audited. Unit 63 → 78.

1. `tests/unit/run.bats` "nothing is written to standard output": runs
   `bash "$1"` and asserts success; a twin test covers a failed run. With
   `echo LEAK` in `main` (scratch copy, mode 0644) both fail with
   `actual: LEAK`. `ozo-rdiff-backup.sh` is mode 100755 in git.
2. Added: job-file and main-configuration owner and symlink refusal
   (`stub_stat_owner` in `test_helper.bash`); RHOSTUSER; `RAGE=0`;
   `LBACKUP_DIRNAME`/`LRESTORE_DIRNAME` absolute or `..`; missing
   `rdiff-backup` and `findmnt`; fsck unmount failure; `xfs_repair -n`
   status 1; every `LFSCK_DAY` against every weekday; maintenance status 4, 6
   (fail) and 8 (success); `ozo-secure-volume` failure stops the run. Each
   failed on a one-line mutation of the script. Not added: `chmod` failure in
   `ozo-secure-volume` (can't make it fail as root without a stub; the `mkdir`
   path is covered).
3. Header now says to run the whole file, not `-f`.
4. Renamed "the journal shows six successful runs, none with errors, and the
   fsck-day check"; counts exactly 6 success lines.
5. `shellcheck.bats` fails in `setup` when shellcheck is missing (verified:
   3 failures, exit 1, with shellcheck hidden from PATH).
6. Opted in but not root: `fail` instead of `skip` (verified as `nobody`:
   exit 1).
7. Counts updated in REVIEW-2026-12-06-CODE.md, KNOWLEDGE.md, STATUS.md.

Documented commands: `tests/package/build-old-rpm.sh` and
`tests/package/run-package-test.sh` (README Testing, KNOWLEDGE.md).

Later the same day: a script bug found while writing these (a volume this run
mounted was left mounted when `ozo-secure-volume` failed) was fixed in 1.0.2,
with three more unit tests (78 → 81); see LOG.md.

## Final run (Contesta, 2026-12-06)

Branch `development` at `77fee25`, working tree clean. Re-audit of the
fixes above and the `MOUNTED_HERE` unmount fix (`736b618`).

**Verdict: Green and sound.** Every suite passed on both lab VMs and in the
clean container, with no skips; the hollow cron-mail test now fails on a
leak, and findings 2-7 are fixed.

| Suite | Command | Host | Exit | Result |
|---|---|---|---|---|
| Unit | `bats tests/unit` (root) | `ozo-lab-alma10` | 0 | 81/81, 0 skip |
| Unit | `bats tests/unit` (root) | `ozo-lab-debian13` | 0 | 81/81, 0 skip |
| Unit, clean machine | `bats tests/unit` as non-root in `debian:13` (no rdiff-backup, ssh, block devices) | podman on Alma | 0 | 81/81, 0 skip |
| Integration | `OZO_RDIFF_INTEGRATION=1 bats tests/integration` (remote Debian) | Alma | 0 | 11/11 |
| Integration, reversed | `OZO_RDIFF_INTEGRATION=1 OZO_IT_REMOTE=ozo-lab-alma10 bats tests/integration` | Debian | 0 | 11/11 |
| Integration, opted in as `nobody` | `OZO_RDIFF_INTEGRATION=1 bats tests/integration` | Alma | 1 | 11 not ok, 0 skip (as intended) |
| Package | `OZO_RDIFF_GIT_DIR=/var/tmp/ozotest-rb-git bash tests/package/run-package-test.sh` (clone of GitHub, old = `v1.0.1`) | Alma podman, `almalinux:10` and `:9` | 0 | 18/18 PASS per image (36) |

Mutation checks (scratch copies on Alma, via `OZO_RDIFF_SCRIPT`):

- `echo LEAK-TO-STDOUT` at the top of `main`, copy mode 0644: both
  standard-output tests fail with `actual: LEAK-TO-STDOUT`. Finding 1 fixed.
- Owner check disabled: the job-file and main-configuration owner tests
  fail (`stub_stat_owner` works; the third failure was shellcheck on the
  mutant).
- `MOUNTED_HERE` branch disabled: both "unmounted again when securing it
  fails" tests (mount.bats, run.bats) fail.

Remaining: none. The documented package command works as written (the VM
reached GitHub over HTTPS).

Lab left as found: no loop devices, no `ozotest-rb-*`/`ozorb-*` key lines
or files, clone and scratch removed, no package installed in the VM.
