# Plan

## Goal

OZO Rdiff Backup is understood, reviewed and documented by the team; its
known bugs are written down with fixes proposed; and it has an automated test
suite (Bats and `shellcheck` with `rdiff-backup`, `ssh`, `mount` and friends
stubbed, plus a separate real backup-and-restore test in a throwaway VM)
whose command is in the README and KNOWLEDGE.md. Fixes follow in a later plan
once the human has seen the review.

## Milestones

Legend: `[x]` done · `[~]` in progress · `[ ]` pending · `[-]` dropped

- [~] **M1: Understand the project**: read every file, record architecture,
  behaviour and open questions. First pass done 2026-12-04 (KNOWLEDGE.md); open
  questions in STATUS.md await the human. Plan:
  [plans/ozo-rdiff-backup-onboarding-plan-1.md](plans/ozo-rdiff-backup-onboarding-plan-1.md), section 1.
- [ ] **M2: Initial code review**: Linny reviews script, spec, cron, configs
  and build script (shellcheck, rpmlint, error handling, restore path,
  scheduling, logging), grouped must fix / should fix / consider; PaulBlart
  reviews the SSH trust model. Plan section 2.
- [ ] **M3: Comments and documentation pass with Commela**: comments and README
  reviewed, restore procedure documented, README credits added. Plan section 3.
- [ ] **M4: Automated test suite**: missing today, so CRITICAL. Bats unit tests
  with stubs, `shellcheck`, RPM install/upgrade/remove test, and a real
  backup-and-restore test in a throwaway VM. Plan section 4.
- [ ] **M5: First development cycle (probably on `development`)**: fix
  increment pruning, which never works today (the count is at most 1 and is
  compared to `RAGE` as a string), so the backup volume grows without limit.
  Check free space on live backup volumes as part of this. Asked for by the
  human 2026-12-04. Details: KNOWLEDGE.md and plan section 2.

## Plan variants

| Plan file | Status | Notes |
|---|---|---|
| `plans/ozo-rdiff-backup-onboarding-plan-1.md` | Approved | Written by Linny 2026-12-04; approved by the human 2026-12-06. |
