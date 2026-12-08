# Agent documentation: OZO Rdiff Backup

OZO Rdiff Backup is a Bash script, packaged as a noarch RPM for Enterprise
Linux 9 and 10, that runs on a backup server, mounts a dedicated backup volume,
pulls incremental `rdiff-backup` backups of remote Linux hosts over SSH,
prunes old increments, unmounts the volume and runs a weekly `fsck`.

These files carry project state between sessions. They're written for an
agent, but they're readable by the operator. They're maintained by the
`handoff` skill.

## Reading order for a new session

1. [STATUS.md](STATUS.md): where things stand and what to do next. Start here.
2. [PLAN.md](PLAN.md): goals and milestones, done and pending.
3. [KNOWLEDGE.md](KNOWLEDGE.md): facts, commands, pitfalls and expertise.
4. [DECISIONS.md](DECISIONS.md): why things are the way they are.
5. [SOURCES.md](SOURCES.md): research references.
6. [LOG.md](LOG.md): session history, if you need more context.

Approved plans are kept in [plans/](plans/), named
`<project>-<subject>-plan-<variant>.md`.

## Other project docs

- [../README.md](../README.md): installation, backup volume setup, configuration, cron and SSH setup.
- [../CHANGELOG.md](../CHANGELOG.md): release history (1.0.0, 1.0.1, 2.0.0).
- [../ozo-rdiff-backup.sh](../ozo-rdiff-backup.sh): the script itself (installed to `/usr/sbin`).
- [../ozo-rdiff-backup.spec](../ozo-rdiff-backup.spec): RPM spec; an identical copy lives in the `ozo-rpmbuild` repo under `SPECS/`.
- [../ozo-rdiff-backup.conf](../ozo-rdiff-backup.conf): global settings (`/etc/ozo-rdiff-backup.conf`).
- [../ozo-rdiff-remote-host.conf.example](../ozo-rdiff-remote-host.conf.example): per-host job template.
- [../ozo-rdiff-backup](../ozo-rdiff-backup): the `/etc/cron.d` file.
- [../ozo-rpmbuild.sh](../ozo-rpmbuild.sh): packs the tarball, lints, builds and signs the RPM on a build host.
- [../LICENSE](../LICENSE): GNU GPL version 2 (the project is GPL-2.0-only).
- [../ozo-rdiff-backup.rpmlintrc](../ozo-rdiff-backup.rpmlintrc): rpmlint filters used by `ozo-rpmbuild.sh`, each explained.
- [../tests/](../tests/): `unit/` (Bats, stubbed), `integration/` (real backup and restore, gated by `OZO_RDIFF_INTEGRATION=1`), `package/` (install, upgrade, remove in an EL container).
- [REVIEW-2026-12-06-CODE.md](REVIEW-2026-12-06-CODE.md) (Linny) and [REVIEW-2026-12-06-SECURITY.md](REVIEW-2026-12-06-SECURITY.md) (PaulBlart): the first reviews and what became of each finding.

## Contributors

Agents who have worked on this project, with their role. Each handoff adds
anyone new. Commela builds the credits in the repo's root README from this
list, so keep it accurate and don't remove past contributors.

- Claude (consultant): onboarding setup and coordination
- Linny: Senior Server Engineer; onboarding plan, code review, test suites, 2.0.0 fixes and packaging, 2.0.1 packaging fix
- PaulBlart: security review (2026-12-06); review of the non-root backup setup (2026-12-07)
- Lawra: licensing review (2026-12-06); disclosure wording review of the rdiff-backup known issue (2026-12-07)
- Commela: comments, README, SECURITY.md and credits (2026-12-06); documentation pass (2026-12-07)
- Contesta: test audit (2026-12-06); official runs (2026-12-07)
