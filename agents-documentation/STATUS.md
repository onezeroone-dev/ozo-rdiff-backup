# Status: resume here

**Update 2026-12-06 (Linny, after the test-audit fixes; uncommitted on `development`, the consultant commits):** fixed in 1.0.2: a run that mounted the volume but couldn't secure its directories left it mounted; it now unmounts it (a volume already mounted at the start is still left alone). Unit 81/81 on Alma 10 and Debian 13; integration 11/11 (Alma→Debian). The test-audit fixes (commit `63d0ce3`): see [REVIEW-2026-12-06-TESTS.md](REVIEW-2026-12-06-TESTS.md) "Fixes"; package 18/18 on EL10 and EL9 via `tests/package/run-package-test.sh`. Next: Contesta re-audits and makes the official run.

**Update 2026-12-06 (Linny, pre-audit pass, after Commela's docs commit):** uncommitted changes on `development` for the consultant to commit; see the top LOG.md entry. `ozo-rpmbuild.sh` test switches are now the same in all four OZO Systems Automation repos (`OZO_RPMBUILD_TOPDIR`, `OZO_RPMBUILD_NOSIGN=1`; see KNOWLEDGE.md). Next: Contesta's official audit and run.

Last update: 2026-12-06 (Linny, development cycle for 1.0.2; not yet
committed when written: the consultant commits)

Version **1.0.2** is ready on `development`, uncommitted at the time of
writing. The M2 review is done
([REVIEW-2026-12-06-CODE.md](REVIEW-2026-12-06-CODE.md)); every confirmed
must fix and should fix, and PaulBlart's this-cycle items RB-1 to RB-6 and
C-1/C-3, are fixed with tests. Pruning now works (D3: the first run after
upgrading deletes the backlog beyond `RAGE`; warning in README and
CHANGELOG). The test suites exist and pass:

- Unit: `bats tests/unit`: 81/81 on AlmaLinux 10.3 and Debian 13 (lab,
  2026-12-06 after the test audit). Against 1.0.1 plus only the testability
  changes, 44 of the original 53 failed.
- Integration: `OZO_RDIFF_INTEGRATION=1 bats tests/integration` (root, lab
  only): 11/11, Alma→Debian and Debian→Alma.
- Package: `tests/package/install-upgrade-remove.sh` in an AlmaLinux 10
  container: 18/18 (1.0.1 → 1.0.2 upgrade keeps configs). EL9 container:
  build and fresh install OK.
- Builds: `ozo-rpmbuild.sh` on EL10 (lab) and EL9 (container), 0 rpmlint
  errors, signing stubbed.

## Next steps

1. Consultant: commit (mark `tests/package/install-upgrade-remove.sh`
   executable: `git add --chmod=+x` was run, so the index has 100755).
2. Contesta: audit and run the suites (her run is the official one).
3. Commela: comments and README pass, Restore section (commands in the
   review), `## Acknowledgements`, `SECURITY.md` (PaulBlart C-2). Notes in
   the review and LOG.
4. Done 2026-12-06: Lawra reworded the CHANGELOG security fixes and replaced
   LICENSE with the FSF's current GPLv2 text; EL10 and EL9 rebuilds no longer
   report `incorrect-fsf-address`, so its filter is gone from
   `ozo-rdiff-backup.rpmlintrc`. The spec `%changelog` now has `Security:`
   lines and blank lines between entries.
5. The human: decide RB-7 (non-root reader, proposal in the review), C1
   (systemd timer), C2 (log tag with a space); enable private vulnerability
   reporting; build and sign on both RPMBuild VMs.
6. Sync the duplicate spec in the `ozo-rpmbuild` repo (`SPECS/`), which
   still has 1.0.1 (another repo: note it there, not here).

## Done but unverified

- Not built on the real RPMBuild hosts (Linny's account there is pending);
  `rpm --addsign` path untested. `OSRELE`/dist now come from `rpm -E`.
- rpmlint 1.x `--file` and 2.x `--ignore-unused-rpmlintrc` were checked on
  EL9 (container, rpmlint 1.11) and EL10 (lab, rpmlint 2.8) only.
- cronie's default `PATH=/usr/bin:/bin` for `cron.d` jobs is from memory;
  the script now adds the sbin directories either way.

## Open questions

- Was the 2021 package ever deployed with a host file lacking `RAGE` or
  configs not owned by root? (Both now fail loudly; see the review's
  backwards-compatibility list.) The human said no live deployments exist.
