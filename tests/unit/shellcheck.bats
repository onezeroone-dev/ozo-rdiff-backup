#!/usr/bin/env bats
# shellcheck passes on every shell script in the repo.

load test_helper

setup() { load_bats_libs; }

@test "shellcheck passes on ozo-rdiff-backup.sh" {
    command -v shellcheck || skip "shellcheck not installed"
    run shellcheck -s bash "${SCRIPT}"
    assert_success
}

@test "shellcheck passes on ozo-rpmbuild.sh" {
    command -v shellcheck || skip "shellcheck not installed"
    run shellcheck -s bash "${REPO_ROOT}/ozo-rpmbuild.sh"
    assert_success
}

@test "shellcheck passes on the test helpers and package test" {
    command -v shellcheck || skip "shellcheck not installed"
    run shellcheck -s bash "${REPO_ROOT}/tests/unit/test_helper.bash" "${REPO_ROOT}/tests/integration/integration_helper.bash" "${REPO_ROOT}/tests/package/install-upgrade-remove.sh"
    assert_success
}
