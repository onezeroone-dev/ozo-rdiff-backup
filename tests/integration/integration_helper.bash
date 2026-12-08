# shellcheck shell=bash
# Shared setup for the ozo-rdiff-backup integration tests: a real backup of a
# remote host over SSH, through the README's forced command, onto a
# file-backed loop-device volume, followed by restores.
#
# Runs only when OZO_RDIFF_INTEGRATION=1, as root, on a disposable machine
# (the OZO Linux Lab), never on a real backup server. It needs:
#   - losetup, mkfs.ext4, rdiff-backup 2.2, ssh, findmnt, blkid, journalctl;
#   - an unrestricted root SSH login to the remote host for setting up and
#     tearing down (OZO_IT_REMOTE, default ozo-lab-debian13), with
#     rdiff-backup 2.2 installed there.
# The tests add one forced-command key line (comment "ozotest-rb-it-<id>") to the
# remote root's authorized_keys and a source tree under /var/tmp there, and
# remove both afterwards.

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/../.." && pwd)"
SCRIPT="${OZO_RDIFF_SCRIPT:-${REPO_ROOT}/ozo-rdiff-backup.sh}"
OZO_IT_REMOTE="${OZO_IT_REMOTE:-ozo-lab-debian13}"
REAL_SSH="$(command -v ssh)"
REAL_RDIFF="$(command -v rdiff-backup)"

load_bats_libs() {
    local dir
    for dir in /usr/lib/bats /usr/local/lib/bats; do
        if [[ -f "${dir}/bats-support/load.bash" ]]; then
            load "${dir}/bats-support/load.bash"
            load "${dir}/bats-assert/load.bash"
            return 0
        fi
    done
    echo "bats-support and bats-assert are required" >&2
    return 1
}

require_integration() {
    [[ "${OZO_RDIFF_INTEGRATION:-}" == "1" ]] || skip "set OZO_RDIFF_INTEGRATION=1 to run the integration tests"
    # Opted in but not root: fail, so a run that tested nothing can't report green
    [[ ${EUID} -eq 0 ]] || fail "OZO_RDIFF_INTEGRATION=1 is set, but the integration tests need root"
}

# admin_ssh COMMAND: run a command on the remote host with the unrestricted key
admin_ssh() { "${REAL_SSH}" -o BatchMode=yes "root@${OZO_IT_REMOTE}" "$@"; }

# The state shared between the tests in a file lives in "${IT_DIR}/env".
load_it_env() {
    # shellcheck source=/dev/null
    source "${BATS_FILE_TMPDIR}/it_dir"
    # shellcheck source=/dev/null
    source "${IT_DIR}/env"
    export LCONF_DIR LMOUNTPOINT CONFIGURATION LLOCK_FILE
    PATH="${IT_DIR}/bin:${PATH}"
    export PATH IT_DIR
}

it_setup_file() {
    local id from
    IT_DIR="$(mktemp -d /var/tmp/ozotest-rb-it.XXXXXX)"
    echo "IT_DIR=${IT_DIR}" > "${BATS_FILE_TMPDIR}/it_dir"
    id="${IT_DIR##*.}"
    RSRC="/var/tmp/ozotest-rb-it-src-${id}"
    MARKER="ozotest-rb-it-${id}"
    mkdir -p "${IT_DIR}/bin" "${IT_DIR}/etc/ozo-rdiff-backup.conf.d" "${IT_DIR}/mnt"
    chmod 0700 "${IT_DIR}/mnt"

    # The key the backup uses, and an ssh wrapper that offers only that key
    ssh-keygen -q -t ed25519 -N "" -C "${MARKER}" -f "${IT_DIR}/key"
    cat > "${IT_DIR}/bin/ssh" <<EOF
#!/bin/bash
exec "${REAL_SSH}" -i "${IT_DIR}/key" -o IdentitiesOnly=yes "\$@"
EOF
    # An rdiff-backup wrapper that fakes the current time when asked to, and
    # records the backup volume's mount options while a backup runs
    cat > "${IT_DIR}/bin/rdiff-backup" <<EOF
#!/bin/bash
case " \$* " in *" backup "*) findmnt -rn -o OPTIONS "${IT_DIR}/mnt" >> "${IT_DIR}/mountopts";; esac
if [[ -s "${IT_DIR}/fake_time" ]]; then
    exec "${REAL_RDIFF}" --current-time "\$(cat "${IT_DIR}/fake_time")" "\$@"
