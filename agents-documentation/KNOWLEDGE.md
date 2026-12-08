# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

Line numbers refer to `ozo-rdiff-backup.sh` version 1.0.1 as read on 2026-12-04.

## Environment and commands

- Shared Linux pitfalls (journald tags with spaces, libvirt after install, SSH `restrict` and host keys): `~/Git/Orchestrator/claude/knowledge/linux-pitfalls.md`.

- **Tests (2026-12-06):** run on a Linux machine with `bats`, `bats-support`,
  `bats-assert` and `shellcheck` (the OZO Linux Lab VMs have them; sync with
  `sh ~/Git/Orchestrator/claude/labs/ozo-lab-sync.sh ~/Git/Orchestrator/ozo-rdiff-backup ozo-lab-alma10`):
  - Unit (no root, network or block devices): `bats tests/unit` (90 since
    2.0.0, of which 10 in `rpmbuild.bats` test `ozo-rpmbuild.sh` with stubs
    and 7 in `server-command.bats` test `RHOST_SERVER_COMMAND` and the
    wrapper). Without `shellcheck` the four `shellcheck.bats` tests fail
    (they don't skip).
    `stub_stat_owner UID FILE` (`test_helper.bash`) fakes a file's owner for
    the "not owned by root" check, which otherwise accepts the running user.
  - Integration (root, lab only; adds and removes one forced-command key on
    the remote): `OZO_RDIFF_INTEGRATION=1 bats tests/integration` (22: 11 in
    `backup-restore.bats`, 11 in `non-root-reader.bats`, which also adds and
    removes a user `ozotest-rb-it-<id>`, its wrapper in `/usr/local/libexec`
    and its `/etc/sudoers.d` file on the remote; the remote needs `sudo`,
    `setpriv`, `setfacl` and `setfattr`, and `getfacl`/`getfattr` are needed
    on both ends);
    `OZO_IT_REMOTE` picks the remote (default `ozo-lab-debian13`; use
    `ozo-lab-alma10` when running on Debian). Opted in but not root: every
    test fails (not skips). Run the whole file, never `-f`: the tests share
    one volume in order. Lab resources are named `ozotest-rb-it-*`.
  - Package: `tests/package/install-upgrade-remove.sh` inside a throwaway EL
    container with `/pkgs/old.rpm` and `/pkgs/new.rpm` (command in its header).
    End to end on the Alma VM (needs a git clone, because the lab sync sends
    no `.git`):
    `git clone https://github.com/onezeroone-dev/ozo-rdiff-backup.git /var/tmp/ozotest-rb-git`
    then `OZO_RDIFF_GIT_DIR=/var/tmp/ozotest-rb-git bash tests/package/run-package-test.sh`
    (builds old.rpm from `v1.0.1` with `build-old-rpm.sh`: `git archive` as
    Source0 and `rpmbuild -bb` on the old spec in a scratch `_topdir`; builds
    new.rpm unsigned with `ozo-rpmbuild.sh`; runs EL10 and EL9 containers).
    Since 2.0.1 it first gives new.rpm's build tree a group-writable default
    ACL (`setfacl -d -m u::rwx,g::rwx,o::rx`) as a regression test for the
    2.0.0 bug: a default ACL overrides rpmbuild's umask 022, and without
    `%defattr(-,root,root,0755)` the doc and licence directories were packaged
    0775 (rpmlint `non-standard-dir-perm`, an error that stops
    `ozo-rpmbuild.sh`; `install-upgrade-remove.sh` also checks both modes).
    So the runner needs `setfacl` (the `acl` package) and a filesystem with
    ACLs under `/var/tmp`. **Verified** by Linny on
    ozo-lab-alma10, 2026-12-07: fails on the 2.0.0 spec (rc=64), passes on 2.0.1.
    Contesta confirmed 2026-12-07: the 2.0.0 spec and a 2.0.1 spec with only
    `%defattr` removed both give rc=64, and the container checks fail on
    their own when rpmlint is skipped.
    The human's build hosts really do have such an ACL, on purpose (group
    `rpmbuild` shares `/srv/rpmbuild`): **Verified** with `getfacl`
    2026-12-07. Team standard: `claude/knowledge/linux-pitfalls.md`.
    `v1.0.1` and `02f9546` have the same blobs; they're LF in git (a CR seen
    on Windows comes from `core.autocrlf`, which the helper turns off).
  - `OZO_RDIFF_SCRIPT=<path>` runs the unit or integration suite against
    another copy of the script (used to show tests fail on 1.0.1).
  **Verified** 2026-12-06.
