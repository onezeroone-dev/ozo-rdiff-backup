# Session log

Newest first. Use 3–6 lines per session.

## 2026-12-05 (OZO Linux Lab ready)

Agents: the consultant.

- Orchestrator-level side quest, no work on this repo itself: the human declared the OZO Linux Lab ready, and Linny has root on both lab VMs by key. STATUS.md's note on the lab was updated to match (it had said "forthcoming").

## 2026-12-04

- Agents: consultant, Linny
- Onboarding: Linny read the whole repo (script, spec, cron file, configs, build script, README, changelog) and the matching spec in `ozo-rpmbuild`.
- Created `agents-documentation/` and the onboarding plan `plans/ozo-rdiff-backup-onboarding-plan-1.md`; added the agent-documentation block to the repo-root `CLAUDE.md`.
- Found, by reading only, that increment pruning never runs, a likely include/exclude ordering bug, an `fsck` day mismatch, and no test suite. No code changed.
- Left at: plan awaiting the human's approval; lint/test environment not yet chosen.
