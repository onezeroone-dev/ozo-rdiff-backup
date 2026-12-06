#!/usr/bin/env bats
# ozo-rpmbuild.sh, run from a copy of the release files with no .git (as on
# the build hosts), with stub rpm, rpmlint and rpmbuild on PATH. The stub rpm
# answers -E %{?rhel} and -E %{?dist} from STUB_RHEL and STUB_DIST, and its
# --addsign fails unless the RPM it is given exists, which the stub rpmbuild
# creates under %_topdir with the %{dist} tag, as rpmbuild does.
# Run: bats tests/unit

setup() {
    bats_load_library bats-support
    bats_load_library bats-assert
    ROOT="$(cd "${BATS_TEST_DIRNAME}/../.." && pwd)"
    NAME="ozo-rdiff-backup"
    VERSION="$(sed -n 's/^Version: *//p' "${ROOT}/${NAME}.spec")"
    export CALLS="${BATS_TEST_TMPDIR}/calls.log"
    : > "${CALLS}"
    local bin="${BATS_TEST_TMPDIR}/bin"
    mkdir -p "${bin}"
    cat > "${bin}/rpm" <<'STUB'
#!/bin/bash
printf 'rpm %s\n' "$*" >> "${CALLS}"
case "$1" in
    -E)
        case "$2" in
            '%{?rhel}') printf '%s\n' "${STUB_RHEL-10}" ;;
            '%{?dist}') printf '%s\n' "${STUB_DIST-.el${STUB_RHEL-10}}" ;;
            *) echo "stub rpm: unexpected macro $2" >&2; exit 1 ;;
        esac ;;
    --addsign) [[ -f "$2" ]] || { echo "stub rpm: $2: No such file" >&2; exit 1; } ;;
    *) echo "stub rpm: unexpected $*" >&2; exit 1 ;;
esac
STUB
    cat > "${bin}/rpmlint" <<'STUB'
#!/bin/bash
printf 'rpmlint %s\n' "$*" >> "${CALLS}"
exit "${STUB_RPMLINT_RC:-0}"
STUB
    cat > "${bin}/rpmbuild" <<'STUB'
#!/bin/bash
printf 'rpmbuild %s\n' "$*" >> "${CALLS}"
topdir="" mode="" spec=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --define) [[ "$2" == "_topdir "* ]] && topdir="${2#_topdir }"; shift 2 ;;
        -bs|-bb) mode="$1"; shift ;;
        *) spec="$1"; shift ;;
    esac
done
[[ -n "${topdir}" ]] || { echo "stub rpmbuild: no _topdir given" >&2; exit 1; }
if [[ "${mode}" == "-bb" ]]; then
    name="$(sed -n 's/^Name: *//p' "${spec}")"
    version="$(sed -n 's/^Version: *//p' "${spec}")"
    mkdir -p "${topdir}/RPMS/noarch"
    : > "${topdir}/RPMS/noarch/${name}-${version}-1${STUB_DIST-.el${STUB_RHEL-10}}.noarch.rpm"
fi
STUB
    chmod 0755 "${bin}"/*
    export PATH="${bin}:${PATH}"
    # A release tree: the files the build needs, and no .git
    RELEASE="${BATS_TEST_TMPDIR}/${NAME}-release"
    mkdir -p "${RELEASE}"
    cp "${ROOT}"/{ozo-rpmbuild.sh,ozo-rdiff-backup.spec,ozo-rdiff-backup.rpmlintrc,LICENSE,README.md,CHANGELOG.md,ozo-rdiff-backup,ozo-rdiff-backup.conf,ozo-rdiff-backup.sh,ozo-rdiff-remote-host.conf.example} "${RELEASE}/"
    export OZO_RPMBUILD_TOPDIR="${BATS_TEST_TMPDIR}/rpmbuild"
    export TMPDIR="${BATS_TEST_TMPDIR}/tmp"
    mkdir -p "${TMPDIR}"
    unset OZO_RPMBUILD_NOSIGN
    # Run from somewhere with none of the project's files, so the script must find its own
    cd "${BATS_TEST_TMPDIR}" || return 1
}

# The lint, build and sign calls in order (without the rpmlint --help probe)
build_calls() {
    grep -E '^(rpmlint|rpmbuild|rpm --addsign)' "${CALLS}" | grep -v -- '^rpmlint --help'
}

rpm_path() {
    printf '%s/RPMS/noarch/%s-%s-1%s.noarch.rpm' "${OZO_RPMBUILD_TOPDIR}" "${NAME}" "${VERSION}" "${1}"
}

@test "builds from a release tree with no .git, run from another directory" {
    cd "${BATS_TEST_TMPDIR}"
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    run tar -tzf "${OZO_RPMBUILD_TOPDIR}/SOURCES/${NAME}-${VERSION}.tar.gz"
    assert_success
    assert_line "${NAME}-${VERSION}/${NAME}.sh"
    assert_line "${NAME}-${VERSION}/LICENSE"
    cmp "${ROOT}/${NAME}.spec" "${OZO_RPMBUILD_TOPDIR}/SPECS/${NAME}.spec"
}

@test "lints, builds the source and binary RPMs in the tree it filled, then signs" {
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    run build_calls
    assert_line --index 0 "rpmlint ${OZO_RPMBUILD_TOPDIR}/SPECS/${NAME}.spec"
    assert_line --index 1 "rpmbuild --define _topdir ${OZO_RPMBUILD_TOPDIR} -bs ${OZO_RPMBUILD_TOPDIR}/SPECS/${NAME}.spec"
    assert_line --index 2 "rpmbuild --define _topdir ${OZO_RPMBUILD_TOPDIR} -bb ${OZO_RPMBUILD_TOPDIR}/SPECS/${NAME}.spec"
    assert_line "rpm --addsign $(rpm_path .el10)"
}

@test "EL9: signs the .el9 RPM" {
    export STUB_RHEL=9
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    grep -qxF "rpm --addsign $(rpm_path .el9)" "${CALLS}"
}

@test "the signed RPM's name follows %{dist}, as rpmbuild names it" {
    export STUB_DIST=".el10_9"
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    grep -qxF "rpm --addsign $(rpm_path .el10_9)" "${CALLS}"
}

@test "OZO_RPMBUILD_NOSIGN=1 builds but doesn't sign" {
    export OZO_RPMBUILD_NOSIGN=1
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    assert_output --partial "OZO_RPMBUILD_NOSIGN=1: not signing"
    [[ -f "$(rpm_path .el10)" ]]
    run grep -c -- '--addsign' "${CALLS}"
    assert_output "0"
}

@test "any other OZO_RPMBUILD_NOSIGN value still signs" {
    export OZO_RPMBUILD_NOSIGN=0
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    grep -qxF "rpm --addsign $(rpm_path .el10)" "${CALLS}"
}

@test "an rpmlint error stops the build before rpmbuild and signing" {
    export STUB_RPMLINT_RC=1
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_failure
    run grep -c -E '^rpmbuild|--addsign' "${CALLS}"
    assert_output "0"
}

@test "a host that isn't Enterprise Linux is refused" {
    export STUB_RHEL="" STUB_DIST=""
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_failure
    run grep -c '^rpmbuild' "${CALLS}"
    assert_output "0"
}

@test "a missing file stops the build before rpmbuild" {
    rm "${RELEASE}/LICENSE"
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_failure
    run grep -c '^rpmbuild' "${CALLS}"
    assert_output "0"
}

@test "the staging directory is removed afterwards" {
    run bash "${RELEASE}/ozo-rpmbuild.sh"
    assert_success
    run find "${TMPDIR}" -mindepth 1
    assert_output ""
}
