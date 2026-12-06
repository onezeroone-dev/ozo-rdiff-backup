# OZO Rdiff Backup Change Log

|Date|Version|Comment|
|----|-------|-------|
|2026-Dec-06|1.0.2|**Upgrade warning:** increment pruning now works, so the first run after upgrading removes every increment older than `RAGE` days; check `RAGE` in each host's file first. Fixes: include/exclude order (`/var/lib/mysql` and per-host excludes were backed up anyway); validation works through the README's forced command; volume mounted `nosuid,nodev,noexec` with root-only directories; tool errors reach the system log; exit 1 on any failure, including a missing configuration; a volume left mounted no longer blocks later runs; fsck day uses Sunday=0 and runs non-interactively (`xfs_repair -n` on XFS); overlapping runs are locked out; `RAGE` no longer leaks between hosts. Existing setups that may need attention: configuration files not owned by root or writable by group or others are now refused; a host file without `RAGE` now fails unless the main configuration sets one; the restore directory is root-only. Package: declares its dependencies, owns `/srv/ozo-rdiff` and the configuration directory, `License: GPL-2.0-only`.|
|2025-Aug-03|1.0.1|Minor docstring update.|
|2021-Feb-26|1.0.0|Initial release.|
