# Status: resume here

Last handoff: 2026-12-07

Version **1.0.2** is finished on `development`, not merged or released. The
2026-12-06 cycle (decisions D2 and D3) did the M2 review, fixed every
confirmed bug and PaulBlart's this-cycle security items, added the first test
suite, and had Lawra (licence), Commela (docs, `SECURITY.md`) and Contesta
(tests) review it. Increment pruning now runs (D3 upgrade warning first in
CHANGELOG.md and the README); excludes such as `/var/lib/mysql` are honoured;
validation works through the forced command; the volume is mounted
`nosuid,nodev,noexec` with 0700 directories; a run that mounted the volume
but couldn't secure it now unmounts it. Reviews:
[CODE](REVIEW-2026-12-06-CODE.md), [SECURITY](REVIEW-2026-12-06-SECURITY.md),
[LICENCE](REVIEW-2026-12-06-LICENCE.md), [TESTS](REVIEW-2026-12-06-TESTS.md).

**Contesta's final run (2026-12-06): Green and sound** (her first audit
found the cron-mail test hollow; fixed and re-verified). Unit 81/81 on
AlmaLinux 10, Debian 13 and a clean non-root container; integration 11/11 in
both directions between the lab VMs (backup, pruning, selection, restore);
package test 18/18 on EL10 and EL9 (1.0.1 → 1.0.2). Commands: README
"Testing" and KNOWLEDGE.md.

**2026-12-07 (the human's decisions):** log tag renamed to `ozo-rdiff-backup` (D4).
Unit suites rerun on AlmaLinux 10 and Debian 13 (all pass; the new tests
fail on the previous code); journal-reading integration tests rerun on the
lab. Contesta audited and reran them: **Green and sound**.

## Blocker

None. Release waits on the human (step 2).

## Next steps

1. **The human:** decide RB-7 (a non-root reader on the remotes; proposal in
   the code review, unverified) and C1 (systemd timer). C2 (the log tag) is
   done: D4.
2. **Release:** run `merge-release` (1.0.2). Then copy the spec to
   `~/Git/Orchestrator/ozo-rpmbuild/SPECS/` and build on both RPMBuild hosts
   with `bash ozo-rpmbuild.sh` (first run of the rewritten script and its
   signing path on the real hosts: watch it). Copy CHANGELOG's security
   paragraph into the GitHub release notes (Lawra). Operators must add
   `restrict,from=` to each remote's `authorized_keys` by hand.

## Done but unverified

- `ozo-rpmbuild.sh` with signing on the real build hosts (lab and container
  builds used `OZO_RPMBUILD_NOSIGN=1`).
- cronie's default `PATH` for `cron.d` jobs is from memory; the script adds
  the sbin directories either way.

## Open questions

- Behaviour changes existing setups may notice (all in CHANGELOG.md):
  pruning starts; config files not owned by root, or writable by others, are
  refused; a host file without `RAGE` fails unless the main config sets it;
  `restore/` is root-only. The human said no live deployments exist, so no
  action is expected.