fi
exec "${REAL_RDIFF}" "\$@"
EOF
    chmod 0755 "${IT_DIR}/bin/ssh" "${IT_DIR}/bin/rdiff-backup"

    # The remote source tree
    admin_ssh "set -e; rm -rf '${RSRC}'; mkdir -p '${RSRC}'/etc/sub '${RSRC}'/var/log '${RSRC}'/var/lib/mysql '${RSRC}'/var/cache '${RSRC}'/srv/extra '${RSRC}'/other '${RSRC}'/usr/local/bin
        echo start > '${RSRC}'/etc/a; echo b > '${RSRC}'/etc/sub/b; chmod 0600 '${RSRC}'/etc/sub/b
        echo log > '${RSRC}'/var/log/l; echo db > '${RSRC}'/var/lib/mysql/ibdata1; echo c > '${RSRC}'/var/cache/c
        echo e > '${RSRC}'/srv/extra/e; echo o > '${RSRC}'/other/o
        printf '#!/bin/sh\necho hi\n' > '${RSRC}'/usr/local/bin/suid; chmod 4755 '${RSRC}'/usr/local/bin/suid"

    # The forced-command key line, as the README documents it
    # shellcheck disable=SC2016  # expands on the remote host
    from="$(admin_ssh 'echo "${SSH_CLIENT%% *}"')"
    admin_ssh "printf '%s\n' 'restrict,from=\"${from}\",command=\"rdiff-backup server --restrict-mode read-only\" $(cat "${IT_DIR}/key.pub")' >> /root/.ssh/authorized_keys"

    # A file-backed volume on a loop device
    truncate -s 256M "${IT_DIR}/vol.img"
    LOOP="$(losetup --find --show "${IT_DIR}/vol.img")"
    mkfs.ext4 -q -L ozotest-rb-it "${LOOP}"
    udevadm settle || true
    LUUID="$(blkid -s UUID -o value "${LOOP}")"

    # The configuration
    cat > "${IT_DIR}/etc/ozo-rdiff-backup.conf" <<EOF
LUUID="${LUUID}"
LBACKUP_DIRNAME="backup"
LRESTORE_DIRNAME="restore"
RDEF_INCLUDES="${RSRC}/etc,${RSRC}/var,${RSRC}/usr/local"
RDEF_EXCLUDES="/,${RSRC}/var/lib/mysql"
LFSCK_DAY=$(date +%w)
EOF
    cat > "${IT_DIR}/etc/ozo-rdiff-backup.conf.d/${OZO_IT_REMOTE}.conf" <<EOF
RHOSTUSER="root"
RHOSTFQDN="${OZO_IT_REMOTE}"
RSSHPORT=22
RHOST_INCLUDES="${RSRC}/srv/extra"
RHOST_EXCLUDES="${RSRC}/var/cache"
RAGE=5
EOF
    chmod 0644 "${IT_DIR}/etc/ozo-rdiff-backup.conf" "${IT_DIR}/etc/ozo-rdiff-backup.conf.d/${OZO_IT_REMOTE}.conf"

    cat > "${IT_DIR}/env" <<EOF
RSRC="${RSRC}"
MARKER="${MARKER}"
LOOP="${LOOP}"
LUUID="${LUUID}"
LCONF_DIR="${IT_DIR}/etc/ozo-rdiff-backup.conf.d"
LMOUNTPOINT="${IT_DIR}/mnt"
CONFIGURATION="${IT_DIR}/etc/ozo-rdiff-backup.conf"
LLOCK_FILE="${IT_DIR}/lock"
HOSTDIR="${IT_DIR}/mnt/backup/${OZO_IT_REMOTE}"
START="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
}

it_teardown_file() {
    [[ -f "${BATS_FILE_TMPDIR}/it_dir" ]] || return 0
    load_it_env
    if findmnt -rn "${IT_DIR}/mnt" > /dev/null 2>&1; then umount "${IT_DIR}/mnt"; fi
    if [[ -n "${LOOP:-}" ]]; then losetup -d "${LOOP}" || true; fi
    admin_ssh "sed -i '/ ${MARKER}\$/d' /root/.ssh/authorized_keys; rm -rf -- '${RSRC:?}'" || true
    rm -rf -- "${IT_DIR:?}"
}

# mount_volume / umount_volume: look at the volume between runs
mount_volume() { mount -o ro "UUID=${LUUID}" "${IT_DIR}/mnt"; }
umount_volume() { if findmnt -rn "${IT_DIR}/mnt" > /dev/null 2>&1; then umount "${IT_DIR}/mnt"; fi; }

# backup_run DAYS_AGO CONTENT: change the remote file, then run the script as if DAYS_AGO days ago (0: now)
backup_run() {
    admin_ssh "echo '$2' > '${RSRC}/etc/a'"
    if [[ "$1" -gt 0 ]]; then
        echo $(( $(date +%s) - $1 * 86400 )) > "${IT_DIR}/fake_time"
    else
        : > "${IT_DIR}/fake_time"
    fi
    bash "${SCRIPT}"
}
