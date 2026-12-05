# OZO Rdiff Backup: onboarding plan (variant 1)

Author: Linny (Senior Server Engineer), 2026-12-04. Status: draft, awaiting the
human's approval.

Scope: get the team from "never seen it" to "understood, reviewed, documented
and tested". This plan does not fix bugs; fixes follow in their own plan once
the human has read the review.

## 1. Read and understand (M1)

Done in a first pass on 2026-12-04; results in `../KNOWLEDGE.md`.

1. Read `README.md`, `ozo-rdiff-backup.sh`, the spec, cron file, both config
   files, `ozo-rpmbuild.sh`, `CHANGELOG.md`, `LICENSE`. Done.
2. Compare the spec with `ozo-rpmbuild/SPECS/ozo-rdiff-backup.spec`. Done:
   identical.
3. Still to do: read the rdiff-backup documentation on file selection,
   `--exclude-if-present` and server restrict modes, and fsck(8) and
   fsck.xfs(8), to settle the hypotheses in KNOWLEDGE.md.
4. Ask the human the open questions in `../STATUS.md`.

Exit: the hypotheses M2 depends on are confirmed or rejected.

## 2. Initial code review (M2), by Linny

### 2.1 Method

On a Linux machine chosen with the human (section 4.3), never on a production
backup server.

- `shellcheck -s bash ozo-rdiff-backup.sh` and `shellcheck -s bash ozo-rpmbuild.sh`.
- `rpmlint ozo-rdiff-backup.spec`; build in throwaway AlmaLinux 9 and 10 and
  `rpmlint` the binary RPM.
- Read for: error handling and exit codes; restore path; scheduling (cron vs a
  systemd timer, locking, recovery after a crash leaves the volume mounted);
  logging; retention; selection order; `fsck` behaviour per filesystem;
  quoting; FHS and packaging policy.

### 2.2 Output

A review in `agents-documentation/`, each finding with file and line, what's
wrong, why, and the fix, grouped **must fix**, **should fix**, **consider**.

### 2.3 Preliminary findings from reading (to confirm in M2)

**Must fix**

- Increment pruning never runs (line 313): unbounded growth of the backup volume.
- Likely selection-order bug: `/var/lib/mysql` and per-host excludes probably
  aren't excluded (hypothesis in KNOWLEDGE.md). Live database files copied
  mid-write are not a usable backup.
- A crash that leaves the volume mounted blocks every later run.
- Failures are hidden: tool output discarded; missing main config returns
  success.
- No documented or tested restore path.
- No automated tests (section 4).

**Should fix**

- `LFSCK_DAY` Sunday=0 vs `date +%u`; `fsck` without non-interactive flags and
  no-op on XFS.
- Validation via `ssh host true` probably conflicts with the forced command.
- `LUUID` not validated; `RAGE` leaks between jobs; "no jobs" check can't fire.
- `--exclude-if-present` misused for the mount point.
- Spec: `Requires` lacks `rdiff-backup`, `openssh-clients`, `util-linux`,
  `cronie` and `which`; `/srv/ozo-rdiff` should be a `%dir` in `%files` rather
  than made in `%post`; no `%license`; SPDX licence tag (Lawra).
- `ozo-rpmbuild.sh`: no shebang; `OSRELE` hard-coded; `[[ -f "$SPECPATH/" ]]`.
- README: wrong conf.d path; Sunday=0.

**Consider**

- A systemd service and timer instead of cron; a timer won't start a second
  copy while one is running.
- Mounting with `x-systemd.automount` or a mount unit rather than hand-rolled
  mount checks.
- Report each host's last successful backup time (for example from
  `list increments`) so monitoring can alert on staleness.

### 2.4 Security, for PaulBlart

Root-to-root SSH from the backup server, restricted to a read-only
`rdiff-backup` server by a forced command. Ask PaulBlart to review the
`authorized_keys` options (`restrict`, `from=`), whether a non-root reader
with targeted capabilities is practical, the permissions of backed-up data on
the backup volume, and that config files are `source`d as root.

## 3. Comments and documentation pass with Commela (M3)

After M2.

- Commela reviews comments against the OZO house style.
- README: fix the conf.d path and day numbering; add a **Restore** section
  (`rdiff-backup list increments`, `rdiff-backup restore --at <time>` into
  `/srv/ozo-rdiff/restore`, then copying back); a **Monitoring** section; the
  test command from M4; credits from `agents-documentation/README.md`.
- Lawra checks the licence tag and credits wording.

## 4. Automated test suite (M4): CRITICAL, missing today

### 4.1 Unit tests (any Linux dev machine; no network, no block devices)

- **Bats** (`bats-core`, `bats-support`, `bats-assert`) and **`shellcheck`**.
- Stubs on a prepended `PATH`: `rdiff-backup`, `ssh`, `mount`, `umount`,
  `readlink`, `fsck`, `logger`, `which`, `date`. Each records arguments and
  returns canned output.
- Backwards-compatible testability changes, made in the fix plan: allow
  `LCONF_DIR`, `LMOUNTPOINT` and `CONFIGURATION` to be overridden by
  environment for tests (defaults unchanged), and wrap the main block in a
  `main` function so Bats can `source` the functions.
- First tests (each fails on today's code): pruning calls `remove increments`
  with `--older-than ${RAGE}D`; the selection arguments put specific excludes
  before broad includes; `LFSCK_DAY=0` runs on Sunday; an already-mounted
  volume doesn't block the run; a failed `rdiff-backup` gives exit 1 and an
  `err` log line.

### 4.2 Package tests

Build and run install, upgrade (from the 1.0.1 RPM) and remove in throwaway
AlmaLinux 9 and 10; `rpmlint` both; check `%config(noreplace)` files survive
an upgrade.

### 4.3 Integration and restore tests (separate, run only when asked)

A throwaway AlmaLinux VM with a loop-device filesystem (so it has a UUID) as
the backup volume and SSH to localhost (or a second VM) as the remote host,
with the README's forced command in place. Run several cycles with faked
dates, check retention, then **restore** a file and a directory at an older
increment and compare checksums.

Where to run (the human chooses): a throwaway Hyper-V VM; a container for unit
and package tests (none installed today); or WSL Debian 13 with
`apt install bats shellcheck` for unit tests only.

### 4.4 Contesta

Once the suite is meant to be complete, Contesta runs and audits it.

## Teammates

- **PaulBlart**: section 2.4.
- **Commela**: section 3.
- **Lawra**: licence tag and credits.
- **Contesta**: section 4.4, once the suite is complete.
