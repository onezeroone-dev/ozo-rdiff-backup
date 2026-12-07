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
