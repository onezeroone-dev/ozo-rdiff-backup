# Security review: ozo-rdiff-backup (2026-12-06)

Reviewer: PaulBlart. Branch `development`, script version 1.0.1. Reading-only
review; no lab machines used. Line numbers refer to `ozo-rdiff-backup.sh`
unless another file is named.

## Scope and method

- Read in full: `ozo-rdiff-backup.sh`, `ozo-rdiff-backup` (cron),
  `ozo-rdiff-backup.conf`, `ozo-rdiff-remote-host.conf.example`,
  `ozo-rdiff-backup.spec`, `ozo-rpmbuild.sh`, `README.md`,
  `agents-documentation/KNOWLEDGE.md`, the onboarding plan's section 2.4.
- Ran: `shellcheck` 0.10.0 (WSL Debian), `-S warning`: exit 1 (SC2071 line
  173, SC2045 line 351, SC2046 line 110, SC1090 sourcing).
- Ran: `git log --all -p` grep for secrets: nothing. gitleaks not installed.
- Ran: `gh api .../private-vulnerability-reporting`: `false`; no `SECURITY.md`.
- Not checked: rdiff-backup's exact 2.2 `server` options and `test` action
  (from memory, marked below); rdiff-backup CVEs (version comes from EPEL or
  Debian and isn't pinned here); modes on a real mounted volume.

## Threat model

- **Assets:** a full copy of `/etc`, `/home`, `/root`, `/var` of every remote
  host (shadow hashes, SSH host and user keys, TLS keys, database files, mail),
  on one volume; root on every remote host.
- **Trust today:** root on the backup server has a key into root on each
  remote host, limited (if the README is followed) by a forced command that
  starts a read-only `rdiff-backup` server.
- **Attackers:** (1) root on the backup server or a thief of its key; (2) an
  unprivileged local user on the backup server; (3) root on one remote host
  (can it hurt the server or other hosts?); (4) a local user on the build host.
- **Strengths:** pull model (remotes can't delete their history), read-only
  restrict mode, `--exclude-device-files`. For attacker (3): the server only
  ever reads from the remote, and rdiff-backup writes into the per-host
  directory. I found no path from a malicious remote to code execution on the
  server in this script; that depends on rdiff-backup's own handling of
  hostile file names and metadata (not reviewed; keep it patched).

## Findings

### RB-1 High: the backed-up data is exposed to local users on the backup server, including setuid binaries

- **Where:** lines 66 (`mount UUID=${LUUID} "${LMOUNTPOINT}"`, no options),
  69 (`mkdir -p` with root's umask, 0755), 249 (`mkdir -p` per host); spec
  `%post` sets 0700 on `/srv/ozo-rdiff`, which the mount hides.
- **Weakness:** CWE-732 (incorrect permissions), CWE-276.
- **Attack:** rdiff-backup running as root keeps each file's original mode
  and numeric owner. Once the volume is mounted, the 0700 of the empty mount
  point no longer applies; the volume's own root directory and the 0755
  `backup/<host>/` directories do. So a local user on the backup server:
  - reads every world-readable file of every remote, and every file owned by
    their own UID number on any remote (UID 1000 on the server reads UID
    1000's `~/.ssh/id_*` from every remote);
  - runs **setuid-root binaries copied from remotes** (anything in
    `/usr/local`, which is in `RDEF_INCLUDES`). A vulnerable or malicious
    setuid binary on any remote becomes a root escalation on the backup
    server, the host holding root keys to all remotes.
- **Status:** **Inferred** (KNOWLEDGE marks the mode masking as a hypothesis).
  Linny can confirm with `stat` after a mount in the test VM.
- **Fix (this cycle, Linny):** `umask 077` at the top of the script; mount
  with `-o nosuid,nodev,noexec`; after mounting, `chmod 0700` the volume
  root, `backup/` and `restore/`; recommend the same options in the README's
  fstab line. **Compatible:** yes. Restores are done by root anyway; anyone who
  ran binaries straight off the backup volume loses that, which is the point.
- **Test:** stub `mount` and assert `nosuid,nodev,noexec`; assert the
  directory modes after the mount step.

### RB-2 High: the README's `authorized_keys` line leaves forwarding open and doesn't pin the source

- **Where:** README "Remote System(s)": `command="rdiff-backup server --restrict-mode read-only"`.
- **Weakness:** CWE-250 / CWE-284.
- **Attack:** with only `command=`, the key still allows TCP port forwarding,
  agent and X11 forwarding, and a PTY, and works from any address. Whoever
  holds the backup server's key can `ssh -N -L` through every remote to
  services bound to its localhost or its internal network (databases, admin
  panels), and can use the key from anywhere once it's stolen.
- **Fix (this cycle, Commela writes, Linny checks):** document
  `restrict,from="<backup server address>",command="rdiff-backup server --restrict-mode read-only"`.
  Doc-only, so compatible; existing installs keep working until the operator
  edits the line. Confirm with `rdiff-backup server --help` on 2.2 whether
  `--restrict-path` is also wanted (I believe the option exists; unverified).

### RB-3 Medium: validation is incompatible with the forced command, which nudges operators to remove it

- **Where:** lines 259 (`ssh ... true`) and 262 (`ssh ... which rdiff-backup`).
- **Weakness:** CWE-1188-style pressure towards an insecure configuration.
- **Failure:** with the README's forced command, both calls run
  `rdiff-backup server` instead (KNOWLEDGE hypothesis), so validation fails for
  every correctly secured host. The obvious "fix" for an operator is deleting
  `command=`, which turns the key into an unrestricted root shell on that host.
- **Fix (this cycle, Linny):** validate through the same remote schema, for
  example rdiff-backup's own server test action (`rdiff-backup ... test
  server` or similar in 2.2; check the exact syntax), or drop the separate SSH
  checks and rely on the backup command's exit code. **Compatible:** yes, and
  it makes the secure setup the one that works.
- **Test:** stub `ssh` that behaves like a forced command (ignores the
  requested command); assert validation passes. Fails today.

### RB-4 Medium: failures are hidden, and pruning never runs

- **Where:** line 417 (all output to `/dev/null`); lines 399–402 (missing
  config returns success); line 313 (pruning condition can never be true;
  KNOWLEDGE).
- **Weakness:** CWE-778, CWE-400 (unbounded growth).
- **Failure:** the volume fills, every backup then fails, and the journal
  shows little or nothing about why. Availability of backups is the security
  property this tool exists for.
- **Fix (this cycle, Linny):** send command output to the journal; set
  `RETURN=1` when the config is missing; always run
  `remove increments --older-than` (it's a no-op when nothing is old).
  **Compatible:** yes. Pruning starting to work will delete increments older
  than `RAGE` days on existing installs, which is the documented behaviour,
  but say so in the CHANGELOG because some operators may have relied on
  "keeps everything".

### RB-5 Low: configs sourced as root without checks

- **Where:** lines 343 and 356; the spec ships `/etc/ozo-rdiff-backup.conf`
  0644 (fine; it holds no secret) but doesn't own `/etc/ozo-rdiff-backup.conf.d`.
- **Fix (this cycle, Linny):** refuse files not owned by root or writable by
  group or others; `%dir %attr(0750,root,root)` for the directory; iterate
  with a glob; also `unset RAGE` between jobs. **Compatible:** yes for
  correctly installed configs (a lax file is refused with a log line; note in
  CHANGELOG).

### RB-6 Low: unquoted selection lists and host names

- **Where:** lines 244–249 and 291.
- **Weakness:** CWE-88 / CWE-20.
- **Failure:** `--include ${JOB_INCLUDES}` is word-split and **pathname
  expanded on the backup server**: an include or exclude written with `*`
  (rdiff-backup supports globs) expands against the server's own filesystem,
  so the selection silently differs from what was configured. An exclusion
  meant to keep secrets out of the backup can quietly stop working. A
  `RHOSTFQDN` with `/`, `..`, `::` or a leading `-` changes the local path or
  the remote spec. Configs are root-owned, so same-trust.
- **Fix (this cycle, Linny):** build the arguments in a Bash array, quote,
  `set -f` around selection handling, validate `RHOSTFQDN` as a hostname and
  `RSSHPORT` as a number. **Compatible:** yes for valid configs.

### RB-7 Low (design change for the human): root as the remote reader

- A full-system backup has to read everything, so a non-root reader gains
  little: it needs `CAP_DAC_READ_SEARCH` (granted via a sudo rule or
  `setpriv`), which can still read `/etc/shadow`. The gain is that a flaw in
  the forced-command path would land as a non-root user rather than root.
- **Recommendation:** keep root, apply RB-2 and RB-3, and protect the backup
  server as the most sensitive host in the estate (no other services, no
  interactive users, key protected). A non-root reader is optional hardening
  for later; it isn't required.

## Shared with the other three repos

### C-1 Medium: predictable build directory lets a local user trojan a signed RPM

`ozo-rpmbuild.sh:8` (`/var/tmp/$NAME-$VERSION`), `:18` (`mkdir -p`), `:34`
(`tar`), `:60` (`rpm --addsign`). CWE-377/379. A local user on the build host
pre-creates the directory and swaps files before `tar`; the result is signed
with the One Zero One key and runs as root on installers. A non-human account
on the build host is planned, so this is no longer theoretical. Fix
(Linny): `mktemp -d`, `set -euo pipefail`, `cd ... || exit`, tarball from
`git archive`. Build-only; compatible.

### C-2 Medium (process): no `SECURITY.md`, private reporting off

Public repo, package in a public RPM repository. Commela writes `SECURITY.md`
(OZO Lab model); the human enables private vulnerability reporting.
**Verified** off via `gh api`. Consider naming RB-1 and RB-4 as security
fixes in the CHANGELOG (Lawra on wording).

### C-3 Low: spec hygiene

`/srv/ozo-rdiff` is made in `%post` with `[[ ]]`; own it in `%files` as
`%dir %attr(0700,root,root) /srv/ozo-rdiff` instead (compatible: rpm adopts
the existing directory). Unowned conf directory (RB-5). `License: GPL`: Lawra.

### No test suite (critical under the global testing standard)

Each fix needs a Bats test with stubbed `ssh`, `mount`, `rdiff-backup` and
`logger`, failing on the current code and passing on the fix.

## Fix in this cycle vs. design change

| ID | Severity | This cycle (compatible) | Design change for the human |
|----|----------|-------------------------|-----------------------------|
| RB-1 | High | `umask 077`; mount `nosuid,nodev,noexec`; 0700 dirs | — |
| RB-2 | High | README `restrict,from=` | — |
| RB-3 | Medium | Validate through the forced command | — |
| RB-4 | Medium | Errors to journal; config-missing fails; pruning works | — |
| RB-5 | Low | Owner/mode check; own conf dir; unset `RAGE` | `KEY=value` parser |
| RB-6 | Low | Arrays, quoting, `set -f`, validate host/port | — |
| RB-7 | Low | — | Optional non-root reader |
| C-1 | Medium | `mktemp -d` in `ozo-rpmbuild.sh` | — |
| C-2 | Medium | `SECURITY.md`; human enables reporting | — |
