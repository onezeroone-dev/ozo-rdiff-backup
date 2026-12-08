# Code review: ozo-rdiff-backup (2026-12-06)

Reviewer: Linny. Branch `development`, reviewing version 1.0.1 and fixing it
as 1.0.2 in the same cycle (D2). Old line numbers (`:N`) refer to
`ozo-rdiff-backup.sh` 1.0.1 (`git show 02f9546:ozo-rdiff-backup.sh`); "now"
names the 1.0.2 function that holds the fix. Security findings RB-1 to RB-7
are PaulBlart's ([REVIEW-2026-12-06-SECURITY.md](REVIEW-2026-12-06-SECURITY.md));
their status is at the end.

## Method and evidence

- `shellcheck` 0.10.0 on the OZO Linux Lab (AlmaLinux 10.3, Debian 13):
  1.0.1 `ozo-rdiff-backup.sh` exit 1 (SC2071 :173, SC2045 :351, SC2046 :110,
  SC2086 throughout); `ozo-rpmbuild.sh` exit 1 (no shebang, SC2164 :50/:64).
  1.0.2: both exit 0 (also a unit test).
- `rpmlint` 2.8.0 (EL10) and 1.11 (EL9 container): 1.0.1 spec had
  `License: GPL` (not SPDX) and no `%license`; the 1.0.2 binary RPM showed 5
  errors at first (spelling, dir perms ×2, crontabs dependency, FSF address),
  now 0 errors on both (filters in `ozo-rdiff-backup.rpmlintrc`, each
  explained).
