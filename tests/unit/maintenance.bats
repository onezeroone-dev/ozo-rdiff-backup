#!/usr/bin/env bats
# Increment pruning (ozo-rdiff-maintenance).

load test_helper

setup() {
    common_setup
    source_script
    RHOSTFQDN="host.example.com"
    RAGE=180
    RHOSTFQDN_INCREMENTS_DIR="${LMOUNTPOINT}/backup/host.example.com"
    # Many increments, as "list increments" would print them
    {
        echo "Found 3 increments:"
        echo "    increments.2026-01-01T06:00:00Z.dir   Thu Jan  1 06:00:00 2026"
        echo "    increments.2026-01-02T06:00:00Z.dir   Fri Jan  2 06:00:00 2026"
        echo "    increments.2026-01-03T06:00:00Z.dir   Sat Jan  3 06:00:00 2026"
        echo "Current mirror: Sun Jan  4 06:00:00 2026"
    } > "${STUB_DIR}/list"
}

@test "pruning removes increments older than RAGE days" {
    run ozo-rdiff-maintenance
    assert_success
    run calls_matching "[remove] [increments]"
    assert_output --partial "[--older-than] [180D] [${LMOUNTPOINT}/backup/host.example.com]"
}

@test "pruning passes --force before the action, where rdiff-backup 2.2 accepts it" {
    run ozo-rdiff-maintenance
    run calls_matching "[remove] [increments]"
    assert_output --partial "[--force] [remove] [increments]"
}

@test "pruning with nothing old enough (rdiff-backup warning status 2) is a success" {
    RDIFF_REMOVE_RC=2 run ozo-rdiff-maintenance
    assert_success
}

@test "pruning that fails (rdiff-backup error status 1) is a failure" {
    RDIFF_REMOVE_RC=1 run ozo-rdiff-maintenance
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err host.example.com: Unable to remove increments"
}

@test "pruning with a file error (status bit 4) is a failure, alone or with the warning bit" {
    local rc
    for rc in 4 6; do
        : > "${STUB_DIR}/log"
        RDIFF_REMOVE_RC=${rc} run ozo-rdiff-maintenance
        assert_failure
        run cat "${STUB_DIR}/log"
        assert_output --partial "local0.err host.example.com: Unable to remove increments older than 180 days"
    done
}

@test "pruning with only a file warning (status bit 8) is a success" {
    RDIFF_REMOVE_RC=8 run ozo-rdiff-maintenance
    assert_success
}
