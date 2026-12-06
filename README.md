# OZO Rdiff Backup Installation and Configuration

> **Upgrading from 1.0.1 or earlier: check `RAGE` first.** Increment pruning never ran before version 1.0.2, so every increment ever made is still on the backup volume. From 1.0.2, each run removes increments older than `RAGE` days for each host, and **the first run after upgrading deletes the whole backlog beyond that age**. Before upgrading, set `RAGE` in every host's configuration file to the history you want to keep, and copy anything older that you need. See [CHANGELOG.md](CHANGELOG.md) for the other changes that affect existing installations.

## Overview
This script automates the use of `rdiff-backup` to perform incremental backups of remote linux systems over SSH. It will mount a dedicated volume to `/srv/ozo-rdiff`, generate an increment, perform increment maintenance, and unmount the volume. It runs with no arguments. When executed, it iterates through the _CONF_ files in `/etc/ozo-rdiff-backup.conf.d` and performs the job.

## Installation and Configuration
Choose an _rdiff-backup system_ for running the script and storing the incremental backups. The hosts that are backed up are the _remote system(s)_.

### Installation
To install this script on your rdiff-backup system, you must first register the One Zero One repository.

#### AlmaLinux 10, Red Hat Enterprise Linux 10, Rocky Linux 10 (RPM)
```bash
rpm -Uvh https://repositories.onezeroone.dev/el/10/noarch/onezeroone-release-latest.el10.noarch.rpm
rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-ONEZEROONE
dnf repolist
dnf -y install ozo-rdiff-backup
```

#### AlmaLinux 9, Red Hat Enterprise Linux 9, Rocky Linux 9 (RPM)
```bash
rpm -Uvh https://repositories.onezeroone.dev/el/9/noarch/onezeroone-release-latest.el9.noarch.rpm
rpm --import /etc/pki/rpm-gpg/RPM-GPG-KEY-ONEZEROONE
dnf repolist
dnf -y install ozo-rdiff-backup
```

#### Debian (DEB)
PENDING.

### Configuration
#### Designate a Partition for Rdiff-Backup Operations
This script requires a dedicated volume that is mounted before running rdiff-backup jobs and unmounted when they are complete. On the rdiff-backup system (as `root`):

* Designate a partition (this could be on an external device) for storing rdiff increments and format it with the filesystem of your choice.
* Obtain the UUID of your filesystem with the `blkid` command.
* Test mounting the partition by UUID with with e.g., where "xxx..." is your `UUID`:

    `mount UUID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx" /srv/ozo-rdiff`

* Unmount the partition

    `umount /srv/ozo-rdiff`

* Add a *noauto* entry in `/etc/fstab` for your UUID, e.g.:

    `UUID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx /srv/ozo-rdiff xfs  noauto,nosuid,nodev,noexec   0 0`

  The script always mounts the volume with `nosuid,nodev,noexec` and restricts the volume's root directory and the backup and restore directories to `root` (mode `0700`), so local users on the rdiff-backup system can't read or run the backed-up files.

#### Configure ozo-rdiff-backup.conf
Edit `/etc/ozo-rdiff-backup.conf` and set `LUUID` to the UUID you identified above. Review the remaining variables:

|Variable|Value|Description|
|--------|-----|-----------|
|LBACKUP_DIRNAME|`backup`|Name of the subdirectory of `/srv/ozo-rdiff` where rdiff increments will be stored.|
|LRESTORE_DIRNAME|`restore`|Name of the subdirectory of `/srv/ozo-rdiff` that can be used for restore operations.|
|RDEF_INCLUDES|`/etc,/home,/root,/usr/local,/var`|Directories that will be _included_ in backup jobs for _all_ remote systems.|
|RDEF_EXCLUDES|`/,/var/lib/mysql`|Directories that will be _excluded_ from backup jobs for _all_ remote systems.|
|LFSCK_DAY|`1`|Day to run fsck, Sunday=0, Monday=1, Tuesday=2, Wednesday=3, Thursday=4, Friday=5, and Saturday=6 (7 also means Sunday). XFS volumes are checked with `xfs_repair -n`; other filesystems with `fsck -p`.|

#### Create Remote Host Configuration File(s)
In `/etc/ozo-rdiff-backup.conf.d`, using `ozo-rdiff-remote-host.conf.example` as a template, create a *CONF* file for each remote system. Configuration file names must end in `.conf`. The script only reads configuration files (this one and `/etc/ozo-rdiff-backup.conf`) that are owned by `root` and not writable by group or others.

|Variable|Example Value|Description|
|--------|-------------|-----------|
|RHOSTUSER|`root`|User that performs rdiff-backup on the remote system.|
|RHOSTFQDN|`"rdiff-host.example.com"`|Fully qualified domain name of the remote system.|
|RSSHPORT|`22`|SSH port for establishing a connection to the remote host.|
|RHOST_INCLUDES|`"/srv/plex,/usr/lib/plexmediaserver"`|Comma-separated list of *additional* inclusions for this remote system.|
|RHOST_EXCLUDES|`"/var/lib/pgsql"`|Comma-separated list of *additional* exclusions for this remote system.|
|RAGE|`180`|How many days of history to keep. Increments older than this are removed after each backup. Required in each file unless `/etc/ozo-rdiff-backup.conf` sets a default `RAGE`.|

### Configure Cron
Modify `/etc/cron.d/ozo-rdiff-backup` to suit your scheduling needs. The default configuration runs `ozo-rdiff-backup.sh` every day at 6:00am.

####  Configure Local and Remote SSH
##### Rdiff-Backup System
On the rdiff-backup system (as `root`):

* Generate SSH keys for the `root` user:

    `# ssh keygen`

* Install your `root` user SSH keys to each of the Remote System(s) with e.g.:

    `ssh-copy-id -i root@rdiff-host.example.com`

##### Remote System(s)
On the remote system(s) (as `root`), install `rdiff-backup`.

* AlmaLinux, Red Hat Enterprise Linux, Rocky Linux (DNF): `dnf install rdiff-backup`
* Debian (APT): `apt-get install rdiff-backup`

Edit `/root/.ssh/authorized_keys` and prepend the rdiff-backup system's key with these options, where `192.0.2.10` is the rdiff-backup system's address:

`restrict,from="192.0.2.10",command="rdiff-backup server --restrict-mode read-only"`

The key can then only start a read-only rdiff-backup server, only from the rdiff-backup system, with no forwarding or terminal. The script checks each remote system with `rdiff-backup test`, which works through this forced command.

## Testing
The tests use [Bats](https://github.com/bats-core/bats-core) with `bats-support` and `bats-assert`, and `shellcheck`.

* Unit tests (any Linux machine; no network, block devices or root needed; every external command is stubbed):

    `bats tests/unit`

* Integration tests (run only when asked; as `root` on a disposable machine such as the OZO Linux Lab, never on a real backup server). They back up a real remote host over SSH through the forced command above onto a loop-device volume, run several backups at faked dates, check pruning and selection, and restore and compare files. `OZO_IT_REMOTE` names the remote host (default `ozo-lab-debian13`), which must accept an unrestricted root SSH login from this machine for setting up and cleaning up:

    `OZO_RDIFF_INTEGRATION=1 bats tests/integration`

* Package test (install, upgrade from an older RPM, and remove, inside a throwaway EL container): see the comments in `tests/package/install-upgrade-remove.sh`.

## Notes
Please visit [One Zero One](https://onezeroone.dev) to learn more about other work.
