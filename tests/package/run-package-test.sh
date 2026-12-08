#!/bin/bash
# Runs the package test end to end on an Enterprise Linux machine with git,
# rpmbuild, rpmlint, setfacl (from the acl package) and podman (the OZO Linux
# Lab AlmaLinux VM): builds the old RPM (build-old-rpm.sh) and the new one
# (ozo-rpmbuild.sh, unsigned, in a scratch tree with a group-writable default
# ACL), then runs install-upgrade-remove.sh in a throwaway container for each
# image.
#
# Usage: bash tests/package/run-package-test.sh [IMAGE...]
#   IMAGE  default quay.io/almalinuxorg/almalinux:10 and quay.io/almalinuxorg/almalinux:9
# Environment: OZO_RDIFF_GIT_DIR and OZO_RDIFF_OLD_REF (default v1.0.1), passed
# to build-old-rpm.sh (see its header).
# Never run install-upgrade-remove.sh itself on a real machine; this script only
# runs it inside containers. Pulled images are left in place.
# Exit status: 0 when every image passes, 1 otherwise.

set -euo pipefail

HERE="$(cd "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${HERE}/../.." && pwd)"
if [[ $# -eq 0 ]]
then
    set -- quay.io/almalinuxorg/almalinux:10 quay.io/almalinuxorg/almalinux:9
fi

# A private scratch directory, removed on exit
WORK="$(mktemp -d /var/tmp/ozotest-rb-pkg.XXXXXX)"
trap 'rm -rf -- "${WORK}"' EXIT
mkdir -p -- "${WORK}/pkgs" "${WORK}/rpmbuild"
# Give the new RPM's build tree a group-writable default ACL as a regression test; it overrides rpmbuild's umask 022, so 0775 directories like those in 2.0.0 fail rpmlint and install-upgrade-remove.sh
setfacl -d -m u::rwx,g::rwx,o::rx -- "${WORK}/rpmbuild"

# Build the old and new RPMs
bash "${HERE}/build-old-rpm.sh" "${OZO_RDIFF_OLD_REF:-v1.0.1}" "${WORK}/pkgs"
OZO_RPMBUILD_TOPDIR="${WORK}/rpmbuild" OZO_RPMBUILD_NOSIGN=1 bash "${ROOT}/ozo-rpmbuild.sh"
NEW="$(find "${WORK}/rpmbuild/RPMS" -name 'ozo-rdiff-backup-*.noarch.rpm')"
cp -- "${NEW}" "${WORK}/pkgs/new.rpm"
cp -- "${HERE}/install-upgrade-remove.sh" "${WORK}/t.sh"
chmod 0755 "${WORK}/t.sh"

# Run the test in a throwaway container for each image
FAIL=0
for IMAGE in "$@"
do
    echo "== ${IMAGE}"
    if podman run --rm -v "${WORK}/pkgs:/pkgs:ro,Z" -v "${WORK}/t.sh:/t.sh:ro,Z" "${IMAGE}" /t.sh
    then
        echo "== ${IMAGE}: PASS"
    else
        echo "== ${IMAGE}: FAIL"
        FAIL=1
    fi
done
exit "${FAIL}"
