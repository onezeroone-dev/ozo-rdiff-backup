#!/usr/bin/env bats
# RHOST_SERVER_COMMAND (2.0.0): the command that starts rdiff-backup's server
# on the remote system, for a non-root RHOSTUSER (README, "Back up as a
# non-root user"), and the ozo-rdiff-reader wrapper the README installs.

load test_helper

READER="/usr/local/libexec/ozo-rdiff-reader"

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

@test "without RHOST_SERVER_COMMAND the remote schema is unchanged from 1.0.x (root setups keep working)" {
    load_job
    run ozo-validate-job
    assert_success
    run calls_matching "[test]"
    assert_output "rdiff-backup [--api-version] [201] [--remote-schema] [ssh -o BatchMode=yes -C -p 22 {h} rdiff-backup server --restrict-mode read-only] [test] [root@host.example.com::/]"
}

@test "a non-root user with RHOST_SERVER_COMMAND is tested and backed up through that command" {
    write_job host 'RHOSTUSER="ozo-rdiff"' "RHOST_SERVER_COMMAND=\"sudo -n ${READER}\""
    load_job
    run ozo-validate-job
    assert_success
    ozo-validate-job
    ozo-rdiff-backup
    run calls_matching "[test]"
    assert_output --partial "[ssh -o BatchMode=yes -C -p 22 {h} sudo -n ${READER}] [test] [ozo-rdiff@host.example.com::/]"
    run calls_matching "[backup]"
    assert_output --partial "[ssh -o BatchMode=yes -C -p 22 {h} sudo -n ${READER}] [backup]"
    assert_output --partial "[ozo-rdiff@host.example.com::/]"
}

@test "an unsafe RHOST_SERVER_COMMAND is rejected, named in the log, and nothing is run" {
    local value
    for value in 'rdiff-backup server; rm -rf /' 'sudo $(id)' 'sudo `id`' "sudo 'x'" 'sudo -n {h}' 'a | b' 'a > b' 'a  b' ' a' 'a & b'; do
        : > "${STUB_DIR}/log"
        : > "${STUB_DIR}/calls"
        printf 'RHOST_SERVER_COMMAND=%q\n' "${value}" >> "${LCONF_DIR}/host.conf"
        load_job
        [[ "${RHOST_SERVER_COMMAND}" == "${value}" ]]
        run ozo-validate-job
        assert_failure
        run cat "${STUB_DIR}/log"
        assert_output --partial "local0.err host.example.com: RHOST_SERVER_COMMAND ${value} is not a valid command"
        run calls_matching "rdiff-backup"
        assert_output ""
        write_job host
    done
}

@test "one job's RHOST_SERVER_COMMAND doesn't leak into the next job" {
    write_job alpha 'RHOSTUSER="ozo-rdiff"' "RHOST_SERVER_COMMAND=\"sudo -n ${READER}\""
    write_job beta
    rm -f -- "${LCONF_DIR}/host.conf"
    run bash "${SCRIPT}"
    assert_success
    run calls_matching "beta.example.com::/"
    assert_output --partial "{h} rdiff-backup server --restrict-mode read-only]"
    refute_output --partial "sudo"
}

@test "the wrapper runs only the read-only server, with only CAP_DAC_READ_SEARCH and no_new_privs" {
    local wrapper="${REPO_ROOT}/ozo-rdiff-reader"
    [[ -x "${wrapper}" ]] || [[ "$(git -C "${REPO_ROOT}" ls-files -s ozo-rdiff-reader 2>/dev/null)" == 100755* ]]
    run grep -c '^exec ' "${wrapper}"
    assert_output "1"
    run grep -E -- '--inh-caps=-all,\+dac_read_search .*--ambient-caps=-all,\+dac_read_search' "${wrapper}"
    assert_success
    run grep -F -- '--bounding-set=-all,+dac_read_search --no-new-privs' "${wrapper}"
    assert_success
    run grep -F -- '--reuid=ozo-rdiff --regid=ozo-rdiff --clear-groups' "${wrapper}"
    assert_success
    # Anchored at both ends, so nothing (such as "$@") can follow read-only or come before the --
    run grep -E -- '^[[:space:]]*-- /usr/bin/env PYTHONNOUSERSITE=1 /usr/bin/rdiff-backup server --restrict-mode read-only$' "${wrapper}"
    assert_success
}

@test "the README's sudo rule, forced command and RHOST_SERVER_COMMAND all name the wrapper, with no arguments allowed" {
    local readme="${REPO_ROOT}/README.md"
    run grep -F -- "'ozo-rdiff ALL=(root) NOPASSWD: ${READER} \"\"'" "${readme}"
    assert_success
    run grep -F -- "command=\"sudo -n ${READER}\"" "${readme}"
    assert_success
    run grep -F -- "RHOST_SERVER_COMMAND=\"sudo -n ${READER}\"" "${readme}"
    assert_success
    run grep -F -- "install -o root -g root -m 0755 ozo-rdiff-reader ${READER}" "${readme}"
    assert_success
}

@test "the README makes the user's home, .ssh and key file root-owned, so the user can't change its own key line" {
    local readme="${REPO_ROOT}/README.md"
    run grep -F -- "install -d -o root -g root -m 0755 /var/lib/ozo-rdiff /var/lib/ozo-rdiff/.ssh" "${readme}"
    assert_success
    run grep -F -- "chown root:root /var/lib/ozo-rdiff/.ssh/authorized_keys" "${readme}"
    assert_success
    run grep -F -- "useradd --system --no-create-home" "${readme}"
    assert_success
    run grep -E -- "chown ozo-rdiff|-o ozo-rdiff|--create-home " "${readme}"
    assert_failure
}
