Name:      ozo-rdiff-backup
Version:   2.0.1
Release:   1%{?dist}
Summary:   Automates the use of rdiff-backup
BuildArch: noarch

License:   GPL-2.0-only
URL:       https://github.com/onezeroone-dev/ozo-rdiff-backup
Source0:   %{name}-%{version}.tar.gz

Requires:  bash
Requires:  coreutils
Requires:  cronie
Requires:  crontabs
Requires:  openssh-clients
Requires:  rdiff-backup >= 2.2
Requires:  util-linux

%description
This script automates the use of rdiff-backup to perform incremental backups
of remote Linux systems over SSH. It mounts a dedicated volume, generates an
increment, removes increments older than the configured age, and takes the
volume offline again.

%prep
%setup -q

%build
# Nothing to build: the package installs a shell script and its configuration.

%install
install -D -p -m 0644 ozo-rdiff-backup.conf %{buildroot}%{_sysconfdir}/ozo-rdiff-backup.conf
install -D -p -m 0644 ozo-rdiff-backup %{buildroot}%{_sysconfdir}/cron.d/ozo-rdiff-backup
install -D -p -m 0644 ozo-rdiff-remote-host.conf.example %{buildroot}%{_sysconfdir}/ozo-rdiff-backup.conf.d/ozo-rdiff-remote-host.conf.example
install -D -p -m 0755 ozo-rdiff-backup.sh %{buildroot}%{_sbindir}/ozo-rdiff-backup.sh
install -d -m 0700 %{buildroot}/srv/ozo-rdiff

%files
# Set default attributes so the doc and licence directories are 0755; a default ACL on the build tree would otherwise make them 0775
%defattr(-,root,root,0755)
%license LICENSE
%doc README.md CHANGELOG.md
%config(noreplace) %attr(0644,root,root) %{_sysconfdir}/ozo-rdiff-backup.conf
%config(noreplace) %attr(0644,root,root) %{_sysconfdir}/cron.d/ozo-rdiff-backup
%dir %attr(0750,root,root) %{_sysconfdir}/ozo-rdiff-backup.conf.d
%config(noreplace) %attr(0644,root,root) %{_sysconfdir}/ozo-rdiff-backup.conf.d/ozo-rdiff-remote-host.conf.example
%attr(0755,root,root) %{_sbindir}/ozo-rdiff-backup.sh
%dir %attr(0700,root,root) /srv/ozo-rdiff

%changelog
* Mon Dec 07 2026 One Zero One RPM Manager <repositories@onezeroone.dev> - 2.0.1-1
- Package: set the documentation and licence directories to mode 0755, even
  when the build tree has a default ACL (rpmlint non-standard-dir-perm).

* Mon Dec 07 2026 One Zero One RPM Manager <repositories@onezeroone.dev> - 2.0.0-1
- New: back up a remote system as a non-root user that can read every file
  but not write to them (RHOST_SERVER_COMMAND, ozo-rdiff-reader; see README).
- Increment pruning now works: increments older than RAGE days are removed.
  The first run after upgrading removes the whole backlog; check RAGE first.
- Fix include/exclude order so excludes such as /var/lib/mysql take effect.
- Security: mount the backup volume nosuid,nodev,noexec with root-only
  directories (mode 0700), so local users can't read backups or run copied
  setuid programs.
- Security: refuse configuration files not owned by root or writable by others.
- System log tag is now ozo-rdiff-backup (journalctl -t finds it).
- Security: the README's authorized_keys line now adds
  restrict,from="<backup server address>"; update it on each remote host,
  because upgrading the package doesn't change it.
- Validate hosts through the forced command; log tool errors; exit 1 on any
  failure.
- Unmount the volume again when a run mounted it but couldn't create or
  restrict its directories.
- Fix the fsck day (Sunday=0), lock against overlapping runs; declare
  dependencies; License GPL-2.0-only.

* Sun Aug 03 2025 One Zero One RPM Manager <repositories@onezeroone.dev> - 1.0.1-1
- Minor docstring update

* Fri Feb 26 2021 One Zero One RPM Manager <repositories@onezeroone.dev> - 1.0.0-1
- Initial release
