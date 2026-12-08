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

- [x] **M1: Understand the project** (done 2026-12-06; remaining questions for the human are in STATUS.md): read every file, record architecture,
  behaviour and open questions. First pass done 2026-12-04 (KNOWLEDGE.md); open
  questions in STATUS.md await the human. Plan:
  [plans/ozo-rdiff-backup-onboarding-plan-1.md](plans/ozo-rdiff-backup-onboarding-plan-1.md), section 1.
- [x] **M2: Initial code review**: Linny reviews script, spec, cron, configs
  and build script (shellcheck, rpmlint, error handling, restore path,
  scheduling, logging), grouped must fix / should fix / consider; PaulBlart
  reviews the SSH trust model. Plan section 2. Done 2026-12-06:
  [REVIEW-2026-12-06-CODE.md](REVIEW-2026-12-06-CODE.md),
  [REVIEW-2026-12-06-SECURITY.md](REVIEW-2026-12-06-SECURITY.md).
- [x] **M3: Comments and documentation pass with Commela** (done 2026-12-06: README, SECURITY.md, house-style comments, Acknowledgements; Lawra's licence review [REVIEW-2026-12-06-LICENCE.md](REVIEW-2026-12-06-LICENCE.md)): comments and README
  reviewed, restore procedure documented, README credits added. Plan section 3.
- [x] **M4: Automated test suite** (done 2026-12-06: Contesta's final run, Green and sound, [REVIEW-2026-12-06-TESTS.md](REVIEW-2026-12-06-TESTS.md)): Bats unit tests with stubs (53),
  `shellcheck` as a test, RPM install/upgrade/remove test (18 checks), and a
  real backup-and-restore integration test (11) in the OZO Linux Lab. Written
  and passing 2026-12-06 (Linny). Remaining: Contesta's audit and official
  run. Plan section 4.
- [x] **M5: First development cycle (on `development`)**: done 2026-12-06 as
  version 1.0.2 (D2, D3; renumbered 1.1.0 by D5 and 2.0.0 by D7): every confirmed must fix and should fix and
  PaulBlart's this-cycle items; RB-7 proposed to the human. Originally: fix
  increment pruning, which never works today (the count is at most 1 and is
  compared to `RAGE` as a string), so the backup volume grows without limit.
  Check free space on live backup volumes as part of this. Asked for by the
  human 2026-12-04. Details: KNOWLEDGE.md and plan section 2.
- [x] **M6: The human's 2026-12-07 decisions** (done 2026-12-07: log tag D4, RB-7 non-root reader D5 with PaulBlart's review, C1 deferred D6, renumbered 2.0.0 D7; Contesta Green and sound)
- [x] **M7: Release 2.0.0** (done 2026-12-07: [v2.0.0](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.0))
- [x] **M8: Release 2.0.1** (done 2026-12-07: [v2.0.1](https://github.com/onezeroone-dev/ozo-rdiff-backup/releases/tag/v2.0.1), rpmlint doc-directory fix, D9; RPM builds next, STATUS step 1)

## Plan variants

| Plan file | Status | Notes |
|---|---|---|
| `plans/ozo-rdiff-backup-onboarding-plan-1.md` | Approved | Written by Linny 2026-12-04; approved by the human 2026-12-06. |
