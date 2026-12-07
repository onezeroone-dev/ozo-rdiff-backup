# OZO Rdiff Backup Installation and Configuration

> **Upgrading from 1.0.1 or earlier: check `RAGE` first.** Increment pruning never ran before version 1.0.2, so every increment ever made is still on the backup volume. From 1.0.2, each run removes increments older than `RAGE` days for each host, and **the first run after upgrading deletes the whole backlog beyond that age**. Before upgrading, set `RAGE` in every host's configuration file to the history you want to keep, and copy anything older that you need. See the [change log](CHANGELOG.md) for the other changes that affect existing installations.

## Overview
OZO Rdiff Backup uses `rdiff-backup` to make incremental backups of remote Linux systems over SSH. It runs on one _rdiff-backup system_, which stores the backups on a dedicated volume; the systems it backs up are the _remote systems_. An incremental backup keeps a full copy of the latest state plus the changes (_increments_) needed to go back to earlier dates.

The script runs with no arguments, usually from cron. Each run mounts the backup volume at `/srv/ozo-rdiff`, reads the configuration files in `/etc/ozo-rdiff-backup.conf.d`, backs up each remote system, removes increments older than `RAGE` days, and unmounts the volume. On the day of the week you choose, it also checks the volume's filesystem after unmounting it.

It's written for system administrators who back up Linux servers from an Enterprise Linux system.

## Prerequisites
* An _rdiff-backup system_ running AlmaLinux, Red Hat Enterprise Linux or Rocky Linux 9 or 10, with a partition (which can be on an external disk) to hold the backups.
* One or more _remote systems_ with `rdiff-backup` 2.2 or later and an SSH server. Any Linux can be a remote system.

## Installation
To install this script on your rdiff-backup system, first register the One Zero One repository.

### AlmaLinux 10, Red Hat Enterprise Linux 10, Rocky Linux 10 (RPM)
```bash
rpm -Uvh https://repositories.onezeroone.dev/el/10/noarch/onezeroone-release-latest.el10.noarch.rpm
rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-ONEZEROONE
dnf repolist
dnf -y install ozo-rdiff-backup
```

### AlmaLinux 9, Red Hat Enterprise Linux 9, Rocky Linux 9 (RPM)
```bash
rpm -Uvh https://repositories.onezeroone.dev/el/9/noarch/onezeroone-release-latest.el9.noarch.rpm
rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-ONEZEROONE
dnf repolist
dnf -y install ozo-rdiff-backup
```

### Debian
There's no Debian package yet. A Debian system can still be a _remote system_.

### Remote systems
On each remote system (as `root`), install `rdiff-backup`:

* AlmaLinux, Red Hat Enterprise Linux, Rocky Linux: `dnf install rdiff-backup`
* Debian: `apt-get install rdiff-backup`

## Configuration
### Prepare the backup volume
The script needs a dedicated volume, which it mounts before the backups and unmounts when they're done. On the rdiff-backup system (as `root`):

1. Choose a partition for the backups and format it with the filesystem of your choice.
2. Find the filesystem's UUID (its unique identifier) with `blkid`.
3. Test mounting the partition by its UUID, replacing the `x`s with your UUID, and then unmount it:

    ```bash
    mount UUID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx" /srv/ozo-rdiff
    umount /srv/ozo-rdiff
    ```

4. Add an entry for the UUID to `/etc/fstab` with the `noauto` option, so the volume isn't mounted at boot. For example, for XFS:

    ```text
    UUID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx /srv/ozo-rdiff xfs  noauto,nosuid,nodev,noexec   0 0
    ```

The script always mounts the volume with `nosuid,nodev,noexec`, and makes the volume's top directory and the backup and restore directories readable by `root` only (mode `0700`), so local users on the rdiff-backup system can't read or run the backed-up files.

### Configure ozo-rdiff-backup.conf
Edit `/etc/ozo-rdiff-backup.conf` and set `LUUID` to the UUID you found above. Review the remaining variables:

|Variable|Value|Description|
|--------|-----|-----------|
|LUUID|`xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx`|UUID of the backup volume's filesystem.|
|LBACKUP_DIRNAME|`backup`|Name of the directory in `/srv/ozo-rdiff` where the backups are stored.|
|LRESTORE_DIRNAME|`restore`|Name of the directory in `/srv/ozo-rdiff` for restoring files into.|
|RDEF_INCLUDES|`/etc,/home,/root,/usr/local,/var`|Directories to _include_ in the backups of _all_ remote systems.|
|RDEF_EXCLUDES|`/,/var/lib/mysql`|Directories to _exclude_ from the backups of _all_ remote systems.|
|LFSCK_DAY|`1`|Day of the week to check the volume's filesystem: Sunday=0, Monday=1, Tuesday=2, Wednesday=3, Thursday=4, Friday=5 and Saturday=6 (7 also means Sunday). XFS volumes are checked read-only with `xfs_repair -n`; other filesystems with `fsck -p`, which repairs only what is safe to repair unattended.|

