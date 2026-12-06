#!/usr/bin/env bats
# The weekly filesystem check (ozo-fsck-uuid).

load test_helper

setup() {
    common_setup
    source_script
    # shellcheck source=/dev/null
    source "${CONFIGURATION}"
}

@test "LFSCK_DAY=0 runs on Sunday, as documented (Sunday=0)" {
    LFSCK_DAY=0
    FAKE_DOW_W=0 FAKE_DOW_U=7 run ozo-fsck-uuid
    assert_success
    run calls_matching "fsck"
    assert_output --partial "fsck"
}

@test "LFSCK_DAY=7 also means Sunday" {
    LFSCK_DAY=7
    FAKE_DOW_W=0 FAKE_DOW_U=7 run ozo-fsck-uuid
    run calls_matching "fsck"
    assert_output --partial "fsck"
}

@test "LFSCK_DAY=1 runs on Monday and not on Sunday" {
    LFSCK_DAY=1
    FAKE_DOW_W=0 FAKE_DOW_U=7 run ozo-fsck-uuid
    run calls_matching "fsck"
    assert_output ""
    FAKE_DOW_W=1 FAKE_DOW_U=1 run ozo-fsck-uuid
    run calls_matching "fsck"
    assert_output --partial "fsck"
}

@test "fsck runs non-interactively (-p), as cron has no terminal" {
    LFSCK_DAY=3
    run ozo-fsck-uuid
    run calls_matching "fsck"
    assert_output --partial "fsck [-p] [/dev/fakevol]"
}

@test "XFS is checked with xfs_repair -n, since fsck.xfs does nothing" {
    LFSCK_DAY=3
    echo xfs > "${STUB_DIR}/fstype"
    run ozo-fsck-uuid
    run calls_matching "xfs_repair"
    assert_output --partial "xfs_repair [-n] [/dev/fakevol]"
}

@test "fsck status 1 (errors corrected) is a success, 4 is a failure" {
    LFSCK_DAY=3
    FSCK_RC=1 run ozo-fsck-uuid
    assert_success
    FSCK_RC=4 run ozo-fsck-uuid
    assert_failure
}

@test "each LFSCK_DAY value checks on its own day only" {
    local day today want
    for day in 0 1 2 3 4 5 6 7; do
        want=$(( day % 7 ))
        for today in 0 1 2 3 4 5 6; do
            : > "${STUB_DIR}/calls"
            LFSCK_DAY=${day}
            FAKE_DOW_W=${today} run ozo-fsck-uuid
            assert_success
            run calls_matching "fsck"
            if [[ ${today} -eq ${want} ]]; then
                assert_output --partial "fsck [-p] [/dev/fakevol]"
            else
                assert_output ""
            fi
        done
    done
}

@test "a volume that won't unmount on fsck day is a failure and isn't checked" {
    LFSCK_DAY=3
    echo "${LMOUNTPOINT}" > "${STUB_DIR}/mounted"
    UMOUNT_RC=32 run ozo-fsck-uuid
    assert_failure
    run calls_matching "fsck"
    assert_output ""
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Volume ${LUUID} is not unmounted; unable to fsck."
}

@test "xfs_repair -n with any non-zero status (even 1) is a failure" {
    LFSCK_DAY=3
    echo xfs > "${STUB_DIR}/fstype"
    FSCK_RC=1 run ozo-fsck-uuid
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Filesystem check of ${LUUID} failed with exit status 1."
}
