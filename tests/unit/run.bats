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
    run bash -c '"$1" 2>/dev/null' _ "${SCRIPT}"
    assert_output ""
}
