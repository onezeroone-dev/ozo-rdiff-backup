# Security policy

## Supported versions
Only the latest release of OZO Rdiff Backup gets security fixes. Versions before 2.0.0 have known security problems that 2.0.0 fixes; see the [change log](CHANGELOG.md). The rdiff-backup issue below is in rdiff-backup itself, and no version of this script fixes it.

## Reporting a vulnerability
Please report security problems privately, not in a public issue:

- **Preferred:** use GitHub's private vulnerability reporting: on this repository's **Security** tab, select **Report a vulnerability**.
- **Or by email:** alievertz@onezeroone.dev.

Say which release you used, what you found and how to reproduce it. This is a one-person project maintained in spare time: reports are read and answered as soon as possible, but there's no guaranteed response time, and fixes come with no warranty (see [License](README.md#license)).

## Setting it up safely
The script runs as `root` on the rdiff-backup system, and that system's SSH key reads every remote system. The README explains how to limit that key to a read-only rdiff-backup server from one address, and how the backup volume is kept private to `root`: see [Set up SSH](README.md#set-up-ssh) and [Prepare the backup volume](README.md#prepare-the-backup-volume).

## Known issue: rdiff-backup 2.0.0 to 2.2.6
rdiff-backup, which this script runs, unpickles whatever its peer sends (Python `pickle`) before its read-only checks apply. In rdiff-backup 2.0.0 to 2.2.6, this means:

- A compromised remote system can run code as `root` on the rdiff-backup system at the next backup run, and from there reach every other remote system's key and backups.
- Whoever holds the rdiff-backup system's key can run code on each remote system: as `root` with the `root` setup, or as the dedicated user (which can read every file) with the non-root setup.

This is in rdiff-backup itself, not in this script, and neither setup in the README prevents it. rdiff-backup 2.2.7 says it adds a restricted unpickler; that fix hasn't been verified for this tool yet, and 2.2.7 has reported compatibility problems (rdiff-backup issues #1131 and #1133). Until it has been checked, treat every remote system as able to attack the rdiff-backup system. See [Trust model](README.md#trust-model).

To check which version you run: `rdiff-backup --version` on the rdiff-backup system and on each remote system. Until a fixed version is in place, back up only systems you trust as much as the rdiff-backup system, and consider a separate rdiff-backup system for each group of systems that trust each other.
