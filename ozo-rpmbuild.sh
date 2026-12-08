#!/bin/bash
# Script Name: ozo-rpmbuild.sh
# Description: Builds, lints and signs the ozo-rdiff-backup RPM on an AlmaLinux (EL) build host. Run it from the top of the source tree (a git clone or an extracted release tarball; no .git directory is needed), as the user that owns the RPM build tree and the signing key. The RPM is built for the EL release of the host it runs on.
# Usage      : bash ozo-rpmbuild.sh
# Environment: for test builds only, and unset on the build hosts: OZO_RPMBUILD_TOPDIR, the rpmbuild tree to use instead of /srv/rpmbuild (always passed to rpmbuild as %_topdir, so the build uses the tree this script filled); OZO_RPMBUILD_NOSIGN=1 skips "rpm --addsign" (unsigned test build).
# Copyright  : Copyright (C) 2021-2026 Andy Lievertz
# License    : GNU General Public License, version 2 only (GPL-2.0-only). This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License version 2 as published by the Free Software Foundation. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the LICENSE file or https://www.gnu.org/licenses/old-licenses/gpl-2.0.html for details.
# SPDX-License-Identifier: GPL-2.0-only
# Exit codes : 0 success; non-zero on any failure.

set -euo pipefail

# Set variables
NAME="ozo-rdiff-backup"
VERSION="2.0.0"
ARCH="noarch"
PKRELE="1"
TOPDIR="${OZO_RPMBUILD_TOPDIR:-/srv/rpmbuild}"
SOURCESDIR="${TOPDIR}/SOURCES"
SPECSDIR="${TOPDIR}/SPECS"
SPECFILE="${NAME}.spec"
SPECPATH="${SPECSDIR}/${SPECFILE}"
TARPATH="${SOURCESDIR}/${NAME}-${VERSION}.tar.gz"
RPMSPATH="${TOPDIR}/RPMS"
ASSETS=( LICENSE README.md CHANGELOG.md ozo-rdiff-backup ozo-rdiff-backup.conf ozo-rdiff-backup.sh ozo-rdiff-remote-host.conf.example )

# Work from the directory that holds this script (the top of the source tree)
cd "$( dirname -- "${BASH_SOURCE[0]}" )"

# Find the EL release and dist tag of this build host at run time
OSRELE="$( rpm -E '%{?rhel}' )"
DIST="$( rpm -E '%{?dist}' )"
# Determine if this is not an Enterprise Linux build host
if [[ -z "${OSRELE}" ]]
then
    # Not an Enterprise Linux build host; report and exit
    echo "${0}: this host doesn't define %{rhel}; build on an EL (AlmaLinux) build host." >&2
    exit 1
fi
# Set the path of the binary RPM
RPMPATH="${RPMSPATH}/${ARCH}/${NAME}-${VERSION}-${PKRELE}${DIST}.${ARCH}.rpm"

# Read the version from the spec file
SPECVERSION="$( sed -n 's/^Version:[[:space:]]*//p' "${SPECFILE}" )"
# Determine if the spec's version does not match this script's
if [[ "${SPECVERSION}" != "${VERSION}" ]]
then
    # Versions do not match; report and exit
    echo "${0}: ${SPECFILE} has Version ${SPECVERSION}, but this script builds ${VERSION}." >&2
    exit 1
fi

# Create a private temporary directory, removed on exit
WORKDIR="$( mktemp -d )"
trap 'rm -rf -- "${WORKDIR}"' EXIT

# Copy in file assets
mkdir -- "${WORKDIR}/${NAME}-${VERSION}"
cp -- "${ASSETS[@]}" "${WORKDIR}/${NAME}-${VERSION}/"

# Create a gzipped tarball in SOURCES, replacing any earlier one
mkdir -p -- "${SOURCESDIR}" "${SPECSDIR}"
rm -f -- "${TARPATH}"
tar cfvz "${TARPATH}" -C "${WORKDIR}" "${NAME}-${VERSION}"

# Copy the spec file to SPECS, replacing any earlier one
rm -f -- "${SPECPATH}"
cp -- "${SPECFILE}" "${SPECSDIR}/"

# Set the rpmlint options with the filters in ozo-rdiff-backup.rpmlintrc; some filters apply only to rpmlint 1.x (EL9) or 2.x (EL10), so tell 2.x not to report the ones it does not use (1.x has no such option and does not report them)
RPMLINTOPTS=( --file "${NAME}.rpmlintrc" )
# Determine if rpmlint supports --ignore-unused-rpmlintrc
if rpmlint --help 2>&1 | grep -q -- '--ignore-unused-rpmlintrc'
then
    # Option is supported; add it
    RPMLINTOPTS+=( --ignore-unused-rpmlintrc )
fi

# Lint the spec, build the source and binary RPMs, lint the binary RPM, and sign it
rpmlint "${SPECPATH}"
rpmbuild --define "_topdir ${TOPDIR}" -bs "${SPECPATH}"
rpmbuild --define "_topdir ${TOPDIR}" -bb "${SPECPATH}"
rpmlint "${RPMLINTOPTS[@]}" "${RPMPATH}"
# Determine if this is a test build that skips signing
if [[ "${OZO_RPMBUILD_NOSIGN:-0}" == "1" ]]
then
    # Test build; report and do not sign
    echo "OZO_RPMBUILD_NOSIGN=1: not signing ${RPMPATH}"
else
    # Not a test build; sign the RPM
    rpm --addsign "${RPMPATH}"
fi
# Report success
echo "Built ${RPMPATH} for EL${OSRELE}."
