# Licence and distribution review: ozo-rdiff-backup (1.0.2), 2026-12-06

Reviewer: Lawra (paralegal). Branch `development`, uncommitted edits.

## Bottom line

Licensing is in order for release: `License: GPL-2.0-only`, `%license LICENSE`, and
consistent notices in both scripts. I replaced LICENSE with the FSF's current GPLv2
text (same terms, no postal address), standardised the script notices, and made the
CHANGELOG name the security fixes and the operator actions they need. No legal
disclosure duty is owed to earlier installers; clear release notes are the right
practice. The EU Cyber Resilience Act doesn't apply to this free, non-monetised
package. Runtime `Requires` create no distribution obligations.

I'm not a lawyer and this isn't legal advice; where there's real money, liability or
a dispute at stake, have a licensed attorney confirm it.

## What I read and checked

- Read in full: `ozo-rdiff-backup.spec`, `CHANGELOG.md`, the header comments of `ozo-rdiff-backup.sh` and
  `ozo-rpmbuild.sh`, `LICENSE`, the security review's C-2 and finding list.
  Sampled: `README.md` (section list, brand names), tests that mention LICENSE
  or rpmlint, `agents-documentation/STATUS.md` items for Lawra.
- Ran: `git log --reverse` (first commit 2021-02-26; GitHub repo created the same
  or next day, public), `git shortlog -sne --all` (only the human, plus
  `Co-authored-by: Claude Opus 5.5` trailers), `bash -n` on both scripts after my
  edits (exit 0), control-character and CR scan on every changed file (0 hits).
- **Verified today:**
  - gnu.org `https://www.gnu.org/licenses/old-licenses/gpl-2.0.txt` (HTTP 200,
    Last-Modified 2024-09-18, MD5 `570a9b3749dd0463a1778803b12a6dce`).
  - CRA, Regulation (EU) 2024/2847 on EUR-Lex: recitals 18-19, Art. 3(14), 3(22),
    3(48), Art. 24, Art. 71.
  - GNU GPL FAQ, "aggregate" entry (#MereAggregation).
  - Trademark pages: mariadb.com/trademarks, oracle.com/legal/trademarks.
- **From memory (not verified today):** dependency licences; Red Hat and Rocky Linux
  credit lines; US Copyright Office position on AI-assisted works; Anthropic's terms
  on output ownership; rpmlint's exact `incorrect-fsf-address` pattern.
- "Lawura": not found in this repo.

## Findings

### L-1 Note: spec licence metadata is correct
`ozo-rdiff-backup.spec`: `License:   GPL-2.0-only` (line 7, valid SPDX) and `%license LICENSE`
in `%files`. The old ambiguous `License: GPL` (PaulBlart C-3) is resolved. Nothing to do.

### L-2 Hygiene (fixed): script notices standardised
Before: Both had a copyright line and "GPL-2.0-only; see LICENSE." only: no warranty sentence, no SPDX identifier, and a different form from the other three repos.
Now, in both `ozo-rdiff-backup.sh` and `ozo-rpmbuild.sh` (same three lines in all four repos, only the
first year differs):

```
# Copyright  : Copyright (C) 2021-2026 Andy Lievertz
# License    : GNU General Public License, version 2 only (GPL-2.0-only). This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License version 2 as published by the Free Software Foundation. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the LICENSE file or https://www.gnu.org/licenses/old-licenses/gpl-2.0.html for details.
# SPDX-License-Identifier: GPL-2.0-only
```

- Years: 2021 = first commit (2021-02-26) and repo creation;
  2026 = this change. CHANGELOG's 1.0.0 date matches. Correct.
- Why the full warranty sentence: GPLv2's "How to Apply" appendix asks for it in each
  source file, and the installed script in `/usr/sbin` travels without the README.
  The URL is there because `LICENSE` is installed in `/usr/share/licenses/ozo-rdiff-backup/`,
  not next to the script.
- SPDX on its own line so scanners (REUSE, ScanCode) parse it cleanly.
- No "or later", no "All rights reserved": consistent with the settled decisions.
- Only header comment lines changed; no code.

### L-3 Hygiene (fixed): LICENSE replaced with the FSF's current GPLv2 text
- Old file: GPLv2 with "51 Franklin Street" (lines 5 and 308), which EL10 rpmlint
  reports as `incorrect-fsf-address`.
- New file: byte-for-byte copy of gnu.org's current `gpl-2.0.txt` (source above).
  `diff` against the old file shows only three changes: the FSF address line becomes
  `<https://fsf.org/>`, the appendix's "write to the Free Software Foundation ..."
  becomes "see <https://www.gnu.org/licenses/>", and the sample disclaimer's
  "Ty Coon" becomes "Moe Ghoul". The terms (sections 0-12) are identical.
- Why replace rather than filter: it's the steward's own current text, so "changing it
  is not allowed" isn't engaged; it removes a stale postal address users might write
  to; and it silences the lint at the source instead of in every repo's filters. No
  effect on anyone's rights under earlier releases.
- 339 lines became 338; LF line endings; no BOM.
- Uncertain: I haven't confirmed rpmlint's current regex. The new text contains no
  postal address, so the warning should go; Linny should confirm on the next EL10
  build.
- Tests/filters: **Update needed (Linny):** `ozo-rdiff-backup.rpmlintrc:10-12` filters `incorrect-fsf-address`; delete the filter and its comment once a rebuild on EL10 confirms rpmlint no longer reports it. `tests/package/install-upgrade-remove.sh:44` only checks the file is installed: no change.

### L-4 Risk (fixed): CHANGELOG didn't tell 1.0.x installers what the security fixes mean for them
Added **Security fixes** to the 1.0.2 cell, after the upgrade warning (which stays first): local users could read backed-up files and run setuid programs copied from remotes (RB-1); unsafe configuration files are refused (RB-5); and existing installs must edit `authorized_keys` on each remote host to get the README's new `restrict,from=` options (RB-2), because upgrading doesn't change them. Removed the duplicate "volume mounted `nosuid,nodev,noexec`" item from the Fixes list. `CHANGELOG.md:7`.
Wording principle: say what was exposed and to whom, without exploit detail; say who
should upgrade; list any step the upgrade can't do for the operator. Upgrade warnings
kept first and unchanged.

### L-5 Note: disclosure to earlier installers
- **Legal duty: none that I can find (US, from memory).** No US federal or state statute
  requires an individual author of free software to notify users of fixed
  vulnerabilities. State breach-notification laws apply to someone whose own systems
  lose personal data; the human never held any user's data. GPLv2 sections 11-12
  disclaim warranty and liability, and there's no contract with installers.
- **EU:** CRA Art. 14 reporting (applies from 11 September 2026, verified) binds
  *manufacturers* of products made available on the market; out of scope here (L-6).
- **Practice (recommended):** RB-1 exposed every remote host's backed-up files (shadow hashes, SSH keys) to local users on the backup server; RB-2 is fixed only by operator action. That makes the CHANGELOG wording plus release notes the minimum; a GitHub repository security advisory is worth considering (human's call).
- Channels the human has: the CHANGELOG (done), the GitHub release notes for
  v1.0.2 (copy the security paragraph), the RPM `%changelog` (Linny), and
  optionally a GitHub repository security advisory. There is no list of installers,
  so nothing more is possible or expected.
