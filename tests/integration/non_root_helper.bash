# shellcheck shell=bash
# Shared setup for the non-root reader integration tests (2.0.0): everything
# integration_helper.bash sets up, plus, on the remote host, a temporary
# non-root user set up as the README's "Back up as a non-root user" section
# describes (user, ozo-rdiff-reader wrapper, sudo rule, forced-command key),
# and source files that only root can read or that carry owners, ACLs and
# extended attributes. The configuration gets a second job that backs up
# the same files as that user, through the remote host's IP address (so its
# backup lands in its own directory).
#
# Remote resources, all removed afterwards: user ozotest-rb-it-<id> with home
# /var/lib/ozotest-rb-it-<id>, /usr/local/libexec/ozotest-rb-it-<id>-reader,
# /etc/sudoers.d/ozotest-rb-it-<id>, and the source tree under /var/tmp. The
# remote host needs sudo, setpriv (util-linux 2.36 or later), setfacl and
# setfattr.

load integration_helper

nr_setup_file() {
    local id raddr wrapper from
    it_setup_file
    # Read the shared state without load_it_env, whose PATH change (the ssh
    # wrapper with the forced-command key) would otherwise reach every test
    # from here and make admin_ssh use that key
    # shellcheck source=/dev/null
    source "${IT_DIR}/env"
    id="${IT_DIR##*.}"
    NRUSER="ozotest-rb-it-${id}"
    NRREADER="/usr/local/libexec/${NRUSER}-reader"
    # shellcheck disable=SC2016  # expands on the remote host
    raddr="$(admin_ssh 'set -- ${SSH_CONNECTION}; echo "$3"')"
    # shellcheck disable=SC2016  # expands on the remote host
    from="$(admin_ssh 'echo "${SSH_CLIENT%% *}"')"
    # The repository's wrapper, with the user name changed as the README says
    wrapper="$(sed -e "s/--reuid=ozo-rdiff /--reuid=${NRUSER} /" -e "s/--regid=ozo-rdiff /--regid=${NRUSER} /" "${REPO_ROOT}/ozo-rdiff-reader")"

    # Source files only root can read, with odd owners, ACLs and extended attributes
    admin_ssh "set -e; cd '${RSRC}/etc'
        command -v setfacl > /dev/null && command -v setfattr > /dev/null
        mkdir private locked acl-dir
        echo secret > private/secret; chmod 0600 private/secret; chmod 0700 private
        echo locked > locked/file; chmod 0000 locked/file; chmod 0000 locked
        echo odd > odd-owner; chown 4242:4243 odd-owner; chmod 0640 odd-owner
        echo acl > acl-file; chmod 0600 acl-file; setfacl -m u:4242:r acl-file
        setfacl -d -m g:4243:rx acl-dir
        echo xattr > xattr-file; chmod 0600 xattr-file
        setfattr -n user.ozotest -v hello xattr-file
        setfattr -n trusted.ozotest -v trusted xattr-file"

    # The user, wrapper, sudo rule and key, following the README's steps
    admin_ssh "set -e
        useradd --system --no-create-home --home-dir '/var/lib/${NRUSER}' --shell /bin/sh '${NRUSER}'
        usermod -p '*' '${NRUSER}'
        install -d -o root -g root -m 0755 '/var/lib/${NRUSER}' '/var/lib/${NRUSER}/.ssh'
        cat > '/var/tmp/${NRUSER}-reader' <<'WRAPPER'
${wrapper}
WRAPPER
        install -o root -g root -m 0755 '/var/tmp/${NRUSER}-reader' '${NRREADER}'
        rm -f '/var/tmp/${NRUSER}-reader'
        printf '%s\n' '${NRUSER} ALL=(root) NOPASSWD: ${NRREADER} \"\"' > '/var/tmp/${NRUSER}.sudoers'
        visudo -cf '/var/tmp/${NRUSER}.sudoers'
        install -o root -g root -m 0440 '/var/tmp/${NRUSER}.sudoers' '/etc/sudoers.d/${NRUSER}'
        rm -f '/var/tmp/${NRUSER}.sudoers'
        printf '%s\n' 'restrict,from=\"${from}\",command=\"sudo -n ${NRREADER}\" $(cat "${IT_DIR}/key.pub")' > '/var/lib/${NRUSER}/.ssh/authorized_keys'
        chown root:root '/var/lib/${NRUSER}/.ssh/authorized_keys'
        chmod 0644 '/var/lib/${NRUSER}/.ssh/authorized_keys'
        if command -v restorecon > /dev/null; then restorecon -R '/var/lib/${NRUSER}/.ssh'; fi"

    # Both jobs back up the same files, including the real /etc/shadow
    cat > "${LCONF_DIR}/${OZO_IT_REMOTE}.conf" <<EOF
RHOSTUSER="root"
RHOSTFQDN="${OZO_IT_REMOTE}"
RHOST_INCLUDES="${RSRC}/srv/extra,/etc/shadow"
RHOST_EXCLUDES="${RSRC}/var/cache"
RAGE=5
EOF
    cat > "${LCONF_DIR}/nonroot.conf" <<EOF
RHOSTUSER="${NRUSER}"
RHOSTFQDN="${raddr}"
RHOST_SERVER_COMMAND="sudo -n ${NRREADER}"
RHOST_INCLUDES="${RSRC}/srv/extra,/etc/shadow"
RHOST_EXCLUDES="${RSRC}/var/cache"
RAGE=5
EOF
    chmod 0644 "${LCONF_DIR}/${OZO_IT_REMOTE}.conf" "${LCONF_DIR}/nonroot.conf"
    cat >> "${IT_DIR}/env" <<EOF
NRUSER="${NRUSER}"
NRREADER="${NRREADER}"
RADDR="${raddr}"
NRDIR="${IT_DIR}/mnt/backup/${raddr}"
EOF
}