- Real `rdiff-backup` 2.2.6 runs in the lab (Alma, and Alma ⇄ Debian over
  SSH with the README's forced command) to settle each hypothesis; recorded
  below as **Verified (lab)**.
- Unit suite (`bats tests/unit`, 53 tests when this review was written; 81
  since the test-audit fixes of 2026-12-06) run against 1.0.1 plus only the
  testability changes (env-overridable paths and a `main` guard; a scratch
  copy, not committed): 44 fail, 9 pass. Against 1.0.2: 53 pass on both VMs.
  Integration suite (`OZO_RDIFF_INTEGRATION=1 bats tests/integration`, 11
  tests): 11 pass on 1.0.2 (Alma→Debian and Debian→Alma); against 1.0.1, 10
  of 11 fail (every run fails validation, see S2).

## Must fix

- **M1 Pruning never runs** (`:313`, now `ozo-rdiff-maintenance`). The count
  `list increments | head -n -1 | tail -n -1 | wc -l` is at most 1 and is
  compared to `RAGE` as a string. **Verified (lab):** prints `1` with 1
  increment. Worse, had it run, `remove increments --force` fails:
  rdiff-backup 2.2 rejects `--force` after the action ("unrecognized
  arguments: --force"), **Verified (lab)**. Also `remove` exits 2 (warning)
  when nothing is old enough, which must count as success. **Fixed:** always
  run `rdiff-backup --force remove increments --older-than ${RAGE}D`; status
  is a bit mask, so fail only on bits 1 or 4. D3 upgrade warning in README
  and CHANGELOG. Tests: `maintenance.bats` (3 of 4 fail on 1.0.1), integration
  "pruning".
- **M2 Selection order backs up `/var/lib/mysql`** (`:229-245`, `:291`, now
  `ozo-build-selection`). rdiff-backup applies the first matching option, and
  all `--include`s came before all `--exclude`s, so any exclude below an
  include (the default `/var/lib/mysql`, every per-host exclude under a
  default include) had no effect. **Verified (lab):** with 1.0.1's order,
  `var/lib/mysql/f` was in the mirror. **Fixed:** options sorted deepest path
  first, exclude before include on equal depth; that gives the same result as
  1.0.1 for every non-overlapping or include-under-exclude case (checked in
  the lab: `--include /var/www --exclude /var` still backs up `/var/www`).
  Entries are trimmed and passed as array elements (no word splitting or glob
  expansion, RB-6). Tests: `selection.bats` (6 of 8 fail on 1.0.1; the 2 that pass check behaviour 1.0.1 already had right),
  integration "selection".
- **M3 A volume left mounted blocks every later run** (`:51-55`, now
  `ozo-mount-uuid`): "already mounted at LMOUNTPOINT" was an error. **Fixed:**
  warn, remount `nosuid,nodev,noexec`, continue; `findmnt -S UUID=` replaces
  the substring `mount | grep` (which could also match a longer device name).
  Safe only with M5's lock. Tests: `mount.bats`, `run.bats`, integration "left
  mounted". On 1.0.1 the unit tests fail at the device check first (1.0.1
  reads `/dev/disk/by-uuid` directly, which the stubs can't replace), so the
  failure there is real but not specific; the code path is plain at `:54-55`.
- **M4 Failures hidden** (`:417`, `:399-402`). All output went to
  `/dev/null`; a missing `/etc/ozo-rdiff-backup.conf` logged an error but
  exited 0. **Fixed:** `ozo-run` captures each tool's output and logs it
  (at `err` when the tool fails); the missing-config path sets `RETURN=1`;
  stray output is logged, nothing reaches stdout (cron mail). Tests:
  `run.bats` "missing main configuration exits 1", "failed backup ... reaches
  the log" (both fail on 1.0.1).
- **M5 No lock against overlapping runs** (new finding). A slow run still
  going at the next 06:00 would mount, back up and unmount under the first.
  **Fixed:** `flock -n` on `/run/lock/ozo-rdiff-backup.lock`; a second run
  logs and exits 1. Test: `run.bats` lock.
- **M6 Job loop could lose jobs** (new, in my own first draft and a trap for
  later edits): reading the job list from stdin while `ssh`/`rdiff-backup`
  inherit stdin swallows the remaining jobs. 1.0.1's `for ... $(ls)` didn't
  have it. **Fixed** with `mapfile` plus `< /dev/null` on every tool. Test:
  "every job runs even when a tool reads standard input".
- **M7 No restore path documented or tested.** **Fixed (tested):** integration
  restores a file `--at 1D` and a directory at the current time and compares
  content, mode and owner with the remote. **Deferred to Commela:** README
  Restore section (commands below).
- **M8 No automated tests.** **Fixed:** `tests/unit` (53 when written; 81
  after the 2026-12-06 test audit), `tests/integration` (11),
  `tests/package/install-upgrade-remove.sh` (18 checks).

## Should fix

- **S1 `LFSCK_DAY` Sunday=0 never matches** (`:134`, `date +%u` is 1-7).
  **Fixed:** `date +%w`, 7 also accepted as Sunday; values 1-6 behave as
  before. Validated as 0-7. Tests: `fsck.bats` (all 6 fail on 1.0.1).
- **S1b fsck without flags; no-op on XFS** (`:140`). **Fixed:** `fsck -p`
  (cron has no terminal; status 1 "corrected" is a warning, 4+ a failure);
  XFS gets `xfs_repair -n` (read-only check). Btrfs: `fsck.btrfs` is still a
  no-op (consider C4).
- **S2 Validation fails through the forced command** (`:259`, `:262`, RB-3).
  **Verified (lab):** `ssh host true` and `ssh host which rdiff-backup` both
  start `rdiff-backup server`, which dies with "Truncated header", exit 1;
  so 1.0.1 fails every correctly secured host. **Fixed:** `rdiff-backup
  --api-version 201 --remote-schema "<same schema>" test user@host::/`,
  **Verified (lab)** "Server OK" through `restrict,from=,command=`. Schema now
  has `-o BatchMode=yes`. Tests: `validate.bats` first test, integration.
- **S3 `LUUID` not validated** (`:162`). **Fixed:** required, format
  `^[A-Za-z0-9-]+$`, device must exist (`blkid -U`). The placeholder fails.
- **S4 `RAGE` leaks between jobs** (`:353-354`). **Fixed:** reset per job to
  the main configuration's `RAGE` if it has one (so a global default some
  operator may rely on keeps working), otherwise unset. Tests: `run.bats` (1
  fails on 1.0.1 for the right reason, 1 for the device reason).
- **S5 "No jobs" check can't fire** (`:173`, string `<` on `ls` output).
  **Fixed:** counts `*conf` files. Test: `validate.bats`.
- **S6 `--exclude-if-present ${LMOUNTPOINT}`** (`:291`). It takes a file
  name; **Verified (lab):** accepted, no effect. **Fixed:** `--exclude
  ${LMOUNTPOINT}` (the intent: don't recurse into the mounted volume when the
  backup server backs itself up).
- **S7 cron's PATH** (new). cronie runs `cron.d` jobs with `PATH=/usr/bin:/bin`,
  and 1.0.1 used `/sbin/fsck` by path only. **Inferred** from cronie's
  default; **fixed** by appending the sbin directories to PATH in `main`.
- **S8 `which` noise and dependency.** **Fixed:** `command -v`; validation
  also checks `ssh`, `mount`, `umount`, `findmnt`, `blkid`.
- **S9 Spec** (`ozo-rdiff-backup.spec`). **Fixed:** `License: GPL-2.0-only`,
  `URL`, `%license LICENSE`, `%doc`, `Requires` (bash, coreutils, cronie,
  crontabs, openssh-clients, `rdiff-backup >= 2.2`, util-linux), macros and
  `install -D -m`, `%dir %attr(0700) /srv/ozo-rdiff` instead of `%post`,
  `%dir %attr(0750) /etc/ozo-rdiff-backup.conf.d`, example file
  `%config(noreplace)`, script 0755 (was 0700; nothing relies on that),
  `%changelog`. Package test: 1.0.1 → 1.0.2 upgrade keeps edited main config,
  cron schedule and job file; remove leaves `.rpmsave`; 18/18 PASS (EL10
  container); fresh install PASS on EL9 container.
- **S10 `ozo-rpmbuild.sh`** (`:1`, `:5`, `:8`, `:18`, `:40`, `:50`, C-1).
  **Fixed:** shebang, `set -euo pipefail`, `OSRELE`/dist from
  `rpm -E` at runtime (RPM name was wrong on any host whose dist isn't
  `.el10`), `mktemp -d` with `trap` cleanup, `[[ -f "$SPECPATH/" ]]` gone,
  works from any directory and from an extracted tarball (no `.git`; it
  copies from its own directory), checks the spec Version matches, lints the
  binary RPM too (with `--file` rpmlintrc, so rpmlint 1.x and 2.x both work),
  passes `_topdir` explicitly; `OZO_RPMBUILD_TOPDIR` overrides `/srv/rpmbuild`.
  Signing (`rpm --addsign`) unchanged; lab builds stubbed it with a PATH
  wrapper. Built on EL10 (lab) and EL9 (container): 0 rpmlint errors.
  **Behaviour change for the human:** a binary-RPM rpmlint error now stops
  the build before signing (1.0.1 only linted the spec).
- **S11 README** conf.d path (`/etc/rdiff-backup.conf.d`) **fixed**; Sunday
  numbering now true; fstab line gains `nosuid,nodev,noexec`;
  `authorized_keys` line gains `restrict,from=` (RB-2, verified in the
  integration test); test commands added; D3 warning at the top.

## Consider

- **C1 systemd service + timer** instead of cron (locking, journal,
  `Persistent=`). Not done: changes the operator's scheduling (cron file is
  `%config(noreplace)`). For the human.
