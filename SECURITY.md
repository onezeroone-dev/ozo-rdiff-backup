# Security policy

## Supported versions
Only the latest release of OZO Rdiff Backup gets security fixes. Versions before 1.0.2 have known security problems that 1.0.2 fixes; see the [change log](CHANGELOG.md).

## Reporting a vulnerability
Please report security problems privately, not in a public issue:

- **Preferred:** use GitHub's private vulnerability reporting: on this repository's **Security** tab, select **Report a vulnerability**.
- **Or by email:** alievertz@onezeroone.dev.

Say which release you used, what you found and how to reproduce it. This is a one-person project maintained in spare time: reports are read and answered as soon as possible, but there's no guaranteed response time, and fixes come with no warranty (see [License](README.md#license)).

## Setting it up safely
The script runs as `root` on the rdiff-backup system, and that system's SSH key reads every remote system. The README explains how to limit that key to a read-only rdiff-backup server from one address, and how the backup volume is kept private to `root`: see [Set up SSH](README.md#set-up-ssh) and [Prepare the backup volume](README.md#prepare-the-backup-volume).
