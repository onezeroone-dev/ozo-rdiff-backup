#!/bin/bash
# Package test: install an older ozo-rdiff-backup RPM, change its configuration
# the way an operator would, upgrade to the new RPM, check that nothing the
# operator changed was lost, remove it, then install the new RPM fresh.
#
# Runs INSIDE a throwaway EL container (it installs EPEL and packages), for
# example on the OZO Linux Lab AlmaLinux VM:
#   podman run --rm -v <dir with old.rpm and new.rpm>:/pkgs:ro,Z \
#       -v "$PWD/tests/package/install-upgrade-remove.sh":/t.sh:ro,Z \
#       quay.io/almalinuxorg/almalinux:10 /t.sh
# Never run it on a real machine. To build old.rpm (an earlier release, from
# git) and new.rpm (this tree, unsigned) and run this in EL10 and EL9
# containers in one step, use run-package-test.sh next to it; build-old-rpm.sh
# builds old.rpm on its own.
# Exit status: 0 when every check passes, 1 otherwise.

set -u

FAIL=0
check() {
    # check DESCRIPTION COMMAND...: run COMMAND and report PASS or FAIL
    local description="$1"; shift
    if "$@"; then echo "PASS ${description}"; else echo "FAIL ${description}"; FAIL=1; fi
}
# shellcheck disable=SC2317  # called through check
mode_is() { [[ "$(stat -c '%a:%U' "$1")" == "$2" ]]; }

dnf -q -y install epel-release > /dev/null 2>&1 || { echo "FAIL install epel-release"; exit 1; }

# The old package (it declares no dependencies beyond bash)
check "old package installs" rpm -i /pkgs/old.rpm

# What an operator changes after installing
sed -i 's/^LUUID=.*/LUUID="aaaa-bbbb"/' /etc/ozo-rdiff-backup.conf
printf 'RHOSTUSER=root\nRHOSTFQDN=h.example.com\nRAGE=30\n' > /etc/ozo-rdiff-backup.conf.d/h.conf
sed -i 's/^00 06/30 02/' /etc/cron.d/ozo-rdiff-backup

# Upgrade
check "upgrade installs the new package and its dependencies" dnf -q -y install /pkgs/new.rpm
check "rdiff-backup came in as a dependency" rpm -q rdiff-backup
check "main configuration kept (noreplace)" grep -q aaaa-bbbb /etc/ozo-rdiff-backup.conf
check "cron schedule kept (noreplace)" grep -q '^30 02' /etc/cron.d/ozo-rdiff-backup
check "job file kept" grep -q h.example.com /etc/ozo-rdiff-backup.conf.d/h.conf
check "/srv/ozo-rdiff is 0700 root" mode_is /srv/ozo-rdiff 700:root
check "conf.d is 0750 root" mode_is /etc/ozo-rdiff-backup.conf.d 750:root
check "script is 0755 root" mode_is /usr/sbin/ozo-rdiff-backup.sh 755:root
check "licence file installed" test -f /usr/share/licenses/ozo-rdiff-backup/LICENSE
check "documentation directory is 0755 root" mode_is /usr/share/doc/ozo-rdiff-backup 755:root
check "licence directory is 0755 root" mode_is /usr/share/licenses/ozo-rdiff-backup 755:root
VERIFY="$(rpm -V ozo-rdiff-backup | grep -v ' c /etc/')"
check "rpm -V shows changes only to configuration files" test -z "${VERIFY}"

# The script runs, and fails cleanly (exit 1) with no backup device present
/usr/sbin/ozo-rdiff-backup.sh
RC=$?
check "script exits 1 when the backup device is missing" test "${RC}" -eq 1

# Remove
check "package removes" dnf -q -y remove ozo-rdiff-backup
check "script removed" test ! -e /usr/sbin/ozo-rdiff-backup.sh
check "changed configuration saved as .rpmsave" test -f /etc/ozo-rdiff-backup.conf.rpmsave
check "operator's job file left in place" test -f /etc/ozo-rdiff-backup.conf.d/h.conf

# Fresh install
check "fresh install" dnf -q -y install /pkgs/new.rpm
check "fresh /srv/ozo-rdiff is 0700 root" mode_is /srv/ozo-rdiff 700:root

exit "${FAIL}"