- **C2 Log tag has a space** (`-t "OZO Rdiff-Backup"`): syslog takes the
  identifier only up to the space, so `journalctl -t` can't find these lines;
  they show as `logger[pid]: OZO Rdiff-Backup: ...` and need `journalctl -g`.
  **Verified (lab).** Changing the tag would break operators' filters, so
  left as is; for the human.
- **C3 Staleness monitoring:** report each host's last successful backup time
  (`rdiff-backup list increments`) for alerting. Not done (feature).
- **C4 Btrfs:** `fsck.btrfs` does nothing; `btrfs scrub` would be the check.
- **C5 Backup exit status:** any non-zero rdiff-backup status (including 2,
  warnings only, and 8, file warnings) still fails the job, as in 1.0.1.
  Consider treating warnings as success with a log line once real-world
  warnings are known.
- **C6 rpmlint warnings left:** `no-%check-section`, `invalid-url Source0`,
  `no-manual-page-for-binary`, and on EL9 `invalid-license GPL-2.0-only`
  (rpmlint 1.11 predates SPDX). Harmless.

## Security items (PaulBlart) status

| ID | Status | Where, test |
|---|---|---|
| RB-1 | **Fixed** | `umask 077` (`main`); mount `-o nosuid,nodev,noexec`; `chmod 0700` volume root, backup, restore (`ozo-secure-volume`). rdiff-backup gives the per-host directory the remote root's mode (0755), **Verified (lab)**; the 0700 parents keep local users out (integration: `nobody` can't read a world-readable backed-up file; mount options recorded during each backup). |
| RB-2 | **Fixed (doc), Commela to polish** | README `restrict,from="<server>",command="rdiff-backup server --restrict-mode read-only"`; the integration test installs exactly that. `--restrict-path` exists in 2.2.6 (`rdiff-backup server --help`), but backing up `/` makes it pointless here. |
| RB-3 | **Fixed** | S2. |
| RB-4 | **Fixed** | M1, M4. |
| RB-5 | **Fixed** | `ozo-check-config-file`: regular file, owner root (or the running user, for tests), not group/other-writable; refused files are logged and the run exits 1; `%dir 0750` conf.d; `RAGE` reset per job. A `KEY=value` parser instead of `source` is a design change, not done. |
| RB-6 | **Fixed** | Arrays and quoting throughout; `RHOSTFQDN` `^[A-Za-z0-9_]([A-Za-z0-9_.-]*[A-Za-z0-9_])?$` without `..`; `RHOSTUSER`; `RSSHPORT` 1-65535; `RAGE` positive integer. No `set -f` needed: `read -a` and arrays never glob. |
| RB-7 | **Done (D5, 2026-12-07, 1.1.0)** | Proposal below; built as the `ozo-rdiff-reader` wrapper and `RHOST_SERVER_COMMAND`. See KNOWLEDGE.md, "Non-root reader". |
| C-1 | **Fixed** | S10 (`mktemp -d`; no `git archive`, because the human builds from an extracted tarball). |
| C-3 | **Fixed** | S9. |

