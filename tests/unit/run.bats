#!/usr/bin/env bats
# Whole runs of the script, as cron runs it.

load test_helper

setup() {
    common_setup
    write_job alpha
}

@test "a successful run exits 0, mounts, backs up, prunes and unmounts" {
    run bash "${SCRIPT}"
    assert_success
    run cat "${STUB_DIR}/calls"
    assert_output --partial "[UUID=11111111-2222-3333-4444-555555555555]"
    assert_output --partial "[root@alpha.example.com::/]"
    assert_output --partial "[remove] [increments]"
    assert_output --partial "umount"
    [[ ! -f "${STUB_DIR}/mounted" ]]
}

@test "every message is logged with the tag ozo-rdiff-backup, which journalctl -t can find (1.0.x tag had a space)" {
    run bash "${SCRIPT}"
    assert_success
    [[ -s "${STUB_DIR}/tags" ]]
    run sort -u "${STUB_DIR}/tags"
    assert_output "ozo-rdiff-backup"
}

@test "a missing main configuration exits 1" {
    rm -f -- "${CONFIGURATION:?}"
    run bash "${SCRIPT}"
    assert_failure 1
}

@test "a failed backup exits 1 and its error reaches the log" {
    RDIFF_BACKUP_RC=1 RDIFF_BACKUP_MSG="ERROR: something specific broke" run bash "${SCRIPT}"
    assert_failure 1
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err alpha.example.com: ERROR: something specific broke"
    assert_output --partial "Rdiff-Backup finished with errors."
}

@test "a run with the volume left mounted from an earlier run succeeds" {
    echo "${LMOUNTPOINT}" > "${STUB_DIR}/mounted"
    run bash "${SCRIPT}"
    assert_success
}

@test "a job without RAGE doesn't inherit the previous job's RAGE" {
    write_job alpha 'RAGE=30'
    write_job beta
    drop_setting beta RAGE
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "[remove]"
    assert_output --partial "[30D] [${LMOUNTPOINT}/backup/alpha.example.com]"
    refute_output --partial "beta.example.com"
    run cat "${STUB_DIR}/log"
    assert_output --partial "beta.example.com: User-defined variable RAGE is not set."
}

@test "a RAGE in the main configuration is the default for every job (kept for compatibility)" {
    echo 'RAGE=90' >> "${CONFIGURATION}"
    write_job beta
    drop_setting beta RAGE
    run bash "${SCRIPT}"
    assert_success
    run calls_matching "[remove]"
    assert_output --partial "[90D] [${LMOUNTPOINT}/backup/beta.example.com]"
}

@test "every job runs even when a tool reads standard input" {
    write_job beta
    write_job gamma
    STUB_EAT_STDIN=1 run bash "${SCRIPT}"
    assert_success
    run calls_matching "[backup]"
    assert_output --partial "alpha.example.com"
    assert_output --partial "beta.example.com"
    assert_output --partial "gamma.example.com"
}

@test "a job file writable by others is refused" {
    write_job beta
    chmod 0666 "${LCONF_DIR}/beta.conf"
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "[backup]"
    refute_output --partial "beta.example.com"
    assert_output --partial "alpha.example.com"
}

@test "a second run while one holds the lock exits 1 without touching the volume" {
    exec 8>>"${LLOCK_FILE}"
    flock -n 8
    run bash "${SCRIPT}"
    exec 8>&-
    assert_failure 1
    run calls_matching "mount"
    assert_output ""
    run cat "${STUB_DIR}/log"
    assert_output --partial "Another Rdiff-Backup run is in progress"
}

@test "directories the script creates are private (umask 077)" {
    run bash "${SCRIPT}"
    run stat -c '%a' "${LMOUNTPOINT}/backup/alpha.example.com"
    assert_output "700"
}

@test "nothing is written to standard output (cron would mail it)" {
    # Run through bash, as the other tests do, so a script without its execute
    # bit can't "pass" by failing to start (exit 126 with an empty stdout).
    run bash -c 'bash "$1" 2>/dev/null' _ "${SCRIPT}"
    assert_success
    assert_output ""
}

@test "a failed run writes nothing to standard output either" {
    RDIFF_BACKUP_RC=1 RDIFF_BACKUP_MSG="ERROR: something specific broke" run bash -c 'bash "$1" 2>/dev/null' _ "${SCRIPT}"
    assert_failure 1
    assert_output ""
}

@test "a job file not owned by root is refused, and the other jobs still run" {
    write_job beta
    stub_stat_owner 4242 "${LCONF_DIR}/beta.conf"
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "[backup]"
    refute_output --partial "beta.example.com"
    assert_output --partial "alpha.example.com"
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Configuration file ${LCONF_DIR}/beta.conf is not owned by root; refusing to use it."
}

@test "a job file that is a symbolic link is refused, and the other jobs still run" {
    write_job beta
    mv "${LCONF_DIR}/beta.conf" "${TEST_ROOT}/beta.target"
    ln -s "${TEST_ROOT}/beta.target" "${LCONF_DIR}/beta.conf"
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "[backup]"
    refute_output --partial "beta.example.com"
    assert_output --partial "alpha.example.com"
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Configuration file ${LCONF_DIR}/beta.conf is not a regular file."
}

@test "a main configuration not owned by root is refused before anything is mounted" {
    stub_stat_owner 4242 "${CONFIGURATION}"
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "mount"
    assert_output ""
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Configuration file ${CONFIGURATION} is not owned by root; refusing to use it."
    assert_output --partial "local0.err Configuration file ${CONFIGURATION} does not exist or is not readable."
}

@test "a main configuration that is a symbolic link is refused before anything is mounted" {
    mv "${CONFIGURATION}" "${TEST_ROOT}/main.target"
    ln -s "${TEST_ROOT}/main.target" "${CONFIGURATION}"
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "mount"
    assert_output ""
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Configuration file ${CONFIGURATION} is not a regular file."
}

@test "a backup directory that can't be created stops the run before any backup" {
    mkdir -p "${LMOUNTPOINT}"
    : > "${LMOUNTPOINT}/backup"
    run bash "${SCRIPT}"
    assert_failure 1
    run calls_matching "[backup]"
    assert_output ""
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err Unable to create or restrict ${LMOUNTPOINT}/backup and ${LMOUNTPOINT}/restore."
}

@test "a run that mounted the volume and then can't secure it unmounts it before exiting" {
    : > "${LMOUNTPOINT}/backup"
    run bash "${SCRIPT}"
    assert_failure 1
    [[ ! -f "${STUB_DIR}/mounted" ]]
    run calls_matching "umount"
    assert_output --partial "umount [${LMOUNTPOINT}]"
}
