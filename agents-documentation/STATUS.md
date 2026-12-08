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
  (0022; rpmbuild forces `umask 022` anyway). Linny reproduced the exact
  errors only with a **default ACL** on the build tree, which overrides the
  umask. That cause on the human's VM is **Inferred** (see step 2).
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

1. **Build the RPMs.** 2.0.1 was released on 2026-12-07
   ([v2.0.1](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.1), PR #5). The human, on each RPMBuild VM (EL9 and EL10):
   pull `main` and run `./ozo-rpmbuild.sh` from the clone. **That is the
   human's build process; they don't build from a release tarball.** Watch
   the first signed build.
2. **Optional, the human, on the build VM:** confirm the cause with
   `getfacl /srv/rpmbuild /srv/rpmbuild/BUILDROOT` (look for `default:`
   lines), `ls -ld` on the same, and `findmnt -T /srv/rpmbuild`. If a
   default ACL is there and nothing needs it, `setfacl -k /srv/rpmbuild`
   removes it. Record the result here and upgrade KNOWLEDGE.md's label.
3. **Linny, minor test gaps (Contesta 2026-12-07):**
   - `tests/package/install-upgrade-remove.sh:68`: after the fresh install,
     check the doc and licence directories (`755:root`) too, not only
     `/srv/ozo-rdiff`.
   - `mode_is` (`install-upgrade-remove.sh:25`) checks `%a:%U`; make it
     `%a:%U:%G` so group root is asserted as the descriptions say.
4. **Refresh `~/Git/Orchestrator/ozo-rpmbuild/SPECS/ozo-rdiff-backup.spec`**
   (still 1.0.1). It doesn't affect builds (`ozo-rpmbuild.sh` copies the
   repo's spec each run); recorded in that repo's STATUS.

## Done but unverified

- `ozo-rpmbuild.sh` with signing on the real build hosts.
- An EL9 build host with rpmlint 1.x under a default ACL (only EL10 with
  rpmlint 2.8.0 was tested; the container checks catch the bug either way).
- rdiff-backup 2.2.7 end to end; remotes with util-linux older than 2.36,
  sshd without PAM, Ubuntu, rdiff-backup outside `/usr/bin`.

## Open questions

- R5 (Low): publish `ozo-rdiff-reader` with a checksum, or ship it in the
  RPM for operators to copy.