### RB-7 proposal (not implemented)

Keep root as the remote reader by default. Optional hardening, if the human
wants it: a dedicated `ozo-rdiff` login on each remote whose forced command
starts the read-only server with only `CAP_DAC_READ_SEARCH`, through a
root-owned wrapper using `setpriv --inh-caps=+dac_read_search
--ambient-caps=+dac_read_search`, reached by a sudoers rule limited to that one
wrapper. Gains: a flaw in the forced-command path lands as a non-root user.
Costs: per-host setup, file ownership must still be recorded (rdiff-backup
stores it as metadata, so restores as root still put owners back), and
`CAP_DAC_READ_SEARCH` still reads `/etc/shadow`. Needs a lab trial before
any recommendation. **Unverified.**

## Backwards compatibility: what an existing setup may notice

All checked by the package test or the unit tests unless marked.

- Pruning starts (D3): first run deletes increments older than `RAGE`.
- Config files not owned by root, or group/other-writable, are refused.
- A host file without `RAGE` fails unless the main config sets `RAGE`.
- The volume is mounted `nosuid,nodev,noexec`; the volume root and
  `restore/` become 0700 (non-root users who used `restore/` lose access).
- `RHOSTFQDN` with characters outside letters, digits, `.`, `-`, `_` (for
  example an IPv6 literal, which `user@host::/` couldn't express anyway) is
  refused.
- Logs: tool output now appears in the system log; more lines per run.
- Build host: binary rpmlint errors stop the build (S10).
- Unchanged: file locations, variable names, `*conf` job file matching, cron
  file and schedule (noreplace), backup volume layout
  (`/srv/ozo-rdiff/<LBACKUP_DIRNAME>/<RHOSTFQDN>`), rdiff-backup repository
  format, exit codes 0/1.

## Restore commands (verified in the integration test, for Commela)

```sh
mount UUID=<LUUID> /srv/ozo-rdiff        # as root; the script unmounts after each run
rdiff-backup list increments /srv/ozo-rdiff/backup/<host>/<path>
rdiff-backup restore --at 1D /srv/ozo-rdiff/backup/<host>/<path> /srv/ozo-rdiff/restore/<name>
rdiff-backup restore /srv/ozo-rdiff/backup/<host>/<path> /srv/ozo-rdiff/restore/<name>   # latest
umount /srv/ozo-rdiff
```

`--at` takes an age (`1D`, `2W`) or a date and time. Restore into
`restore/`, then copy back to the host; don't run a restore while a backup
may start (the script's lock doesn't cover manual commands).