A path more specific than another wins: `/var/lib/mysql` is excluded even though `/var` is included, and an include such as `/var/www` is backed up even under an excluded `/var`.

`/etc/ozo-rdiff-backup.conf` may also set `RAGE` (see below) as the default for every remote system.

### Create remote system configuration files
In `/etc/ozo-rdiff-backup.conf.d`, using `ozo-rdiff-remote-host.conf.example` as a template, create one configuration file for each remote system. The file name must end in `conf`, for example `rdiff-host.example.com.conf`. The script runs these files, and `/etc/ozo-rdiff-backup.conf`, as code, as `root`, so it only reads files that are owned by `root` and not writable by group or others.

|Variable|Example value|Description|
|--------|-------------|-----------|
|RHOSTUSER|`root`|User that runs rdiff-backup on the remote system.|
|RHOSTFQDN|`"rdiff-host.example.com"`|Fully qualified domain name of the remote system.|
|RSSHPORT|`22`|SSH port on the remote system. Optional; the default is 22.|
|RHOST_INCLUDES|`"/srv/plex,/usr/lib/plexmediaserver"`|Comma-separated list of _additional_ directories to include for this remote system.|
|RHOST_EXCLUDES|`"/var/lib/pgsql"`|Comma-separated list of _additional_ directories to exclude for this remote system.|
|RAGE|`180`|How many days of history to keep. Increments older than this are removed after each backup. Required in each file unless `/etc/ozo-rdiff-backup.conf` sets a default `RAGE`.|

Each remote system's backup is stored in `/srv/ozo-rdiff/backup/RHOSTFQDN` (with the default `LBACKUP_DIRNAME`).

### Configure cron
Modify `/etc/cron.d/ozo-rdiff-backup` to suit your scheduling needs. The default configuration runs `ozo-rdiff-backup.sh` every day at 6:00am. A run that starts while another is still running logs an error and exits without doing anything.

### Set up SSH
The rdiff-backup system connects to each remote system as `RHOSTUSER` with an SSH key and no password. The key is made on the rdiff-backup system and installed on each remote system, limited so that it can only start a read-only rdiff-backup server.

On the _rdiff-backup system_ (as `root`), create a key if `root` doesn't have one yet, and show its public half:

```bash
ssh-keygen -t ed25519
cat /root/.ssh/id_ed25519.pub
```

On each _remote system_ (as `root`), add the public key to `/root/.ssh/authorized_keys` on one line, starting with these options, where `192.0.2.10` is the rdiff-backup system's address:

```text
restrict,from="192.0.2.10",command="rdiff-backup server --restrict-mode read-only" ssh-ed25519 AAAA... root@backup.example.com
```

The key can then only start a read-only rdiff-backup server, only from the rdiff-backup system, with no forwarding and no terminal. If the remote system allows `root` to log in with a password, `ssh-copy-id root@rdiff-host.example.com` (run on the rdiff-backup system) installs the key too; add the options to the line it writes afterwards.

The script connects in batch mode and can't accept an unknown host key itself, so record each remote system's host key on the rdiff-backup system first. Fetch the key without logging in, and show its fingerprint. Use the same host name as `RHOSTFQDN` in the job's configuration file, and the remote system's SSH port (`RSSHPORT`) after `-p`:

```bash
KEYFILE="$(mktemp)"
ssh-keyscan -p 22 -t ed25519 rdiff-host.example.com > "${KEYFILE}"
ssh-keygen -lf "${KEYFILE}"
```

On the _remote system_, show the fingerprint of its own host key:

