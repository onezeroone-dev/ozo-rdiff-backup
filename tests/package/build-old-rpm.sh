#!/bin/bash
# Builds the older ozo-rdiff-backup RPM that the package test upgrades from,
# unsigned, from a git ref, in a private scratch rpmbuild tree.
#
# Usage: bash tests/package/build-old-rpm.sh [REF] [OUTDIR]
#   REF     the release to build (default v1.0.1)
#   OUTDIR  where to write old.rpm (default the current directory)
# Environment: OZO_RDIFF_GIT_DIR, a git clone that has REF (default the top of
# this source tree, which must then be a git clone, not a synced copy). For
# example, on a lab VM:
#   git clone https://github.com/onezeroone-dev/ozo-rdiff-backup.git /var/tmp/ozo-rdiff-backup-git
#   OZO_RDIFF_GIT_DIR=/var/tmp/ozo-rdiff-backup-git bash tests/package/build-old-rpm.sh v1.0.1 /var/tmp/pkgs
#
# Why not the old ozo-rpmbuild.sh: 1.0.1's signs and hard-codes /srv/rpmbuild.
# This does what it did without either: "git archive" of REF as Source0
# (named from the old spec's Version, prefix NAME-VERSION/), then
# "rpmbuild -bb" on the old spec with its own _topdir. Runs on an Enterprise
# Linux machine with git and rpmbuild; touches nothing outside the scratch tree
# and OUTDIR.
# Exit status: 0 when old.rpm is written, non-zero otherwise.

set -euo pipefail

NAME="ozo-rdiff-backup"
REF="${1:-v1.0.1}"
OUTDIR="${2:-.}"
GITDIR="${OZO_RDIFF_GIT_DIR:-$(cd "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)}"

# Determine if GITDIR is not a git clone with REF
if ! git -C "${GITDIR}" rev-parse --verify --quiet "${REF}^{commit}" > /dev/null
then
    echo "${0}: ${GITDIR} is not a git clone with ${REF}; set OZO_RDIFF_GIT_DIR to one (see the header)." >&2
    exit 1
fi

# Read the version from the old spec
VERSION="$(git -C "${GITDIR}" show "${REF}:${NAME}.spec" | sed -n 's/^Version:[[:space:]]*//p')"
if [[ -z "${VERSION}" ]]
then
    echo "${0}: no Version in ${REF}:${NAME}.spec." >&2
    exit 1
fi

# A private scratch rpmbuild tree, removed on exit
TOPDIR="$(mktemp -d)"
trap 'rm -rf -- "${TOPDIR}"' EXIT
mkdir -p -- "${TOPDIR}/SOURCES" "${TOPDIR}/SPECS" "${OUTDIR}"

# Source0 from git; core.autocrlf=false keeps the blobs' LF line endings even
# where the old tree has no .gitattributes
git -C "${GITDIR}" -c core.autocrlf=false archive --format=tar.gz \
    --prefix="${NAME}-${VERSION}/" -o "${TOPDIR}/SOURCES/${NAME}-${VERSION}.tar.gz" "${REF}"
git -C "${GITDIR}" show "${REF}:${NAME}.spec" > "${TOPDIR}/SPECS/${NAME}.spec"

# Build the binary RPM
rpmbuild --define "_topdir ${TOPDIR}" -bb "${TOPDIR}/SPECS/${NAME}.spec"

# Copy out the one RPM built
mapfile -t RPMS < <(find "${TOPDIR}/RPMS" -name "${NAME}-${VERSION}-*.rpm")
if [[ ${#RPMS[@]} -ne 1 ]]
then
    echo "${0}: expected one ${NAME}-${VERSION} RPM, found ${#RPMS[@]}." >&2
    exit 1
fi
cp -- "${RPMS[0]}" "${OUTDIR}/old.rpm"
echo "Built ${OUTDIR}/old.rpm from ${REF} (${NAME} ${VERSION}, unsigned)."
