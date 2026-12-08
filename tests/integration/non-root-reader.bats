#!/usr/bin/env bats
# Integration (2.0.0): backing up through a non-root user with the
# ozo-rdiff-reader wrapper, as the README's "Back up as a non-root user"
# describes. One run backs up the same files as root and as the non-root
# user; the two backups are compared, the user's limits are checked, files
# are restored with the README's procedure, and a root history is switched
# to the non-root user.
# Run only when asked: OZO_RDIFF_INTEGRATION=1 bats tests/integration
# The tests run in order and share one volume, so run the whole file.

load non_root_helper

setup_file() {
    [[ "${OZO_RDIFF_INTEGRATION:-}" == "1" && ${EUID} -eq 0 ]] || return 0
    nr_setup_file
}

teardown_file() {
    [[ "${OZO_RDIFF_INTEGRATION:-}" == "1" && ${EUID} -eq 0 ]] || return 0
    nr_teardown_file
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

@test "the non-root user can't run a command or get a terminal" {
    # The forced command starts the rdiff-backup server instead, which fails on the empty input
    run nr_ssh "id; touch /var/tmp/${NRUSER}-pwn" < /dev/null
    assert_failure
    refute_output --partial "uid="
    run ssh -o BatchMode=yes -tt "${NRUSER}@${OZO_IT_REMOTE}" < /dev/null
    assert_failure
    assert_output --partial "PTY allocation request failed"
    run admin_ssh "test -e /var/tmp/${NRUSER}-pwn"
    assert_failure
}

@test "sudo lets the user run only the wrapper, and only with no arguments" {
    run admin_ssh "sudo -l -U '${NRUSER}'"
    assert_output --partial "(root) NOPASSWD: ${NRREADER} \"\""
    run admin_ssh "runuser -u '${NRUSER}' -- sudo -n /bin/sh -c id"
    assert_failure
    refute_output --partial "uid=0"
    run admin_ssh "runuser -u '${NRUSER}' -- sudo -n '${NRREADER}' --version"
    assert_failure
    run admin_ssh "runuser -u '${NRUSER}' -- sudo -n /usr/bin/rdiff-backup --version"
    assert_failure
}

@test "the wrapper's process holds only CAP_DAC_READ_SEARCH: it reads root-only files but can't write them" {
    # The wrapper with only its final command swapped for a probe, so the
    # privileges under test are exactly the wrapper's
    admin_ssh "set -e
        cat > '/var/tmp/${NRUSER}-probe' <<'PROBE'
id -u
grep -E '^(CapEff|CapAmb|CapBnd|NoNewPrivs):' /proc/self/status
cat /etc/shadow > /dev/null && echo read-shadow
ls '${RSRC}/etc/locked' > /dev/null && echo list-locked
touch /etc/shadow 2> /dev/null && echo wrote-shadow
touch '${RSRC}/etc/new-file' 2> /dev/null && echo created-file
chmod 0644 '${RSRC}/etc/private/secret' 2> /dev/null && echo chmod-secret
echo \"nousersite=\${PYTHONNOUSERSITE:-}\"
echo end
PROBE
        chmod 0755 '/var/tmp/${NRUSER}-probe'
        sed 's#/usr/bin/rdiff-backup server --restrict-mode read-only\$#/bin/sh /var/tmp/${NRUSER}-probe#' '${NRREADER}' > '/var/tmp/${NRUSER}-probe-wrapper'
        ! cmp -s '${NRREADER}' '/var/tmp/${NRUSER}-probe-wrapper'"
    run admin_ssh "sh '/var/tmp/${NRUSER}-probe-wrapper'; rm -f '/var/tmp/${NRUSER}-probe-wrapper'"
    assert_success
    refute_line "0"
    assert_line "nousersite=1"
    assert_line --regexp '^CapEff:[[:space:]]+0000000000000004$'
    assert_line --regexp '^CapAmb:[[:space:]]+0000000000000004$'
    assert_line --regexp '^CapBnd:[[:space:]]+0000000000000004$'
    assert_line --regexp '^NoNewPrivs:[[:space:]]+1$'
    assert_line "read-shadow"
    assert_line "list-locked"
    refute_line "wrote-shadow"
    refute_line "created-file"
    refute_line "chmod-secret"
    assert_line "end"
}

@test "code running as the non-root user can't change its own key line, home or .ssh directory" {
    # The README makes the home, .ssh and authorized_keys root-owned, so code
    # run as the user (for example through a flaw in rdiff-backup) can't widen
    # its own key options or plant Python start-up files
    local home="/var/lib/${NRUSER}"
    # As the user (no capabilities): can it write the key file or the
    # directories, or create files in its home? (-w checks don't change the key file)
    run admin_ssh "cd / && runuser -u '${NRUSER}' -- sh -c '
        test -w \"${home}/.ssh/authorized_keys\" && echo writable-keys
        test -w \"${home}/.ssh\" && echo writable-ssh
        test -w \"${home}\" && echo writable-home
        mkdir \"${home}/.local\" 2> /dev/null && echo made-local
        echo end'"
    assert_success
    refute_line "writable-keys"
    refute_line "writable-ssh"
    refute_line "writable-home"
    refute_line "made-local"
    assert_line "end"
    run admin_ssh "stat -c '%U:%G %a %n' '${home}' '${home}/.ssh' '${home}/.ssh/authorized_keys'"
    assert_output "root:root 755 ${home}
root:root 755 ${home}/.ssh
root:root 644 ${home}/.ssh/authorized_keys"
}

@test "one run backs up the remote host as root and as the non-root user" {
    run backup_run 0 "now"
    assert_success
    run journalctl -q --since "${START}" -o cat -t ozo-rdiff-backup
    assert_output --partial "${RADDR}: Rdiff-Backup job finished with success."
    assert_output --partial "${OZO_IT_REMOTE}: Rdiff-Backup job finished with success."
}

@test "the non-root backup records the same files, owners, modes, sizes and checksums as the root backup" {
    mount_volume
    local root_md user_md
    root_md="$(metadata "${HOSTDIR}" mirror_metadata)"
    user_md="$(metadata "${NRDIR}" mirror_metadata)"
    # The root-only files are in both
    shadow_backed_up "${HOSTDIR}/etc/shadow"
    shadow_backed_up "${NRDIR}/etc/shadow"
    grep -q -x "File ${RSRC#/}/etc/locked/file" <<< "${root_md}"
    grep -q -x "File ${RSRC#/}/etc/private/secret" <<< "${root_md}"
    assert_equal "${user_md}" "${root_md}"
    # And so is their content
    cmp "${HOSTDIR}${RSRC}/etc/private/secret" "${NRDIR}${RSRC}/etc/private/secret"
    cmp "${HOSTDIR}${RSRC}/etc/locked/file" "${NRDIR}${RSRC}/etc/locked/file"
}

@test "the non-root backup records the same ACLs, and the same extended attributes apart from trusted. ones" {
    mount_volume
    local root_acl user_acl root_ea user_ea
    root_acl="$(metadata "${HOSTDIR}" access_control_lists)"
    user_acl="$(metadata "${NRDIR}" access_control_lists)"
    grep -q "^user:4242:r--$" <<< "${root_acl}"
    grep -q "^default:group:4243:r-x$" <<< "${root_acl}"
    assert_equal "${user_acl}" "${root_acl}"
    root_ea="$(metadata "${HOSTDIR}" extended_attributes)"
    user_ea="$(metadata "${NRDIR}" extended_attributes)"
    grep -q "^user.ozotest=" <<< "${user_ea}"
    # Only root can read trusted. attributes (the documented difference)
    grep -q "^trusted.ozotest=" <<< "${root_ea}"
    refute [ -n "$(grep '^trusted\.' <<< "${user_ea}")" ]
    assert_equal "${user_ea}" "$(grep -v '^trusted\.' <<< "${root_ea}")"
}

@test "restore (README procedure) from the non-root backup matches the remote host: content, modes, owners, ACLs, user xattrs" {
    mount -o rw "UUID=${LUUID}" "${IT_DIR}/mnt"
    run rdiff-backup --api-version 201 restore "${NRDIR}${RSRC}/etc" "${IT_DIR}/mnt/restore/etc-nonroot"
    assert_success
    run rdiff-backup --api-version 201 restore "${NRDIR}/etc/shadow" "${IT_DIR}/mnt/restore/shadow-nonroot"
    assert_success
    local summary here there
    # Names in sorted order, without "./", so getfacl versions and directory order don't matter
    summary='find . -type f -exec sha256sum {} + | sort; find . -exec stat -c "%a %u %g %n" {} + | sort; find . -mindepth 1 -printf "%P\n" | sort | xargs -d "\n" getfacl -n -p 2> /dev/null; find . -mindepth 1 -printf "%P\n" | sort | xargs -d "\n" getfattr -h -d -m "^user\." 2> /dev/null'
    here="$(cd "${IT_DIR}/mnt/restore/etc-nonroot" && eval "${summary}")"
    there="$(admin_ssh "cd '${RSRC}/etc' && ${summary}")"
    [[ -n "${here}" ]]
    grep -q "user.ozotest=" <<< "${here}"
    grep -q "user:4242:r--" <<< "${here}"
    assert_equal "${here}" "${there}"
    shadow_backed_up "${IT_DIR}/mnt/restore/shadow-nonroot"
}

@test "the non-root user can't write to the remote host through rdiff-backup" {
    mkdir -p "${BATS_TEST_TMPDIR}/src"
    echo pwn > "${BATS_TEST_TMPDIR}/src/f"
    run rdiff-backup --api-version 201 --remote-schema "ssh -o BatchMode=yes -C {h} sudo -n ${NRREADER}" backup "${BATS_TEST_TMPDIR}/src" "${NRUSER}@${OZO_IT_REMOTE}::/var/tmp/${NRUSER}-pwn"
    assert_failure
    run rdiff-backup --api-version 201 --remote-schema "ssh -o BatchMode=yes -C {h} sudo -n ${NRREADER}" restore "${HOSTDIR}${RSRC}/etc/a" "${NRUSER}@${OZO_IT_REMOTE}::/var/tmp/${NRUSER}-pwn"
    assert_failure
    run admin_ssh "test -e '/var/tmp/${NRUSER}-pwn'"
    assert_failure
}

@test "an existing root history continues after switching the host to the non-root user" {
    cat >> "${LCONF_DIR}/${OZO_IT_REMOTE}.conf" <<EOF
RHOSTUSER="${NRUSER}"
RHOST_SERVER_COMMAND="sudo -n ${NRREADER}"
EOF
    run backup_run 0 "after-switch"
    assert_success
    mount_volume
    run rdiff-backup --api-version 201 list increments "${HOSTDIR}${RSRC}/etc/a"
    assert_success
    assert_line "Found 1 increments:"
    run cat "${HOSTDIR}${RSRC}/etc/a"
    assert_output "after-switch"
    # The root-only files are still in the switched history
    shadow_backed_up "${HOSTDIR}/etc/shadow"
    run cat "${HOSTDIR}${RSRC}/etc/private/secret"
    assert_output "secret"
}

@test "RHOST_SERVER_COMMAND alone starts the server through the wrapper, even if the forced command were missing" {
    # Defence in depth: replace the user's key line with one that has no
    # forced command; the sudo rule still allows only the wrapper, and the
    # client asks for it, so root-only files are still backed up
    admin_ssh "sed -i 's/,command=\"[^\"]*\"//' '/var/lib/${NRUSER}/.ssh/authorized_keys'"
    run admin_ssh "cat '/var/lib/${NRUSER}/.ssh/authorized_keys'"
    refute_output --partial "command="
    admin_ssh "echo shadow-check >> '${RSRC}/etc/private/secret'"
    rm -f -- "${LCONF_DIR}/${OZO_IT_REMOTE}.conf"
    run backup_run 0 "no-forced-command"
    assert_success
    mount_volume
    run cat "${NRDIR}${RSRC}/etc/private/secret"
    assert_output $'secret\nshadow-check'
    shadow_backed_up "${NRDIR}/etc/shadow"
}
