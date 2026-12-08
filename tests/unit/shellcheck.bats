#!/usr/bin/env bats
# shellcheck passes on every shell script in the repo. shellcheck is required
# (see the README's Testing section): without it these tests fail rather than
# skip, so a machine that can't lint doesn't report green.

load test_helper

setup() {
    load_bats_libs
    command -v shellcheck > /dev/null || fail "shellcheck is required to run the unit tests; install it"
}

@test "shellcheck passes on ozo-rdiff-backup.sh" {
    run shellcheck -s bash "${SCRIPT}"
    assert_success
}

@test "shellcheck passes on ozo-rpmbuild.sh" {
    run shellcheck -s bash "${REPO_ROOT}/ozo-rpmbuild.sh"
    assert_success
}

@test "shellcheck passes on the test helpers and package test scripts" {
    run shellcheck -s bash "${REPO_ROOT}/tests/unit/test_helper.bash" "${REPO_ROOT}/tests/integration/integration_helper.bash" "${REPO_ROOT}/tests/integration/non_root_helper.bash" "${REPO_ROOT}/tests/package/install-upgrade-remove.sh" "${REPO_ROOT}/tests/package/build-old-rpm.sh" "${REPO_ROOT}/tests/package/run-package-test.sh"
    assert_success
}

@test "shellcheck passes on the ozo-rdiff-reader wrapper (POSIX sh)" {
    run shellcheck -s sh "${REPO_ROOT}/ozo-rdiff-reader"
    assert_success
}
