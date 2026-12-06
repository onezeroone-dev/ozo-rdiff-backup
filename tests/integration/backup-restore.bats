#!/usr/bin/env bats
# Integration: real backups of a remote host over SSH through the forced
# command, pruning, selection, and restores compared with the source.
# Run only when asked: OZO_RDIFF_INTEGRATION=1 bats tests/integration
# The tests in this file run in order and share one volume, so run the whole
# file: a single test picked with --filter (-f) runs without the backups the
# earlier tests made and gives misleading results.

load integration_helper

setup_file() {
    [[ "${OZO_RDIFF_INTEGRATION:-}" == "1" && ${EUID} -eq 0 ]] || return 0
    it_setup_file
}

teardown_file() {
    [[ "${OZO_RDIFF_INTEGRATION:-}" == "1" && ${EUID} -eq 0 ]] || return 0
    it_teardown_file
}

setup() {
    load_bats_libs
    require_integration
    load_it_env
}

teardown() {
    [[ "${OZO_RDIFF_INTEGRATION:-}" == "1" && ${EUID} -eq 0 ]] || return 0
    umount_volume
}

@test "the forced command refuses a shell command (why validation uses rdiff-backup test)" {
    run ssh -o BatchMode=yes "root@${OZO_IT_REMOTE}" true
    assert_failure
}

@test "four daily runs at faked earlier times and one now all succeed" {
    for spec in "10 day10" "8 day8" "6 day6" "2 day2" "0 now"; do
        run backup_run ${spec}
        assert_success
    done
}

@test "the volume was mounted nosuid,nodev,noexec during every backup and is unmounted afterwards" {
    run cat "${IT_DIR}/mountopts"
    [[ "$(wc -l < "${IT_DIR}/mountopts")" -eq 5 ]]
    run grep -v -e nosuid "${IT_DIR}/mountopts"
    assert_output ""
    run grep -v -e nodev "${IT_DIR}/mountopts"
    assert_output ""
    run grep -v -e noexec "${IT_DIR}/mountopts"
    assert_output ""
    run findmnt -rn -S "UUID=${LUUID}"
    assert_output ""
}

@test "the volume root and the backup and restore directories are 0700" {
    mount_volume
    run stat -c '%a' "${IT_DIR}/mnt" "${IT_DIR}/mnt/backup" "${IT_DIR}/mnt/restore"
    assert_output $'700\n700\n700'
}

@test "a local non-root user can't read backed-up files, even world-readable ones" {
    mount_volume
    # rdiff-backup gives the per-host directory the remote root's mode (0755);
    # the 0700 directories above it are what keep local users out.
    [[ -f "${HOSTDIR}${RSRC}/etc/a" ]]
    run runuser -u nobody -- cat "${HOSTDIR}${RSRC}/etc/a"
    assert_failure
}

@test "selection: includes are backed up; /var/lib/mysql, the per-host exclude and everything else are not" {
    mount_volume
    local m="${HOSTDIR}${RSRC}"
    [[ -f "${m}/etc/a" && -f "${m}/etc/sub/b" && -f "${m}/var/log/l" && -f "${m}/srv/extra/e" && -f "${m}/usr/local/bin/suid" ]]
    [[ ! -e "${m}/var/lib/mysql/ibdata1" ]]
    [[ ! -e "${m}/var/cache/c" ]]
    [[ ! -e "${m}/other" ]]
}

@test "pruning: only increments younger than RAGE (5 days) are kept" {
    mount_volume
    run rdiff-backup --api-version 201 list increments "${HOSTDIR}${RSRC}/etc/a"
    assert_success
    # Increments from 10, 8 and 6 days ago are gone; the one from 2 days ago stays
    assert_line "Found 1 increments:"
    run rdiff-backup --api-version 201 restore --at 7D "${HOSTDIR}${RSRC}/etc/a" "${BATS_TEST_TMPDIR}/old"
    assert_failure
}

@test "restore: a file at an earlier increment has that day's content" {
    mount -o rw "UUID=${LUUID}" "${IT_DIR}/mnt"
    run rdiff-backup --api-version 201 restore --at 1D "${HOSTDIR}${RSRC}/etc/a" "${IT_DIR}/mnt/restore/a-1D"
    assert_success
    run cat "${IT_DIR}/mnt/restore/a-1D"
    assert_output "day2"
}

@test "restore: the current directory matches the remote host byte for byte, with modes" {
    mount -o rw "UUID=${LUUID}" "${IT_DIR}/mnt"
    run rdiff-backup --api-version 201 restore "${HOSTDIR}${RSRC}/etc" "${IT_DIR}/mnt/restore/etc-now"
    assert_success
    local here there
    here="$(cd "${IT_DIR}/mnt/restore/etc-now" && find . -type f -exec sha256sum {} + | sort && find . -exec stat -c '%a %u %g %n' {} + | sort)"
    there="$(admin_ssh "cd '${RSRC}/etc' && find . -type f -exec sha256sum {} + | sort && find . -exec stat -c '%a %u %g %n' {} + | sort")"
    [[ -n "${here}" ]]
    assert_equal "${here}" "${there}"
    run cat "${IT_DIR}/mnt/restore/etc-now/a"
    assert_output "now"
}

@test "a run with the volume left mounted by an earlier run succeeds and unmounts it" {
    mount "UUID=${LUUID}" "${IT_DIR}/mnt"
    run backup_run 0 "again"
    assert_success
    run findmnt -rn -S "UUID=${LUUID}"
    assert_output ""
}

@test "the journal shows six successful runs, none with errors, and the fsck-day check" {
    # The tag has a space, so syslog keeps it in the message rather than as the identifier
    run journalctl -q --since "${START}" -o cat -g "^OZO Rdiff-Backup: "
    # Five runs in "four daily runs ... and one now" and one in "left mounted"
    [[ "$(grep -c -F "Rdiff-Backup finished with success." <<< "${output}")" -eq 6 ]]
    assert_output --partial "Checking ext4 filesystem"
    refute_output --partial "finished with errors"
}
