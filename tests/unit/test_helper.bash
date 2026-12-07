# shellcheck shell=bash disable=SC2016
# (SC2016: the stub bodies are single-quoted on purpose; they expand when the stub runs.)
# Shared setup for the ozo-rdiff-backup unit tests.
#
# Every external command the script calls (rdiff-backup, ssh, mount, umount,
# findmnt, blkid, logger, date, fsck, xfs_repair) is replaced by a stub on a
# prepended PATH. The stubs record their arguments in "$STUB_DIR/calls", one
# call per line, each argument in brackets, e.g.
#   rdiff-backup [--force] [remove] [increments] ...
# and take their behaviour from files and variables in "$STUB_DIR". No
# network, block device or root access is needed.
#
# OZO_RDIFF_SCRIPT selects the script under test (default: the one in the
# repo), so the same tests can be run against an older version to show that
# they fail there.

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/../.." && pwd)"
SCRIPT="${OZO_RDIFF_SCRIPT:-${REPO_ROOT}/ozo-rdiff-backup.sh}"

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

make_stub() {
    # make_stub NAME BODY: a stub that records its call, then runs BODY.
    local name="$1" body="$2"
    cat > "${STUB_DIR}/bin/${name}" <<STUB
#!/bin/bash
{ printf '%s' "${name}"; for a in "\$@"; do printf ' [%s]' "\$a"; done; printf '\n'; } >> "${STUB_DIR}/calls"
${body}
STUB
    chmod +x "${STUB_DIR}/bin/${name}"
}

common_setup() {
    load_bats_libs
    STUB_DIR="${BATS_TEST_TMPDIR}/stubs"
    mkdir -p "${STUB_DIR}/bin"
    : > "${STUB_DIR}/calls"
    : > "${STUB_DIR}/log"
    export STUB_DIR

    # logger: record the message (last argument) with its priority, and its tag in tags
    cat > "${STUB_DIR}/bin/logger" <<'STUB'
#!/bin/bash
prio=""; while [[ $# -gt 1 ]]; do case "$1" in -p) prio="$2"; shift 2;; -t) printf '%s\n' "$2" >> "${STUB_DIR}/tags"; shift 2;; --) shift;; *) shift;; esac; done
printf '%s %s\n' "${prio}" "$1" >> "${STUB_DIR}/log"
STUB
    chmod +x "${STUB_DIR}/bin/logger"

    make_stub blkid '
if [[ "$1" == "-U" ]]; then [[ -f "${STUB_DIR}/nodevice" ]] && exit 2; echo /dev/fakevol; exit 0; fi
if [[ "$1" == "-o" ]]; then cat "${STUB_DIR}/fstype" 2>/dev/null || echo ext4; exit 0; fi
exit 0'
    make_stub findmnt 'cat "${STUB_DIR}/mounted" 2>/dev/null; exit 0'
    make_stub mount '
if [[ "$*" == *remount* ]]; then exit "${MOUNT_RC:-0}"; fi
[[ "${MOUNT_RC:-0}" -ne 0 ]] && { echo "mount: stub failure" >&2; exit "${MOUNT_RC}"; }
[[ $# -eq 0 ]] && exit 0
for last; do :; done; printf "%s\n" "${last}" > "${STUB_DIR}/mounted"; exit 0'
    make_stub umount '[[ "${UMOUNT_RC:-0}" -ne 0 ]] && exit "${UMOUNT_RC}"; rm -f "${STUB_DIR}/mounted"; exit 0'
    make_stub ssh '[[ -n "${STUB_EAT_STDIN:-}" ]] && cat > /dev/null; exit "${SSH_RC:-0}"'
    make_stub rdiff-backup '
[[ -n "${STUB_EAT_STDIN:-}" ]] && cat > /dev/null
case " $* " in
  *" test "*) exit "${RDIFF_TEST_RC:-0}";;
  *" remove "*) exit "${RDIFF_REMOVE_RC:-0}";;
  *" backup "*) [[ -n "${RDIFF_BACKUP_MSG:-}" ]] && echo "${RDIFF_BACKUP_MSG}" >&2; exit "${RDIFF_BACKUP_RC:-0}";;
  *" list "*|*" --list-increments "*) cat "${STUB_DIR}/list" 2>/dev/null; exit 0;;
esac
exit 0'
    make_stub date '
case "$1" in +%w) echo "${FAKE_DOW_W:-3}";; +%u) echo "${FAKE_DOW_U:-3}";; *) exec /bin/date "$@";; esac'
    make_stub fsck 'exit "${FSCK_RC:-0}"'
    make_stub xfs_repair 'exit "${FSCK_RC:-0}"'

    PATH="${STUB_DIR}/bin:${PATH}"
    export PATH

    # A configuration in a temporary tree
    TEST_ROOT="${BATS_TEST_TMPDIR}/root"
    export LCONF_DIR="${TEST_ROOT}/etc/ozo-rdiff-backup.conf.d"
    export LMOUNTPOINT="${TEST_ROOT}/srv/ozo-rdiff"
    export CONFIGURATION="${TEST_ROOT}/etc/ozo-rdiff-backup.conf"
    export LLOCK_FILE="${TEST_ROOT}/lock"
    mkdir -p "${LCONF_DIR}" "${LMOUNTPOINT}"
    chmod 0700 "${LMOUNTPOINT}"
    write_main_conf
}

write_main_conf() {
    cat > "${CONFIGURATION}" <<CONF
LUUID="11111111-2222-3333-4444-555555555555"
LBACKUP_DIRNAME="backup"
LRESTORE_DIRNAME="restore"
RDEF_INCLUDES="/etc,/home,/root,/usr/local,/var"
RDEF_EXCLUDES="/,/var/lib/mysql"
LFSCK_DAY=1
CONF
    chmod 0644 "${CONFIGURATION}"
}

write_job() {
    # write_job NAME [extra lines...]: a job file with defaults, extra lines appended
    local name="$1"; shift
    {
        echo 'RHOSTUSER="root"'
        echo "RHOSTFQDN=\"${name}.example.com\""
        echo 'RSSHPORT=22'
        echo 'RHOST_INCLUDES=""'
        echo 'RHOST_EXCLUDES=""'
        echo 'RAGE=180'
        local line; for line in "$@"; do echo "${line}"; done
    } > "${LCONF_DIR}/${name}.conf"
    chmod 0644 "${LCONF_DIR}/${name}.conf"
}

source_script() {
    # Load the functions without running main
    # shellcheck source=/dev/null
    source "${SCRIPT}"
}

# calls_matching PATTERN: the recorded calls that contain PATTERN
calls_matching() { grep -F -- "$1" "${STUB_DIR}/calls" || true; }

# drop_setting NAME VAR: remove VAR's line from job NAME (a job that doesn't set it)
drop_setting() { sed -i "/^$2=/d" "${LCONF_DIR}/$1.conf"; }

# stub_stat_owner UID FILE: make "stat -c '%u %a'" report UID as FILE's owner
# (the real mode is kept), so the "not owned by root" check can be tested
# without root or chown. Every other stat call goes to the real stat.
stub_stat_owner() {
    local real
    real="$(PATH="${PATH#"${STUB_DIR}/bin:"}" command -v stat)"
    make_stub stat "
if [[ \"\$1\" == -c && \"\$2\" == '%u %a' && \"\${!#}\" == '$2' ]]; then
    printf '%s %s\n' '$1' \"\$('${real}' -c '%a' -- \"\${!#}\")\"
    exit 0
fi
exec '${real}' \"\$@\""
}