nr_teardown_file() {
    [[ -f "${BATS_FILE_TMPDIR}/it_dir" ]] || return 0
    load_it_env
    if [[ -n "${NRUSER:-}" ]]; then
        # A login's systemd --user manager can outlive it, and userdel refuses a user with processes
        admin_ssh "loginctl terminate-user '${NRUSER}' 2> /dev/null || true
            for i in 1 2 3 4 5 6 7 8 9 10; do pgrep -u '${NRUSER}' > /dev/null || break; pkill -u '${NRUSER}' || true; sleep 1; done
            userdel -r '${NRUSER}' 2> /dev/null || true
            rm -f -- '/etc/sudoers.d/${NRUSER}' '${NRREADER}' '/var/tmp/${NRUSER}-probe'
            rm -rf -- '/var/lib/${NRUSER}'" || true
    fi
    it_teardown_file
}

# nr_ssh ARGS...: ssh to the remote host as the non-root user with the test key
nr_ssh() { ssh -o BatchMode=yes "${NRUSER}@${OZO_IT_REMOTE}" "$@"; }

# metadata REPO KIND: rdiff-backup's current KIND file (mirror_metadata,
# access_control_lists, extended_attributes), keeping only the records for the
# test source tree (not /etc/shadow, which other users of a shared lab host
# may change between the two backups; see shadow_backed_up)
metadata() {
    local file
    file="$(find "$1/rdiff-backup-data" -maxdepth 1 -name "$2.*" | sort | tail -n 1)"
    [[ -n "${file}" ]] || return 1
    { if [[ "${file}" == *.gz ]]; then zcat -- "${file}"; else cat -- "${file}"; fi; } |
        awk -v src="${RSRC#/}" '
            /^(File|# file:) / { keep = (index($NF, src) == 1) }
            keep'
}

# shadow_backed_up FILE: FILE is a copy of a real /etc/shadow (root-owned,
# starting with root's entry). Its content isn't compared with the remote's,
# because other users of a shared lab host may add or remove users meanwhile.
shadow_backed_up() {
    [[ -f "$1" && "$(stat -c '%u' "$1")" == "0" && "$(head -c 5 "$1")" == "root:" ]]
}
