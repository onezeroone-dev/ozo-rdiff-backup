# Knowledge

Labels: **Verified** (observed or tested, with evidence) · **Inferred**
(reasoned, not tested) · **Hypothesis** (to be tested)

Line numbers refer to `ozo-rdiff-backup.sh` version 1.0.1 as read on 2026-12-04.

## Environment and commands

- **No automated test suite exists**, so there is no test command yet. This is
  critical under the global testing standard; see M4 in [PLAN.md](PLAN.md).
  **Verified**: repo file listing 2026-12-04.
- Target platform: AlmaLinux, RHEL and Rocky Linux 9 and 10 from the One Zero
  One repository; Debian packaging "PENDING". `rdiff-backup` itself comes from
  the distribution (EPEL on EL). **Verified**: README.
- Build: `bash ozo-rpmbuild.sh` on an EL build host with `/srv/rpmbuild`,
  `rpmlint`, `rpmbuild` and a signing key. No shebang; `OSRELE=10` hard-coded,
  so the signing path is wrong on EL9. **Verified** (code); EL9 effect **Inferred**.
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
- Logging: `logger -p local0.<level> -t "OZO Rdiff-Backup"`, messages prefixed
  with the host FQDN. **Verified**: lines 24–34.
- RPM: `Requires: bash` only; `/etc/ozo-rdiff-backup.conf` and the cron file
  are `%config(noreplace)`; `/srv/ozo-rdiff` is created in `%post` with
  `[[ ]]`, not owned in `%files`; `License: GPL` while LICENSE is GPL v2.
  **Verified**: spec.

## Pitfalls and fixes

Found by reading; none reproduced yet. Each is confirmed or rejected in M2.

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
