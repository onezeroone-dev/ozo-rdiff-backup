# Decisions

Append-only. Newest at the bottom. To change a decision, add a new entry that
supersedes the old one, and note that in the old entry.

## D1: Work on branch development for onboarding (2026-12-04)

- **Decision:** Onboarding work (agent documentation, plan, later review and
  test work) happens on the `development` branch, not on `main`.
- **Alternatives:** Working on `main`; a per-task feature branch.
- **Why:** Decided by the human on 2026-12-04. It keeps `main` matching what
  has been packaged and released while the team gets to know the project; the
  human squash-merges into `main` when ready.
- **Revisit if:** The human sets a different branching convention for this repo.

## D2: Review, failing tests and fixes in one cycle (2026-12-06)

- **Decision:** The human approved onboarding plan variant 1 (`plans/ozo-rdiff-backup-onboarding-plan-1.md`). The team reviews, writes tests that fail on today's
  bugs, and fixes them in the same development cycle, working independently
  without waiting for the human to read the review first. Version bumps:
  +0.0.1 for fixes only, +0.1.0 if backwards-compatible features are added.
  All work goes to the published `development` branch, so any change can be
  rolled back from git history (the cycle started at `1ee14f6`).
- **Alternatives:** Review only, with fixes after the human reads the findings
  (the plan's original wording).
- **Why:** Decided by the human on 2026-12-06. No live deployments exist (the
  human, 2026-12-06), so fixes carry no risk to running systems and no
  interim stopgaps are needed.
- **Revisit if:** A fix changes what operators see in a way the human hasn't
  approved; raise it rather than shipping it.
- **Note (2026-12-07):** For this cycle's release, the version-bump rule is
  overridden by D7: the release is 2.0.0, not 1.0.2 or 1.1.0.

## D3: Pruning is fixed as documented, with an upgrade warning (2026-12-06)

- **Decision:** Pruning, which has never worked, is fixed so that it honours
  the documented retention settings by default. The first run after upgrading
  deletes the backlog beyond the retention setting, so CHANGELOG.md and the
  README carry a prominent upgrade warning telling operators to check their
  retention settings first. This counts as a fix (patch bump).
- **Alternatives:** Make pruning opt-in behind a new setting (a minor bump),
  so upgrades delete nothing.
- **Why:** Decided by the human on 2026-12-06: the documented behaviour is the
  intent, and there are no live deployments.
- **Revisit if:** A live deployment turns up before the release.

## D4: Log tag `ozo-rdiff-backup` instead of `OZO Rdiff-Backup` (2026-12-07)

- **Decision:** The syslog tag is the package name, `ozo-rdiff-backup`. Message texts
  are unchanged.
- **Alternatives:** Keep the old tag and document `journalctl -g` (the
  2026-12-06 state).
- **Why:** Decided by the human on 2026-12-07, for all four OZO Systems
  Automation tools. The old tag contains a space, so journald never set
  `SYSLOG_IDENTIFIER` and `journalctl -t` could never find the messages.
  No live deployments exist, so no operator filters break; the CHANGELOG
  and README still tell operators to update searches for the old tag.
  Folded into the unreleased version on `development`.
- **Revisit if:** Never expected; a further rename would break filters.

## D5: Optional non-root reader on the remote systems (RB-7), version 1.1.0 (2026-12-07)

- **Decision:** Yes to RB-7. A remote system can be backed up through a
  dedicated non-root user whose forced command runs `sudo -n
  /usr/local/libexec/ozo-rdiff-reader`; the wrapper (in the repo, not in the
  RPM) switches to that user with only `CAP_DAC_READ_SEARCH`, no other
  capabilities and `no_new_privs`, and starts the read-only rdiff-backup
  server. A new optional per-host setting, `RHOST_SERVER_COMMAND` (validated;
  default unchanged), lets the client ask for the same command. Root logins
  stay supported and unchanged, and stay documented as the simple option;
  the non-root user is recommended where the remote has `sudo` and
  util-linux 2.36 or later. New functionality, so the unreleased 1.0.2
  becomes **1.1.0**.
- **Alternatives:** keep root only (PaulBlart's original recommendation);
  a sudo wrapper that runs the server as full root (reads everything,
  including `trusted.` xattrs, but the server is still root, so it adds
  little); pam_cap ambient capabilities for the login; ACLs or groups.
- **Why:** Decided by the human on 2026-12-07: go ahead if a non-root user
  can read the entire remote filesystem, and document the procedure. The lab
  trial (KNOWLEDGE.md, "Non-root reader") showed it reads every file and
  every owner, mode, ACL and `user.`/`security.` xattr a root backup reads.
  The server holds no root privileges, and the kernel stops it changing
  files it doesn't own (it owns none: home, `.ssh` and `authorized_keys` are
  root-owned since PaulBlart's R3, 2026-12-07). Residual risk: whoever holds
  the backup server's key can run code as the reader user (see R1 below)
  and read everything, including credentials (host keys, root's SSH keys,
  keytabs, database passwords) that may lead to more access.
- **R1 (PaulBlart, High, upstream; accepted by the human with documentation on 2026-12-07, D8):**
  rdiff-backup 2.2.6 (Debian 13; EPEL 2.2.6-17.el10_3) runs `pickle.loads`
  on whatever its peer sends (`rdiff_backup/connection.py:318,345,350,356`)
  before restrict-mode checks. PaulBlart showed in the lab: (A) whoever
  controls a remote's forced-command target gets root code execution on the
  backup server at the next run (one remote compromised can mean the
  backup server and the fleet); (B) whoever holds the backup key gets code
  execution on the remote, as root in the root setup and as the reader
  user with CAP_DAC_READ_SEARCH in this setup. Documented in the README
  ("Trust model") and SECURITY.md. Recommendation: rdiff-backup 2.2.7 or
  later at both ends once someone verifies its restricted unpickler blocks a
  `__reduce__` payload (2.2.7, 2026-10-20, unverified; interoperability
  bugs #1131 and #1133).
- **Known gap:** `trusted.` extended attributes (root only) aren't backed up
  by the non-root user; the README says so and keeps root for hosts that
  need them (GlusterFS bricks, some container storage).
- **Revisit if:** rdiff-backup gains a way to read `trusted.` xattrs without
  CAP_SYS_ADMIN, or operators need EL8 remotes (no `setpriv --reset-env`).
- **Note (2026-12-07):** The version number in this entry is superseded by
  D7: the release that brings RB-7 is 2.0.0, not 1.1.0. The rest of D5
  stands.

## D6: Systemd timer (C1) deferred (2026-12-07)

- **Decision:** Keep the cron file for now; a systemd timer and service
  (C1 in the code review) are deferred.
- **Alternatives:** Replace or supplement cron with a timer in 1.1.0.
- **Why:** Decided by the human on 2026-12-07.
- **Revisit if:** The human picks C1 up again.
- **Note (2026-12-07):** The release called 1.1.0 above is now 2.0.0 (D7).

## D7: Release as 2.0.0 (2026-12-07)

- **Decision:** The next release is **2.0.0**, replacing the unreleased
  1.1.0 (prepared as 1.0.2) everywhere (README, CHANGELOG, SECURITY.md, spec,
  `ozo-rpmbuild.sh`, the headers of `ozo-rdiff-backup.sh` and
  `ozo-rdiff-reader`). 1.1.0 never shipped, so it gets no entry of its own;
  1.0.1 stays as the last released version. Decided by the human on
  2026-12-07, for all four OZO Systems Automation tools. This is a deliberate
  major-version signal, which the global versioning rule allows, not a
  breaking change: existing configurations still work.
- **Alternatives:** 1.1.0, as the minor rule gives for a backwards-compatible
  feature (D2, D5).
- **Why:** In the human's words, to err on the side of caution about possible
  live deployments given the volume of changes, and because it's "fitting,
  since they can also be considered the first 'Andy + Claude' versions". The
  CHANGELOG entry and the README's upgrade note each say in one sentence that
  2.0.0 marks a large reworking and that existing configurations keep
  working, so operators aren't alarmed.
- **Revisit if:** Never expected for this release; later releases go back to
  the patch and minor rules.

## D8: R1 accepted with documentation; no shadow check; trusted.* gap accepted (2026-12-07)

- **Decision (the human, 2026-12-07):**
  - **R1 accepted:** rdiff-backup 2.0.0 to 2.2.6 unpickling peer data is
    an accepted risk, covered by the README "Trust model" warning and
    SECURITY.md. Upstream is told privately (global project STATUS).
  - **R4:** no script-side check. A run stays successful even if
    `/etc/shadow` isn't in the backup; the README's warning to check
    `etc/shadow` after the first backup and after every change stays.
  - **RB-7's `trusted.*` gap is acceptable** for a full backup.
- **Alternatives:** require rdiff-backup 2.2.7 or later (not verified end
  to end, open interoperability bugs); fail a run whose backup of `/etc`
  lacks `etc/shadow`; design A (full root behind read-only mode).
- **Why:** the human's call; only the human can accept a risk.
- **Revisit if:** rdiff-backup 2.2.7 or later reaches Debian and EPEL, or is
  verified end to end (then recommend it at both ends); or a silent partial
  backup is ever found in practice.

## D9: Default directory mode 0755 in the spec; release as 2.0.1 (2026-12-07)

- **Decision:** add `%defattr(-,root,root,0755)` to `%files` so the
  directories rpmbuild creates for `%doc` and `%license` are always 0755,
  whatever the build host's ACLs. Released as 2.0.1 (patch: a fix), which
  the human asked for.
- **Alternatives:** loosen nothing else; the human first suspected the
  directories needed 755, which was right for these two but must not apply
  to `/srv/ozo-rdiff` (0700) or the conf.d directory (0750), so those keep
  their explicit `%attr`. Fixing only the build VM (remove its default ACL)
  would leave the package dependent on the host.
- **Why:** rpmlint treats 775 as an error, which stops `ozo-rpmbuild.sh`; a
  package's modes shouldn't depend on where it was built.
- **Revisit if:** the package ever needs a group-writable directory (give it
  an explicit `%attr`).
