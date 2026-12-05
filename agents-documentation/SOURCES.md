# Sources

| Source | Accessed | What it established | Status |
|---|---|---|---|
| [../README.md](../README.md) | 2026-12-04 | Purpose, install on EL9/EL10, backup volume setup by UUID with a `noauto` fstab entry, variables, cron, SSH setup with a forced `rdiff-backup server --restrict-mode read-only` command. No restore procedure. | Current |
| [../ozo-rdiff-backup.sh](../ozo-rdiff-backup.sh) | 2026-12-04 | Version 1.0.1 behaviour: mount, validate, per-host backup, pruning, unmount, `fsck`, logging. Source of the bugs in KNOWLEDGE.md. | Current |
| [../ozo-rdiff-backup.spec](../ozo-rdiff-backup.spec) | 2026-12-04 | Installed files and modes, `%post` creating `/srv/ozo-rdiff` 0700, `Requires: bash` only, `License: GPL`. | Current |
| [../ozo-rdiff-backup](../ozo-rdiff-backup) | 2026-12-04 | Cron runs the script as root daily at 06:00. | Current |
| [../ozo-rdiff-backup.conf](../ozo-rdiff-backup.conf), [../ozo-rdiff-remote-host.conf.example](../ozo-rdiff-remote-host.conf.example) | 2026-12-04 | Global and per-host variables and defaults. | Current |
| [../ozo-rpmbuild.sh](../ozo-rpmbuild.sh) | 2026-12-04 | Same build flow as the other OZO backup tools; `OSRELE` hard-coded to 10. | Current |
| [../CHANGELOG.md](../CHANGELOG.md), [../LICENSE](../LICENSE) | 2026-12-04 | Releases 1.0.0 (2021-02-26) and 1.0.1 (2025-08-03); licence GPL version 2. | Current |
| `~/Git/Orchestrator/ozo-rpmbuild/SPECS/ozo-rdiff-backup.spec` and `SRPMS/` | 2026-12-04 | Spec identical to this repo's; el10 SRPMs for 1.0.0 and 1.0.1. | Current |
| [rdiff-backup documentation](https://rdiff-backup.net/docs/) (selection and `rdiff-backup-server`) | not yet read | To confirm first-match include/exclude order, `--exclude-if-present` semantics, and forced-command behaviour. | To consult |
| fsck(8), fsck.xfs(8) (man7.org) | not yet read | To confirm `fsck` on XFS is a no-op and the non-interactive flags. | To consult |
