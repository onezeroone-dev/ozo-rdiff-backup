#!/usr/bin/env bats
# Configuration and job validation.

load test_helper

setup() {
    common_setup
    source_script
    # shellcheck source=/dev/null
    source "${CONFIGURATION}"
    write_job host
}

load_job() {
    unset RHOSTUSER RHOSTFQDN RSSHPORT RHOST_INCLUDES RHOST_EXCLUDES RHOST_SERVER_COMMAND RAGE
    # shellcheck source=/dev/null
    source "${LCONF_DIR}/host.conf"
}

@test "a host secured with the README's forced command validates (ssh true would fail there)" {
    load_job
    # The forced command replaces whatever is asked for with "rdiff-backup server",
    # so a plain "ssh host true" fails; rdiff-backup's own test action works.
    SSH_RC=1 run ozo-validate-job
    assert_success
    run calls_matching "rdiff-backup"
    assert_output --partial "[test] [root@host.example.com::/]"
}

@test "an unreachable remote rdiff-backup server fails validation" {
    load_job
    RDIFF_TEST_RC=1 run ozo-validate-job
    assert_failure
}

@test "the remote schema uses BatchMode and the configured port" {
    write_job host 'RSSHPORT=2222'
    load_job
    run ozo-validate-job
    run calls_matching "[test]"
    assert_output --partial "[ssh -o BatchMode=yes -C -p 2222 {h} rdiff-backup server --restrict-mode read-only]"
}

@test "an unsafe host name is rejected" {
    write_job host 'RHOSTFQDN="../../etc"'
    load_job
    run ozo-validate-job
    assert_failure
    write_job host 'RHOSTFQDN="-oProxyCommand=x"'
    load_job
    run ozo-validate-job
    assert_failure
}

@test "host names, SSH aliases with underscores and IPv4 addresses are accepted" {
    local name
    for name in backup-01.example.com my_host 192.0.2.10; do
        write_job host "RHOSTFQDN=\"${name}\""
        load_job
        run ozo-validate-job
        assert_success
    done
}

@test "a non-numeric or out-of-range port is rejected" {
    write_job host 'RSSHPORT="22 -o ProxyCommand=x"'
    load_job
    run ozo-validate-job
    assert_failure
    write_job host 'RSSHPORT=70000'
    load_job
    run ozo-validate-job
    assert_failure
}

@test "a missing or non-numeric RAGE is rejected" {
    write_job host 'RAGE=""'
    load_job
    run ozo-validate-job
    assert_failure
    write_job host 'RAGE="six months"'
    load_job
    run ozo-validate-job
    assert_failure
}

@test "RSSHPORT defaults to 22" {
    drop_setting host RSSHPORT
    load_job
    run ozo-validate-job
    assert_success
    run calls_matching "[test]"
    assert_output --partial "-p 22 {h}"
}

@test "the shipped LUUID placeholder fails validation" {
    LUUID="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
    touch "${STUB_DIR}/nodevice"
    run ozo-validate-configuration
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "Could not find xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx on this system."
}

@test "an empty LUUID fails validation" {
    LUUID=""
    run ozo-validate-configuration
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "LUUID is not set"
}

@test "no job files (only the shipped .example) fails validation" {
    rm -f -- "${LCONF_DIR:?}/host.conf"
    touch "${LCONF_DIR}/ozo-rdiff-remote-host.conf.example"
    run ozo-validate-configuration
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "No job configuration files"
}

@test "an LFSCK_DAY that isn't a day number fails validation" {
    LFSCK_DAY="Mon"
    run ozo-validate-configuration
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "LFSCK_DAY Mon is not a day number"
}

@test "a valid configuration passes" {
    run ozo-validate-configuration
    assert_success
}

@test "an unsafe RHOSTUSER is rejected and named in the log" {
    write_job host 'RHOSTUSER="-oProxyCommand=x"'
    load_job
    run ozo-validate-job
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err host.example.com: RHOSTUSER -oProxyCommand=x is not a valid user name."
    write_job host 'RHOSTUSER="root@evil"'
    load_job
    run ozo-validate-job
    assert_failure
    run calls_matching "rdiff-backup"
    assert_output ""
}

@test "RAGE=0 is rejected (at least 1 day)" {
    write_job host 'RAGE=0'
    load_job
    run ozo-validate-job
    assert_failure
    run cat "${STUB_DIR}/log"
    assert_output --partial "local0.err host.example.com: RAGE 0 is not a whole number of days (1 or more)."
    run calls_matching "rdiff-backup"
    assert_output ""
}

@test "an absolute or escaping backup or restore directory name fails validation" {
    local var value
    for var in LBACKUP_DIRNAME LRESTORE_DIRNAME; do
        for value in /tmp/x .. ../x a/../../b; do
            : > "${STUB_DIR}/log"
            printf -v "${var}" '%s' "${value}"
            run ozo-validate-configuration
            assert_failure
            run cat "${STUB_DIR}/log"
            assert_output --partial "local0.err ${var} must be a relative name inside ${LMOUNTPOINT}."
        done
        printf -v "${var}" '%s' "ok"
    done
}

@test "a missing tool (rdiff-backup, findmnt) fails validation and is named in the log" {
    local tool rc
    for tool in rdiff-backup findmnt; do
        : > "${STUB_DIR}/log"
        mv "${STUB_DIR}/bin/${tool}" "${STUB_DIR}/${tool}.away"
        # Only the stubs on PATH, so a real copy installed on this machine can't be found
        rc=0
        PATH="${STUB_DIR}/bin" ozo-validate-configuration || rc=$?
        mv "${STUB_DIR}/${tool}.away" "${STUB_DIR}/bin/${tool}"
        [[ ${rc} -eq 1 ]]
        run cat "${STUB_DIR}/log"
        assert_output --partial "local0.err Rdiff-Backup System is missing ${tool}."
    done
}
