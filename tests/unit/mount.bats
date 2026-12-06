#!/usr/bin/env bats
# Mounting, unmounting and protecting the backup volume.

load test_helper

setup() {
    common_setup
    source_script
    # shellcheck source=/dev/null
    source "${CONFIGURATION}"
}

@test "mounts by UUID with nosuid,nodev,noexec" {
    run ozo-mount-uuid
    assert_success
    run calls_matching "mount [-o]"
    assert_output --partial "[-o] [nosuid,nodev,noexec] [UUID=${LUUID}] [${LMOUNTPOINT}]"
}

@test "a volume left mounted at the mount point by an earlier run doesn't block the run" {
    echo "${LMOUNTPOINT}" > "${STUB_DIR}/mounted"
    run ozo-mount-uuid
    assert_success
    run calls_matching "[remount,nosuid,nodev,noexec]"
    assert_output --partial "[${LMOUNTPOINT}]"
}

@test "a volume mounted somewhere else is an error" {
    echo "/mnt/elsewhere" > "${STUB_DIR}/mounted"
    run ozo-mount-uuid
    assert_failure
}

@test "a missing device is an error" {
    touch "${STUB_DIR}/nodevice"
    run ozo-mount-uuid
    assert_failure
}

@test "the volume root, backup and restore directories are 0700 after mounting" {
    chmod 0755 "${LMOUNTPOINT}"
    mkdir -p "${LMOUNTPOINT}/backup"
    chmod 0755 "${LMOUNTPOINT}/backup"
    run ozo-mount-uuid
    assert_success
    run stat -c '%a' "${LMOUNTPOINT}" "${LMOUNTPOINT}/backup" "${LMOUNTPOINT}/restore"
    assert_output $'700\n700\n700'
}

@test "a mount failure is logged with the tool's own message" {
    MOUNT_RC=32 run ozo-mount-uuid
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err mount: stub failure"
}

@test "unmount when mounted at the mount point" {
    echo "${LMOUNTPOINT}" > "${STUB_DIR}/mounted"
    run ozo-umount-uuid
    assert_success
    run calls_matching "umount"
    assert_output --partial "[${LMOUNTPOINT}]"
}

@test "a busy unmount is a failure" {
    echo "${LMOUNTPOINT}" > "${STUB_DIR}/mounted"
    UMOUNT_RC=32 run ozo-umount-uuid
    assert_failure
}

@test "a volume this run mounted is unmounted again when securing it fails" {
    : > "${LMOUNTPOINT}/backup"
    run ozo-mount-uuid
    assert_failure
    run calls_matching "umount"
    assert_output --partial "umount [${LMOUNTPOINT}]"
    [[ ! -f "${STUB_DIR}/mounted" ]]
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Unable to create or restrict ${LMOUNTPOINT}/backup and ${LMOUNTPOINT}/restore."
}

@test "a volume already mounted when the run started is left mounted when securing it fails" {
    echo "${LMOUNTPOINT}" > "${STUB_DIR}/mounted"
    : > "${LMOUNTPOINT}/backup"
    run ozo-mount-uuid
    assert_failure
    run calls_matching "umount"
    assert_output ""
    [[ -f "${STUB_DIR}/mounted" ]]
}