- Optional (Linny): if the RPM repository publishes `updateinfo.xml`, marking this
  update `type="security"` lets `dnf upgrade --security` and `dnf updateinfo` show it.

### L-6 Note: EU Cyber Resilience Act doesn't apply (verified)
- Scope turns on "making available on the market": supply "in the course of a
  commercial activity, whether in return for payment or free of charge" (Art. 3(22)).
- Recital 18: free and open-source software "not monetised by their manufacturers"
  is not a commercial activity; how it was developed or funded doesn't count.
- Open-source software steward (Art. 3(14), Art. 24) is a *legal person* supporting
  FOSS *intended for commercial activities*; the human is a natural person and One Zero
  One isn't a legal entity, so not a steward either.
- Dates (Art. 71): applies from 11 December 2027; Art. 14 reporting from 11 September
  2026.
- **Revisit if:** One Zero One charges for these packages or paid support around them,
  becomes a company, or the software processes personal data for more than security
  and compatibility (recital 18 gives these as monetisation signs).

### L-7 Note: runtime dependencies create no distribution obligations
- New `Requires`: `rdiff-backup >= 2.2` (GPL-2.0-or-later, from memory), `openssh-clients`, `cronie`, `crontabs`, `util-linux`, `coreutils`, `bash`.
- The script runs `rdiff-backup` as a separate program; nothing of it is copied into this package. Even if it were combined, GPL-2.0-or-later code can be used under GPLv2, so there's no compatibility question either way.
- The package doesn't contain or distribute any of them; dnf fetches them from their
  own repositories under their own licences. GNU FAQ (#MereAggregation, verified):
  exec, pipes and command-line arguments are "normally used between two separate
  programs". That's the FSF's view, not a court holding, but it matches this case
  squarely.
- **Caveat (question for the human):** if the human's public RPM repository also
  hosts copies of third-party packages (for example zfs, rdiff-backup or libvirt
  builds), *that* is distribution, and their licences' source obligations apply to
  those copies. If it hosts only OZO packages, nothing to do.

### L-8 Note: earlier releases
Releases up to the previous version shipped the GPLv2 text with no notice saying which
version applies. GPLv2 section 9 lets recipients choose any version when the program
"does not specify a version number"; whether a bare LICENSE file specifies one is
arguable. Anyone holding those old releases may keep whatever rights they got. The
GPL-2.0-only decision governs this and later releases; nothing to do, recorded for
completeness. The human is the only human contributor (shortlog), so there's no
third-party consent question.

### L-9 Note: AI-assisted code
Commits this cycle carry `Co-authored-by: Claude Opus 5.5`. From memory (verify
before relying on it): the US Copyright Office's 2025 report says purely AI-generated
material isn't protected, while human authorship, selection, arrangement and
modification is. The copyright line and GPL remain right for the work as a whole;
any purely AI-written parts would just be free for anyone, which is compatible with
the GPL's aim. Credit honestly in Acknowledgements (consultant and agents named, as
the global rules say), without implying the human wrote every line or that the AI
holds rights. Anthropic's commercial terms assign outputs to the customer (from memory).

