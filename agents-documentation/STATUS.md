# Status: resume here

Last handoff: 2026-12-07

Version **2.0.1** is a packaging-only fix on top of
[v2.0.0](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.0)
(released 2026-12-07; history of the 2.0.0 cycle in [LOG.md](LOG.md) and
DECISIONS D2-D8). The script's behaviour and configuration are unchanged.

- **The bug:** the human's first real build of 2.0.0 on the AlmaLinux 10
  RPMBuild VM stopped at rpmlint:
  `E: non-standard-dir-perm /usr/share/doc/ozo-rdiff-backup 775` and the
  same for `/usr/share/licenses/ozo-rdiff-backup`. Not the human's umask
  (0022; rpmbuild forces `umask 022` anyway). The cause is the **default
  ACL** on `/srv/rpmbuild` (group `rpmbuild`, `default:group::rwx`), which
  the human set on purpose so group members share the tree; it overrides
  the umask. **Verified** with the human's `getfacl` on 2026-12-07.
- **The fix (D9):** `%defattr(-,root,root,0755)` at the top of `%files`.
  The deliberate 0700 on `/srv/ozo-rdiff` and 0750 on
  `/etc/ozo-rdiff-backup.conf.d` are explicit `%attr` lines and unchanged.
- **Regression test:** `tests/package/run-package-test.sh` gives the new
  RPM's build tree a default ACL; `install-upgrade-remove.sh` checks the doc
  and licence directories are `755:root`. Details in KNOWLEDGE.md.

**Contesta's official run (2026-12-07): Green and sound.** Unit 90/90 on
ozo-lab-alma10 and ozo-lab-debian13; package test 40/40 (20 each on EL10
and EL9); rpmlint 0 errors. The new test fails on the 2.0.0 spec and on
2.0.1 with only `%defattr` removed (rc=64), and the container checks fail on
their own without rpmlint. Integration suite not rerun (script unchanged
apart from its version comment).

## Blocker

None.

## Next steps

1. **Done 2026-12-07:** 2.0.1 released
   ([v2.0.1](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.1), PR #5); the human built the RPMs on
   both RPMBuild VMs and published them; the 2.0.0 RPMs were removed from
   the public server as superseded (the human, 2026-12-07). **The human's process:** pull
   `main` and run `./ozo-rpmbuild.sh` from the clone, not from a release
   tarball; agents don't use the build hosts.
2. **Done 2026-12-07:** the human's `getfacl /srv/rpmbuild` confirmed
   the default ACL. It stays (deliberate); the spec's `%defattr` handles it.
   Only this tool failed because only its `ozo-rpmbuild.sh` lints the built
   RPM; the other three lint only the spec and shipped 0775 doc directories.
3. **Linny, minor test gaps (Contesta 2026-12-07):**
   - `tests/package/install-upgrade-remove.sh:68`: after the fresh install,
     check the doc and licence directories (`755:root`) too, not only
     `/srv/ozo-rdiff`.
   - `mode_is` (`install-upgrade-remove.sh:25`) checks `%a:%U`; make it
     `%a:%U:%G` so group root is asserted as the descriptions say.
5. **Comment fix, next cycle (Commela 2026-12-07):** `tests/package/run-package-test.sh`'s header says it exits 1 on failure; a failed build exits with the failing command's status (rpmlint gives 64). Use ozo-mariadb-backup's wording.

6. **Next pass (the human, 2026-12-07; not urgent):** the RPM build warns
   that `GPL-2.0-only` is not a valid licence. **Hypothesis**, not checked:
   it's EL9's rpmlint 1.x, whose licence list predates SPDX identifiers
   (EL10's rpmlint 2.x and Fedora use SPDX). Find which host warns and the
   exact message, then either filter it in `ozo-rdiff-backup.rpmlintrc` for 1.x only or
   use the identifier each release expects; keep the licence itself
   GPL-2.0-only. Linny, with Lawra on the wording.

## Done but unverified

- `ozo-rpmbuild.sh` with signing on the real build hosts.
- An EL9 build host with rpmlint 1.x under a default ACL (only EL10 with
  rpmlint 2.8.0 was tested; the container checks catch the bug either way).
- rdiff-backup 2.2.7 end to end; remotes with util-linux older than 2.36,
  sshd without PAM, Ubuntu, rdiff-backup outside `/usr/bin`.

## Open questions

- R5 (Low): publish `ozo-rdiff-reader` with a checksum, or ship it in the
  RPM for operators to copy.
