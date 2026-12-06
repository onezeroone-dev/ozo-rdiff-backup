# Status: resume here

Last handoff: 2026-12-05

Onboarding. The project has been read end to end (script, spec, cron file,
both config files, build script, README) and the agent documentation and an
onboarding plan have been written. No code or project docs have been changed.
A first read shows that increment pruning can never run (so the backup volume
grows without limit), that the include/exclude order probably backs up
`/var/lib/mysql` despite excluding it, and that the `fsck` day never matches
Sunday. These are preliminary findings in the plan, to confirm in the M2
review. There is no automated test suite (critical under the testing standard).

## Blocker

None for reading and review. Linting and testing need a Linux environment with
`shellcheck`, `bats`, `rpmlint`, `rpmbuild` and `rdiff-backup`; none is
installed on the workstation (see KNOWLEDGE.md). The human needs to choose
where these run.

## Next steps

1. Ask the human to review and approve
   [plans/ozo-rdiff-backup-onboarding-plan-1.md](plans/ozo-rdiff-backup-onboarding-plan-1.md).
   If they want changes, write variant 2.
2. Ask the human where linting and tests should run (plan section 4.3). Don't
   install anything on the workstation or WSL without their yes.
3. Start M2 per plan section 2: `shellcheck -s bash ozo-rdiff-backup.sh
   ozo-rpmbuild.sh`, `rpmlint ozo-rdiff-backup.spec`, then confirm or reject
   each preliminary finding in plan section 2.3, starting with the selection
   order test (KNOWLEDGE.md hypotheses), and write the review grouped must fix /
   should fix / consider.
4. Bring in PaulBlart for the SSH trust model (plan section 2.4) after M2.

## Done but unverified

- Nothing executable was changed. Preliminary findings come from reading; none
  has been reproduced with `rdiff-backup` yet.

## Open questions

- Where should lint and tests run (VM, container or WSL)?
- Are there live deployments? If so, check the backup volume's free space and
  `rdiff-backup list increments` for each host: pruning has probably never run.
- Was `/var/lib/mysql` meant to be excluded (it pairs naturally with OZO
  MariaDB Backup's dumps in `/var/lib/mysql-dump`)?
- Which `rdiff-backup` versions run on the remote hosts? The script needs the
  2.2-style command line on both ends.
- **OZO Linux Lab (ready 2026-12-05):** two disposable Hyper-V VMs, `OZO Linux Lab AlmaLinux` (AlmaLinux 10, 172.16.1.3) and `OZO Linux Lab Debian` (Debian 13, 172.16.1.4), where Linny has root over SSH (`ssh ozo-lab-alma10`, `ssh ozo-lab-debian13`) to build, lint and test Linux work. Use the WSL distros for quick lint, and the lab when the work needs a real machine. Linny's access to the RPM build hosts is still pending. Details: `~/Git/Orchestrator/claude/labs/ozo-linux-lab.md`.