### L-10 Hygiene: README lacks License and Trademarks sections
Sections today: none for licence, trademarks or acknowledgements. Commela's pass
(below). The README mentions `mysql` once (the `/var/lib/mysql` exclude); keep the MySQL line only if that mention stays in prose rather than as a path. MySQL line verified (oracle.com, today); Red Hat and Rocky from memory; the rest from the model README.

## Files changed by Lawra

- `LICENSE` (gnu.org text)
- `ozo-rdiff-backup.sh` (header notice lines only)
- `ozo-rpmbuild.sh` (header notice lines only)
- `CHANGELOG.md` (1.0.2 entry only)
- `agents-documentation/REVIEW-2026-12-06-LICENCE.md` (this file)

No tests run: comments, LICENSE and Markdown only (`bash -n` exit 0 on both scripts).

## For Linny

- **Update needed (Linny):** `ozo-rdiff-backup.rpmlintrc:10-12` filters `incorrect-fsf-address`; delete the filter and its comment once a rebuild on EL10 confirms rpmlint no longer reports it. `tests/package/install-upgrade-remove.sh:44` only checks the file is installed: no change.
- Rebuild on EL10 and confirm `incorrect-fsf-address` is gone.
- `%changelog` 1.0.2 lists the volume hardening but not the word "security" or the `authorized_keys` step; consider `- Security: ...` lines. Hygiene: entries have no blank line between them (rpm accepts it).
- Optional: `updateinfo` `type="security"` entry (L-5).

## For Commela

README, using OZO-Linux-Lab-Create-VMs's README as the model. Constraints: the
License section must name the licence as "GNU General Public License, version 2"
plus "only", give the SPDX id, link `LICENSE`, and keep the no-warranty sentence with
"to the extent permitted by law" and the section numbers.

```markdown
## License
Copyright (C) 2021-2026 Andy Lievertz.

This script is free software, released under the [GNU General Public License, version 2](LICENSE) only (SPDX: `GPL-2.0-only`). It comes with no warranty, to the extent permitted by law; see sections 11 and 12 of the licence.

## Trademarks
Red Hat and Red Hat Enterprise Linux are trademarks or registered trademarks of Red Hat, Inc. or its subsidiaries in the United States and other countries. AlmaLinux is a trademark of the AlmaLinux OS Foundation. Rocky Linux is a trademark of the Rocky Enterprise Software Foundation. Debian is a registered trademark owned by Software in the Public Interest, Inc. MySQL is a registered trademark of Oracle and/or its affiliates. Linux® is the registered trademark of Linus Torvalds in the U.S. and other countries. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organisations; their names are used only to identify the software that the script works with or was built with.
```

- Use `(C)` to match the script headers (the model has `(c)`; either is fine legally,
  but pick one per repo). Keep the year range as shown.
- Drop any brand line whose name you remove from the README, and add one for any
  brand you add.
- `## Acknowledgements`: the consultant and the agents who worked on this cycle
  (at least Linny, PaulBlart, Lawra, plus Commela; check
  `agents-documentation/README.md` *Contributors* and the consultant's list). State
  the AI assistance plainly and accurately (L-9).
- `SECURITY.md` (PaulBlart C-2): OZO Lab model; GitHub private vulnerability reporting
  plus `alievertz@onezeroone.dev`.
- Release notes for v1.0.2: reuse the CHANGELOG's security paragraph verbatim.

## For the human

- Decide whether to publish a GitHub repository security advisory for v1.0.2 (L-5).
- Turn on private vulnerability reporting (PaulBlart C-2).
- Answer L-7's question: does the public RPM repository host any third-party packages?

## Open questions

- rpmlint pattern after the LICENSE change (Linny to confirm on EL10).
- Was any version distributed before the repo's first commit (2021-02-26)? If so,
  the first copyright year should move earlier.