```bash
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

Compare the two `SHA256:` fingerprints. If they don't match, don't add the key; find out why first, because a mismatch can mean that something is intercepting the connection. If they match, add the key to `root`'s known hosts on the rdiff-backup system:

```bash
cat "${KEYFILE}" >> /root/.ssh/known_hosts
rm -f "${KEYFILE}"
```

Then check the whole path the script uses, through the forced command, from the rdiff-backup system. It prints `Server OK` when the key, the host key and rdiff-backup on the remote system all work:

```bash
rdiff-backup --api-version 201 --remote-schema "ssh -o BatchMode=yes -C -p 22 {h} rdiff-backup server --restrict-mode read-only" test root@rdiff-host.example.com::/
```

The script runs the same check at the start of each job.

## Usage
```bash
/usr/sbin/ozo-rdiff-backup.sh
```

The script takes no arguments; cron runs it as described in [Configure cron](#configure-cron). It must run as `root`.

The exit status is 0 when every backup succeeds and 1 on any failure, including a missing or unsafe configuration file and another run holding the lock.

Messages go to the system log with facility `local0` and the tag `ozo-rdiff-backup`, along with the output of the tools the script runs. Find them with `journalctl -t`:

```bash
journalctl -t ozo-rdiff-backup --since today
```

Versions 1.0.1 and earlier used the tag `OZO Rdiff-Backup`, which `journalctl -t` can't find because of the space; if your monitoring searches for it, change it to `ozo-rdiff-backup`.

## Restore
Restore as `root` on the rdiff-backup system, into the restore directory, and then copy the files back to the remote system. Don't restore while a backup might start: the script's lock doesn't cover commands you run by hand.

1. Mount the backup volume (the script unmounts it after each run):

    ```bash
    mount UUID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx /srv/ozo-rdiff
    ```

2. List the dates you can restore from, for a file or a directory:

    ```bash
    rdiff-backup list increments /srv/ozo-rdiff/backup/rdiff-host.example.com/etc
    ```

3. Restore the latest version, or the version from a given time ago with `--at`. `--at` takes an age, such as `1D` (one day) or `2W` (two weeks), or a date and time.

    ```bash
    rdiff-backup restore /srv/ozo-rdiff/backup/rdiff-host.example.com/etc /srv/ozo-rdiff/restore/etc
    rdiff-backup restore --at 1D /srv/ozo-rdiff/backup/rdiff-host.example.com/etc/hosts /srv/ozo-rdiff/restore/hosts
    ```

4. Copy the restored files to the remote system, for example with `scp` or `rsync`, and then unmount the volume:

    ```bash
    umount /srv/ozo-rdiff
    ```

Restored files keep their original owners and permissions, because rdiff-backup records them with each backup.

## Monitoring
A backup that fails silently is found only when you need it. Look for errors from the last day:

```bash
journalctl -t ozo-rdiff-backup -p err --since yesterday
```

A run that failed logs `Rdiff-Backup finished with errors.` Your monitoring system can alert on that line, or on the exit status if it runs the script itself. Watch the free space on the backup volume too; increments grow with every change on the remote systems until they are older than `RAGE` days.

## Testing
The tests use [Bats](https://github.com/bats-core/bats-core) with `bats-support` and `bats-assert`, and `shellcheck`.

* Unit tests run on any Linux machine, with no network, block devices or `root`, because every external command is replaced by a stub (a stand-in script that records how it was called):

    ```bash
    bats tests/unit
    ```

* Integration tests run only when asked, as `root` on a disposable machine such as the OZO Linux Lab, never on a real backup server. They back up a real remote host over SSH, through the forced command above, onto a loop-device volume; run several backups at faked dates; check pruning and selection; and restore and compare files. `OZO_IT_REMOTE` names the remote host (default `ozo-lab-debian13`), which must accept an unrestricted `root` SSH login from this machine for setting up and cleaning up:

    ```bash
    OZO_RDIFF_INTEGRATION=1 bats tests/integration
    ```

    With the variable set, the tests fail if they aren't run as `root`, instead of skipping, so a run that tested nothing can't pass.

* The package test installs, upgrades from an older RPM and removes the package inside throwaway Enterprise Linux containers. On an Enterprise Linux machine with `git`, `rpmbuild`, `rpmlint` and `podman`, this builds the older release from git (default `v1.0.1`) and this tree's RPM, both unsigned, and runs the test in AlmaLinux 10 and 9 containers. If the tree you run it from isn't a git clone, set `OZO_RDIFF_GIT_DIR` to a git clone of this repository that has the older release's tag:

    ```bash
    OZO_RDIFF_GIT_DIR=/path/to/clone bash tests/package/run-package-test.sh
    ```

* To build an unsigned test RPM in a scratch tree on an Enterprise Linux machine, without touching `/srv/rpmbuild` or needing the signing key, set two variables that the build hosts leave unset:

    ```bash
    OZO_RPMBUILD_TOPDIR=/var/tmp/rpmbuild-test OZO_RPMBUILD_NOSIGN=1 bash ozo-rpmbuild.sh
    ```

## Notes
* [Change log](CHANGELOG.md)
* [Security policy](SECURITY.md): how to report a security problem.
* Please visit [One Zero One](https://onezeroone.dev) to learn more about my other work.

## License
Copyright (C) 2021-2026 Andy Lievertz.

This script is free software, released under the [GNU General Public License, version 2](LICENSE) only (SPDX: `GPL-2.0-only`). It comes with no warranty, to the extent permitted by law; see sections 11 and 12 of the licence.

## Trademarks
Red Hat and Red Hat Enterprise Linux are trademarks or registered trademarks of Red Hat, Inc. or its subsidiaries in the United States and other countries. AlmaLinux is a trademark of the AlmaLinux OS Foundation. Rocky Linux is a trademark of the Rocky Enterprise Software Foundation. Debian is a registered trademark owned by Software in the Public Interest, Inc. MySQL is a registered trademark of Oracle and/or its affiliates. Linux® is the registered trademark of Linus Torvalds in the U.S. and other countries. Claude and Claude Code are trademarks of Anthropic. This project isn't affiliated with, sponsored by or endorsed by any of these organisations; their names are used only to identify the software that the script works with or was built with.

## Acknowledgements
This project was developed with Claude (Anthropic) through Claude Code, working as a consultant alongside the agents Linny (Linux code review, fixes and tests), PaulBlart (security review), Lawra (licensing review), Commela (comments and documentation) and Contesta (test audit). The consultant and the agents are all Claude, run with different instructions. The maintainer, Andy Lievertz, directed and reviewed all of this work and remains responsible for it.