- **Test builds of the RPM** (the `ozo-rpmbuild.sh` switches are the same in
  ozo-znap-and-zhip, ozo-rdiff-backup, ozo-mariadb-backup and
  ozo-virt-install since 2026-12-06):
  `OZO_RPMBUILD_TOPDIR=<scratch dir> OZO_RPMBUILD_NOSIGN=1 bash ozo-rpmbuild.sh`
  builds unsigned in a scratch tree. The script always passes
  `--define "_topdir <tree>"` (default `/srv/rpmbuild`, which is also what the
  build hosts' `~/.rpmmacros` sets, from `ozo-rpmbuild/.rpmmacros`), creates
  `SOURCES` and `SPECS` if missing, finds its files next to itself, and names
  the RPM it signs with `rpm -E %{?dist}`. Only the exact value `1` skips
  signing. With neither variable set (the build hosts) it lints, builds the
  SRPM and RPM, and signs, as before. **Verified** 2026-12-06: stub unit tests
  (`tests/unit/*rpmbuild.bats`) on both lab VMs, and unsigned builds of all
  four on `ozo-lab-alma10` (EL10). Signing on the real build hosts: not run.
- Target platform: AlmaLinux, RHEL and Rocky Linux 9 and 10 from the One Zero
  One repository; Debian packaging "PENDING". `rdiff-backup` itself comes from
  the distribution (EPEL on EL). **Verified**: README.
- Build: `bash ozo-rpmbuild.sh` on an EL build host with `/srv/rpmbuild`
  (or `OZO_RPMBUILD_TOPDIR`), `rpmlint`, `rpmbuild` and a signing key. Since
  2.0.0 it finds its files next to itself, reads the EL release and dist from
  `rpm -E`, refuses a spec/script version mismatch, and lints the binary RPM
  with `ozo-rdiff-backup.rpmlintrc` before signing. **Verified** (EL10 lab,
  EL9 container) 2026-12-06. (1.0.1 hard-coded `OSRELE=10`.)
- The spec is duplicated identically in `~/Git/Orchestrator/ozo-rpmbuild/SPECS/`.
  **Verified**: `diff` on 2026-12-04.
- Workstation tooling: `shellcheck`, `bats`, `rpmlint`, `rpmbuild`, Docker are
  not on the Git Bash PATH; WSL Debian 13 (trixie) has none of them.
  **Verified**: `command -v` checks on 2026-12-04.

## Architecture and key facts

- Runs as root from `/etc/cron.d/ozo-rdiff-backup` daily at 06:00 on the
  backup server. Global settings in `/etc/ozo-rdiff-backup.conf`; one job per
  `*conf` file in `/etc/ozo-rdiff-backup.conf.d`, all `source`d as Bash.
  **Verified**: cron file, lines 340–356, 410–413.
- Flow: validate (which mounts and unmounts the volume as a test), mount
  `UUID=${LUUID}` on `/srv/ozo-rdiff`, for each host validate then back up to
  `/srv/ozo-rdiff/<LBACKUP_DIRNAME>/<RHOSTFQDN>` and prune, unmount, then `fsck`
  on `LFSCK_DAY`. **Verified**: lines 333–405.
- Pull over SSH with the 2.2-style CLI: `rdiff-backup ... --remote-schema "ssh
  -C -p PORT {h} rdiff-backup server --restrict-mode read-only" backup ...
  user@host::/ <dir>`. The README pairs this with a forced `command=` in the
  remote root's `authorized_keys`, so the key can only start a read-only
  server. **Verified**: line 291, README lines 92–94.
- Selection: includes and excludes are built from comma lists into
  `--include A --include B ... --exclude / --exclude X` (lines 229–245).
  **Verified** (code).
- Logging: `logger -p local0.<level> -t ozo-rdiff-backup` (D4, 2026-12-07), messages prefixed
  with the host FQDN. **Verified**: lines 24–34.
- RPM: `Requires: bash` only; `/etc/ozo-rdiff-backup.conf` and the cron file
  are `%config(noreplace)`; `/srv/ozo-rdiff` is created in `%post` with
  `[[ ]]`, not owned in `%files`; `License: GPL` while LICENSE is GPL v2.
  **Verified**: spec.

## Facts confirmed in the lab (rdiff-backup 2.2.6, 2026-12-06)

- Selection is first-match: `--include /var` before `--exclude
  /var/lib/mysql` backs up `/var/lib/mysql`. An include deeper than an
  exclude works (`--include /var/www --exclude /var`). 2.0.0 sorts options
  deepest first, exclude before include on ties. **Verified.**
- `--force` is a global option: `rdiff-backup --force remove increments ...`;
  after the action it's "unrecognized arguments". **Verified.**
- `remove increments` with nothing old enough exits **2** (warning). Exit
  status is a bit mask: 1 error, 2 warning, 4 file error, 8 file warning.
  **Verified** (2); bit meanings from rdiff-backup's docs, **Inferred**.
- Under a forced `command="rdiff-backup server ..."`, `ssh host true` fails
  ("Truncated header"); `rdiff-backup --remote-schema "<schema>" test
  user@host::/` prints "Server OK". **Verified.**
- `--current-time <epoch>` (global) fakes the time for backup and remove;
  the integration test uses it through a PATH wrapper. **Verified.**
- `--api-version 201` silences "Server will be called with deprecated
  command line interface" and works through the forced command. **Verified.**
- `list increments <repo>` lists only the repository root's increments
  (often 1); list a file inside to see its history. **Verified.**
- The per-host mirror directory gets the remote `/`'s mode (0755) whatever
  the local umask; only its 0700 parents keep local users out. **Verified.**
- 1.0.1 and earlier used `logger -t "OZO Rdiff-Backup"`: the space ends the
  syslog identifier, so `journalctl -t` didn't find the lines. **Verified.**
  Renamed to `ozo-rdiff-backup` in D4; `journalctl -t ozo-rdiff-backup` works
  (the integration journal test uses it).
- rpmlint 1.11 (EL9) has `--file` but not `-r` or `--ignore-unused-rpmlintrc`,
  wants `Requires: cron` (nothing on EL provides it); rpmlint 2.8 (EL10)
  wants `Requires: crontabs` and errors on unused filters. **Verified.**

## Pitfalls and fixes

Found by reading on 2026-12-04; all confirmed and fixed in 2.0.0 (then numbered 1.0.2; see
[REVIEW-2026-12-06-CODE.md](REVIEW-2026-12-06-CODE.md)). Kept as history.

- **Pitfall for future edits:** don't feed the job list to a `while read`
  loop on stdin: `ssh` and `rdiff-backup` read stdin and swallow the
  remaining jobs. 2.0.0 uses `mapfile` and runs every tool with
  `< /dev/null` (`ozo-run`). A unit test guards it.
- Python `open(...).write` on Windows writes CRLF unless `newline=''` is
  given; it hit two test files this cycle (caught by the lab sync's CR
  warning). Use `newline=''` or check with `grep -c $'\r'`.

- Pruning never runs: the count is `list increments | head -n -1 | tail -n -1
  | wc -l`, which is at most 1, and it's compared to `RAGE` as a string
  (line 313). Old increments are never removed and the volume grows without
  limit. The comparison isn't needed: `remove increments --older-than` is
  already a no-op when nothing is old enough. **Verified** (code); effect **Inferred**.
- `LFSCK_DAY` is documented as Sunday=0 (README and conf), but the script
  compares with `date +%u` (Monday=1 to Sunday=7), so 0 never matches.
  **Verified**: line 134.
- `fsck UUID=...` runs without `-n`, `-p` or `-y` (line 140), and on XFS (the
  README's example) `fsck` does nothing. **Verified** (code); XFS behaviour
  **Inferred**.
- If a previous run died with the volume mounted, `ozo-mount-uuid` treats
  "already mounted" as an error (lines 51–55), so every later run fails until
  someone unmounts by hand. **Verified** (code).
- Errors are hidden: the program loop's output goes to `/dev/null` (line 417),
  so `rdiff-backup` and `ssh` errors never reach the journal; a missing
  `/etc/ozo-rdiff-backup.conf` logs an error but returns success (lines 399–402).
  **Verified**.
- `LUUID` isn't in the validated variables (line 162), and the shipped
  placeholder `xxxxxxxx-...` passes. `RAGE` isn't unset between jobs (line 353),
  so one host's value leaks into the next. **Verified**.
- `[[ "$(ls ${LCONF_DIR})" < "1" ]]` (line 173) compares file names as
  strings; with the shipped `.example` file present it can never detect "no
  jobs". **Verified**.
- `--exclude-if-present ${LMOUNTPOINT}` (line 291) takes a file name to look
  for inside directories, not a path to exclude. **Inferred** from rdiff-backup
  option semantics; confirm.
- README says job files go in `/etc/rdiff-backup.conf.d` (README line 60); the
  script reads `/etc/ozo-rdiff-backup.conf.d`. **Verified**.

## Non-root reader (RB-7, lab trial 2026-12-07)

Lab: backup server `ozo-lab-alma10`, remote `ozo-lab-debian13` (ext4), and
the reverse (remote AlmaLinux 10, XFS, SELinux enforcing); rdiff-backup 2.2.6
at both ends; root and non-root backups of the same tree compared through
the metadata files (`mirror_metadata`, `access_control_lists`,
`extended_attributes`) and `diff -r` of the mirrors.

- **What B does and doesn't protect (PaulBlart R2, 2026-12-07):** the server
  holds no root privileges and the kernel stops it changing files it
  doesn't own (it owns none). It does **not** stop whoever holds the backup
  key from running code as the reader user (R1) and reading everything,
  including credentials (host keys, root's SSH keys, keytabs, database
  passwords) that may lead to more. rdiff-backup's restrict mode does not
  stop a malicious client in either setup.
- **R1, rdiff-backup 2.2.6 unpickles peer data (PaulBlart, High, upstream,
  accepted by the human with documentation, D8):** `pickle.loads` on whatever the peer sends
  (`rdiff_backup/connection.py:318,345,350,356` in 2.2.6, Debian 13 and EPEL
  2.2.6-17.el10_3), before restrict-mode checks. Proven in the lab by
  PaulBlart both ways: a remote's forced-command target gets root code
  execution on the backup server at the next run; the backup key holder
  gets code execution on the remote (root, or the reader user with
  CAP_DAC_READ_SEARCH). **Affected range Verified** (PaulBlart, 2026-12-07,
  reading `connection.py` at each tag): v2.0.0, v2.0.5, v2.2.0, v2.2.5 and
  v2.2.6 all call unrestricted `pickle.loads`; 1.x not checked. 2.2.7
  (2026-10-20) routes the same calls through `RestrictedUnpickler`; its logic
  run on its own refused the `__reduce__` payload (`posix.system not
  allowed`), but no end-to-end 2.2.7 session was tested and the allow-list
  wasn't audited for gadget chains; interoperability bugs #1131, #1133 are
  open. Private upstream report drafted for the human to send:
  `~/Git/Orchestrator/claude/global-projects/ozo-systems-automation/private/rdiff-backup-upstream-report.md`
  (private repo; never copy the proof of concept into this public repo).
- **R3 (2026-12-07):** the reader user's home, `.ssh` and `authorized_keys`
  are root:root 0755/0755/0644 (`useradd --no-create-home`, then
  `install -d -o root`), and the wrapper sets `PYTHONNOUSERSITE=1` through
  `/usr/bin/env` *after* `setpriv --reset-env` (which clears the
  environment, leaving only HOME, LOGNAME, PATH, SHELL, USER: **Verified**
  on Debian 13). sshd `StrictModes yes` (both VMs) accepts the root-owned
  files, and the read-only server needs no writable home: **Verified** by
  the integration suite (backups succeed in both directions). The integration
  test "can't change its own key line" fails with the old user-owned steps.
- **Two designs tried.** (A) forced command `sudo -n <wrapper>`, the wrapper
  execs `rdiff-backup server --restrict-mode read-only` as root. (B) the same,
  but the wrapper runs `setpriv --reuid --regid --clear-groups --reset-env
  --inh-caps/--ambient-caps/--bounding-set=-all,+dac_read_search
  --no-new-privs`. A: identical to a root backup (it is root). B: identical
  content, owners, modes, sizes, checksums, hard links, POSIX ACLs, `user.`
  and `security.` xattrs (file capabilities too); **only `trusted.` xattrs
  are missing** (the kernel needs CAP_SYS_ADMIN to list or read them). On
  XFS, root also sees `trusted.SGI_ACL_FILE`/`SGI_ACL_DEFAULT`, XFS's raw copy
  of POSIX ACLs that are captured anyway. **Verified.** B chosen (ships as
  `ozo-rdiff-reader`); A adds little over the root login because the server
  is still full root. Considered, not tried: pam_cap ambient caps for the
  login (sshd PAM edits; the cap goes to the whole session); recursive ACLs
  or groups (change the data, miss new files).
- B's process: CapEff, CapAmb, CapBnd `0000000000000004`, NoNewPrivs 1;
  reads `/etc/shadow`, lists mode-0000 directories; can't create, touch or
  chmod root-owned files. **Verified** (integration).
- rdiff-backup as a non-root source chmods only files it owns
  (`backup.py`: `chmod 0o400` only when `isowner()`), so B changes nothing
  on the remote. **Verified** (code; no metadata diffs).
- **Pitfall:** a non-root reader started *without* the wrapper (plain
  `rdiff-backup server`) skips every file it can't read and the backup still
  **exits 0**; files already in the mirror are dropped from it. Seen with
  1.0.2 against a key line without `command=` (the last
  `non-root-reader.bats` test, run on the old script). The README tells
  operators to check that `etc/shadow` is in the backup. **Verified.**
- `RHOST_SERVER_COMMAND` is ignored when the key has a forced command (sshd
  runs `command=` instead), so 1.0.2 already worked with the forced-command
  wrapper: all of `non-root-reader.bats` passed on 1.0.2 except the
  no-forced-command test. The setting is defence in depth and states intent;
  the unit tests for it fail on 1.0.2. **Verified.**
- sshd runs a forced command through the user's login shell, so the user
  needs `/bin/sh`, not `nologin`. Password `*` rather than `!`, so key logins
  work on sshd without PAM (**Inferred** from sshd's locked-account check;
  the lab uses PAM). In sudoers, a command with no arguments listed allows
  *any* arguments; `""` allows none (**Verified**: `--version` refused).
  `install -d` of `.ssh` under `/var/lib/<user>` got `ssh_home_t` on
  AlmaLinux 10 (`restorecon` kept in the README anyway). Debian 13's
  `Defaults use_pty` doesn't matter here (no terminal). **Verified.**
- `setpriv --reset-env` needs util-linux 2.36 (EL9 has 2.37, Debian 11
  2.36.1); ambient capabilities need kernel 4.3. **Inferred**; lab has
  2.40.2 (Alma) and 2.41.5 (Debian). EL8 (2.32) would need the wrapper
  without `--reset-env`; untested.

## Developed expertise

- Trust model: root on the backup server holds a key that can run a read-only
  `rdiff-backup` server as root on each remote host. That's a good start, but
  the README's `authorized_keys` line lacks `restrict` and `from=`, and a
  compromised backup server can still read every file on every host,
  including `/etc/shadow` and private keys. **Inferred**; for PaulBlart.
- When the volume is mounted, the 0700 mode of `/srv/ozo-rdiff` is hidden by
  the mounted filesystem's root directory mode, so backed-up data may be
  reachable by local users on the backup server. **Hypothesis**: check modes
  after mount in the test VM.

## Hypotheses to test

Both settled 2026-12-06 (true; fixed in 2.0.0, then numbered 1.0.2). Kept as history.

- With rdiff-backup's first-match selection, `--include /var` before
  `--exclude /var/lib/mysql` means `/var/lib/mysql` **is** backed up, and any
  per-host exclude (appended after `--exclude /`) has no effect. **Hypothesis**:
  test with a small tree and `rdiff-backup backup` locally.
- The validation calls `ssh host true` and `ssh host which rdiff-backup`
  (lines 258–262) can't work against the README's forced `command=`, which
  replaces them with `rdiff-backup server`. **Hypothesis**: test in the VM;
  if true, validation fails for every correctly secured host.

## How `ozo-rpmbuild.sh` is used (the human, 2026-12-06)

- `ozo-rpmbuild.sh` is meant to be run on **each** RPMBuild VM (`OZO AlmaLinux 9
  RPMBuild` and `OZO AlmaLinux 10 RPMBuild`) to produce the RPM for that OS
  version. The packages are all `noarch`, so the OS version barely matters;
  building on each OS establishes the practice of building an RPM on a
  representative OS (the human, 2026-12-06).
- The human thinks they **download and extract the release `.tar.gz` from
  GitHub by hand** on the build host, then run the script from the extracted
  tree. **Unverified**: to check together with the human.
  The script itself only copies files from the current directory; it doesn't
  download anything.
- Consequences for changes to the script: it must work from an extracted
  release tarball, **with no `.git` directory** (so not `git archive`), and on
  both EL9 and EL10 (so `OSRELE`, hard-coded to 10 today, must be **determined at
  runtime**, for example from `rpm -E %{rhel}`; the human, 2026-12-06). Keep the human's steps working; if a change
  would alter them, raise it with the human first.
