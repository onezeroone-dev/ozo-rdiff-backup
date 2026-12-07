#!/usr/bin/env bats
# Include and exclude options passed to rdiff-backup backup.

load test_helper

setup() {
    common_setup
    source_script
    # shellcheck source=/dev/null
    source "${CONFIGURATION}"
}

backup_call() {
    write_job host "$@"
    unset RHOSTUSER RHOSTFQDN RSSHPORT RHOST_INCLUDES RHOST_EXCLUDES RHOST_SERVER_COMMAND RAGE
    # shellcheck source=/dev/null
    source "${LCONF_DIR}/host.conf"
    ozo-validate-job
    ozo-rdiff-backup
    calls_matching "[backup]"
}

# index_of NEEDLE: position of NEEDLE in the recorded backup call (-1 if absent)
index_of() {
    local line; line="$(calls_matching "[backup]")"
    local prefix="${line%%"$1"*}"
    if [[ "${prefix}" == "${line}" ]]; then echo -1; else echo "${#prefix}"; fi
}

@test "an exclude under an include (/var/lib/mysql under /var) comes first, so it takes effect" {
    run backup_call
    assert_success
    local ex inc
    ex="$(index_of "[--exclude] [/var/lib/mysql]")"
    inc="$(index_of "[--include] [/var]")"
    [[ ${ex} -ge 0 && ${inc} -ge 0 ]]
    [[ ${ex} -lt ${inc} ]]
}

@test "a per-host exclude under a default include comes before the include" {
    run backup_call 'RHOST_EXCLUDES="/var/lib/pgsql"'
    local ex inc
    ex="$(index_of "[--exclude] [/var/lib/pgsql]")"
    inc="$(index_of "[--include] [/var]")"
    [[ ${ex} -ge 0 && ${ex} -lt ${inc} ]]
}

@test "an include under an excluded directory still comes first (configured behaviour kept)" {
    run backup_call 'RHOST_INCLUDES="/srv/www"' 'RHOST_EXCLUDES="/srv"'
    local ex inc
    inc="$(index_of "[--include] [/srv/www]")"
    ex="$(index_of "[--exclude] [/srv]")"
    [[ ${inc} -ge 0 && ${inc} -lt ${ex} ]]
}

@test "the catch-all exclude / comes last" {
    run backup_call 'RHOST_INCLUDES="/srv/plex"'
    assert_output --regexp '\[--exclude\] \[/\] \[--exclude-device-files\]'
}

@test "the mount point is excluded by path, not passed to --exclude-if-present" {
    run backup_call
    refute_output --partial "--exclude-if-present"
    assert_output --partial "[--exclude] [${LMOUNTPOINT}]"
}

@test "globs in the lists reach rdiff-backup unexpanded" {
    mkdir -p "${BATS_TEST_TMPDIR}/x"
    touch "${BATS_TEST_TMPDIR}/x/cache"
    cd "${BATS_TEST_TMPDIR}"
    run backup_call "RHOST_EXCLUDES=\"${BATS_TEST_TMPDIR}/x/*\""
    assert_output --partial "[--exclude] [${BATS_TEST_TMPDIR}/x/*]"
}

@test "spaces around list entries are ignored and empty entries skipped" {
    run backup_call 'RHOST_INCLUDES=" /srv/a , ,/srv/b/ "'
    assert_output --partial "[--include] [/srv/a]"
    assert_output --partial "[--include] [/srv/b]"
    refute_output --partial "[--include] []"
}

@test "backup pulls the whole remote root with the configured user, host and directory" {
    run backup_call
    assert_output --partial "[root@host.example.com::/] [${LMOUNTPOINT}/backup/host.example.com]"
}
