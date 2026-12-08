#!/bin/bash
# Script Name: ozo-rdiff-backup.sh
# Version    : 2.0.1
# Description: This script automates the use of rdiff-backup to perform incremental backups of remote linux systems over SSH. It will mount a dedicated volume, generate an increment, perform increment maintenance, and unmount the volume.
# Usage      : /usr/sbin/ozo-rdiff-backup.sh
# Author     : Andy Lievertz <alievertz@onezeroone.dev>
# Link       : https://github.com/onezeroone-dev/ozo-rdiff-backup/blob/main/README.md
# Copyright  : Copyright (C) 2021-2026 Andy Lievertz
# License    : GNU General Public License, version 2 only (GPL-2.0-only). This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License version 2 as published by the Free Software Foundation. It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the LICENSE file or https://www.gnu.org/licenses/old-licenses/gpl-2.0.html for details.
# SPDX-License-Identifier: GPL-2.0-only
# Exit codes : 0 success; 1 any failure.

# FUNCTIONS
function ozo-log {
    # Function   : ozo-log
    # Description: Logs output to the system log.
    # Arguments  :
    #   LEVEL    : The log level. Allowed values are "err", "info", or "warning". Defaults to "info".
    #   MESSAGE  : The message to log.
    #   RHOSTFQDN: The fully-qualified domain name of the remote host.

    # Determine if LEVEL is null
    if [[ -z "${LEVEL}" ]]
    then
        # Level is null; set to "info"
        LEVEL="info"
    fi
    # Determine if RHOSTFQDN is not null
    if [[ -n "${RHOSTFQDN}" ]]
    then
        # RHOSTFQDN is not null; prepend MESSAGE with RHOSTFQDN
        MESSAGE="${RHOSTFQDN}: ${MESSAGE}"
    fi
    # Determine if MESSAGE is not null
    if [[ -n "${MESSAGE}" ]]
    then
        # Message is not null; log the MESSAGE with LEVEL
        logger -p "local0.${LEVEL}" -t "ozo-rdiff-backup" -- "${MESSAGE}"
    fi
}

function ozo-log-lines {
    # Function   : ozo-log-lines
    # Description: Logs each non-empty line of a block of text with LEVEL.
    # Arguments  :
    #   LEVEL    : The log level.
    #   $1       : The text.

    local LINE
    # Iterate over the lines of the text
    while IFS= read -r LINE
    do
        # Determine if the line is not empty
        if [[ -n "${LINE}" ]]
        then
            # Line is not empty; log it
            MESSAGE="${LINE}" ozo-log
        fi
    done <<< "$1"
}

function ozo-run {
    # Function   : ozo-run
    # Description: Runs a command, captures its standard output and standard error, and logs each line of that output so that tool errors reach the system log instead of being discarded. Returns the command's exit status.
    # Arguments  :
    #   LEVEL    : The level for logging the output when the command fails. Output of a successful command is logged as "info".
    #   $@       : The command and its arguments.

    # Control variables
    local FAIL_LEVEL="${LEVEL:-err}"
    local OUTPUT
    local STATUS
    local LINE
    # Run the command and capture its output and exit status
    OUTPUT="$( "$@" 2>&1 < /dev/null )"
    STATUS=$?
    # Iterate over the lines of output
    while IFS= read -r LINE
    do
        # Determine if the line is not empty
        if [[ -n "${LINE}" ]]
        then
            # Line is not empty; determine if the command succeeded
            if [[ ${STATUS} -eq 0 ]]
            then
                # Command succeeded; log the line as info
                LEVEL="info" MESSAGE="${LINE}" ozo-log
            else
                # Command failed; log the line at the failure level
                LEVEL="${FAIL_LEVEL}" MESSAGE="${LINE}" ozo-log
            fi
        fi
    done <<< "${OUTPUT}"
    # Return
    return ${STATUS}
}

function ozo-mounted-at-mountpoint {
    # Function   : ozo-mounted-at-mountpoint
    # Description: Returns 0 (TRUE) if the volume LUUID is mounted at LMOUNTPOINT and 1 (FALSE) if it is not.

    local TARGET
    # Iterate over the mount targets of LUUID
    while IFS= read -r TARGET
    do
        # Determine if this target is LMOUNTPOINT
        if [[ -n "${TARGET}" && "${TARGET}" == "${LMOUNTPOINT}" ]]
        then
            # Volume is mounted at LMOUNTPOINT; return
            return 0
        fi
    done <<< "$( findmnt -rn -S "UUID=${LUUID}" -o TARGET 2>/dev/null )"
    # Volume is not mounted at LMOUNTPOINT; return
    return 1
}

function ozo-secure-volume {
    # Function   : ozo-secure-volume
    # Description: Creates the backup and restore directories on the mounted volume and restricts the volume root and both directories to root (mode 0700), so local users on the rdiff-backup system can't read backed-up data. Returns 0 (TRUE) on success and 1 (FALSE) on failure.

    # Determine if creating and restricting the directories succeeds
    if ozo-run mkdir -p "${LMOUNTPOINT}/${LBACKUP_DIRNAME}" "${LMOUNTPOINT}/${LRESTORE_DIRNAME}" && \
       ozo-run chmod 0700 "${LMOUNTPOINT}" "${LMOUNTPOINT}/${LBACKUP_DIRNAME}" "${LMOUNTPOINT}/${LRESTORE_DIRNAME}"
    then
        # Directories exist and are restricted; return
        return 0
    fi
    # Directories could not be created or restricted; log and return
    LEVEL="err" MESSAGE="Unable to create or restrict ${LMOUNTPOINT}/${LBACKUP_DIRNAME} and ${LMOUNTPOINT}/${LRESTORE_DIRNAME}." ozo-log
    return 1
}

function ozo-mount-uuid {
    # Function   : ozo-mount-uuid
    # Description: Mounts the LUUID to the LMOUNTPOINT with the nosuid, nodev and noexec options. If the volume is already mounted at LMOUNTPOINT (for example, left mounted by an interrupted run), it is remounted with those options and used. If this function mounted the volume and then can't secure it, it unmounts it again; a volume that was already mounted is left mounted. Returns 0 (TRUE) if the volume is mounted and 1 (FALSE) if not.

    # Control variables
    local RETURN=0
    local MOUNTED_HERE=0
    # Determine if the rdiff-backup device is missing from the system
    if ! blkid -U "${LUUID}" > /dev/null 2>&1
    then
        # Device is missing; log and return
        LEVEL="err" MESSAGE="Could not find ${LUUID} on this system." ozo-log
        return 1
    fi
    # Determine if the mountpoint does not exist
    if [[ ! -d "${LMOUNTPOINT}" ]]
    then
        # Mountpoint does not exist; log and return
        LEVEL="err" MESSAGE="Mountpoint ${LMOUNTPOINT} does not exist." ozo-log
        return 1
    fi
    # Determine if the device is already mounted to LMOUNTPOINT
    if ozo-mounted-at-mountpoint
    then
        # Device is already mounted to LMOUNTPOINT; log
        LEVEL="warning" MESSAGE="Device ${LUUID} is already mounted to ${LMOUNTPOINT} (left by an earlier run?); using it." ozo-log
        # Determine if remounting with the nosuid, nodev and noexec options fails
        if ! ozo-run mount -o remount,nosuid,nodev,noexec "${LMOUNTPOINT}"
        then
            # Remount failed; log
            LEVEL="err" MESSAGE="Unable to remount ${LMOUNTPOINT} with nosuid,nodev,noexec." ozo-log
            RETURN=1
        fi
    # ElseIf determine if the device is mounted to another directory
    elif [[ -n "$( findmnt -rn -S "UUID=${LUUID}" -o TARGET 2>/dev/null )" ]]
    then
        # Device is mounted but not to LMOUNTPOINT; log
        LEVEL="err" MESSAGE="Found ${LUUID} mounted to a directory other than ${LMOUNTPOINT}." ozo-log
        RETURN=1
    # ElseIf determine if mounting the device fails
    elif ! ozo-run mount -o nosuid,nodev,noexec "UUID=${LUUID}" "${LMOUNTPOINT}"
    then
        # Mount failed; log
        LEVEL="err" MESSAGE="Unable to mount ${LUUID} to ${LMOUNTPOINT}." ozo-log
        RETURN=1
    else
        # Mount succeeded; note that this run mounted the volume
        MOUNTED_HERE=1
    fi
    # Determine if the volume is mounted and creating and restricting the backup and restore directories fails
    if [[ ${RETURN} -eq 0 ]] && ! ozo-secure-volume
    then
        # Directories could not be secured; set return
        RETURN=1
        # Determine if this run mounted the volume
        if [[ ${MOUNTED_HERE} -eq 1 ]]
        then
            # This run mounted the volume; unmount it so the failed run doesn't leave it mounted (ozo-umount-uuid logs any failure)
            ozo-umount-uuid
        fi
    fi
    # Return
    return ${RETURN}
}

function ozo-umount-uuid {
    # Function   : ozo-umount-uuid
    # Description: Unmounts LUUID from LMOUNTPOINT. Returns 0 (TRUE) if the unmount is successful and 1 (FALSE) if it fails.

    # Control variable
    local RETURN=0
    # Determine if LUUID is mounted at LMOUNTPOINT
    if ozo-mounted-at-mountpoint
    then
        # LUUID is mounted at LMOUNTPOINT; determine if unmounting it fails
        if ! ozo-run umount "${LMOUNTPOINT}"
        then
            # Unmount failed; log
            LEVEL="err" MESSAGE="Could not unmount ${LMOUNTPOINT} (is it busy?)" ozo-log
            RETURN=1
        fi
    else
        # Volume is already unmounted; log
        LEVEL="warning" MESSAGE="Volume ${LUUID} was not found mounted to ${LMOUNTPOINT}." ozo-log
    fi
    # Return
    return ${RETURN}
}

function ozo-fsck-uuid {
    # Function   : ozo-fsck-uuid
    # Description: Checks if it's fsck day and if yes, performs an fsck of the Rdiff-Backup volume. Returns 0 (TRUE) if it's not fsck day OR if it is and it's successful and 1 (FALSE) if it's fsck day but fails. LFSCK_DAY counts Sunday=0 (7 is also accepted for Sunday) through Saturday=6. XFS is checked read-only with "xfs_repair -n" (fsck.xfs does nothing); other filesystems with "fsck -p", which repairs only what is safe to repair without a person present.

    # Control variables
    local RETURN=0
    local FSCK_DAY="${LFSCK_DAY}"
    local DEVICE
    local FSTYPE
    local STATUS
    # Determine if the day is 7, which also means Sunday, as in cron
    if [[ "${FSCK_DAY}" == "7" ]]
    then
        # Day is 7; treat it as Sunday (0)
        FSCK_DAY=0
    fi
    # Determine if today is fsck day
    if [[ "$( date +%w )" == "${FSCK_DAY}" ]]
    then
        # Today is fsck day; determine if the volume is mounted and won't unmount
        if ozo-mounted-at-mountpoint && ! ozo-umount-uuid
        then
            # Volume did not unmount; log and return
            LEVEL="err" MESSAGE="Volume ${LUUID} is not unmounted; unable to fsck." ozo-log
            return 1
        fi
        # Find the device and its filesystem type
        DEVICE="$( blkid -U "${LUUID}" 2>/dev/null )"
        FSTYPE="$( blkid -o value -s TYPE "${DEVICE}" 2>/dev/null )"
        # Log the check
        LEVEL="info" MESSAGE="Checking ${FSTYPE:-unknown} filesystem on ${DEVICE} (${LUUID})." ozo-log
        # Determine if the filesystem is XFS
        if [[ "${FSTYPE}" == "xfs" ]]
        then
            # Filesystem is XFS; check it without changing anything
            LEVEL="err" ozo-run xfs_repair -n "${DEVICE}"
            STATUS=$?
        else
            # Filesystem is not XFS; preen it with fsck -p
            LEVEL="err" ozo-run fsck -p "${DEVICE}"
            STATUS=$?
        fi
        # Determine if fsck corrected errors (exit status 1); any other non-zero status, or any from xfs_repair -n, is a failure
        if [[ ${STATUS} -eq 1 && "${FSTYPE}" != "xfs" ]]
        then
            # Errors were corrected; log a warning
            LEVEL="warning" MESSAGE="fsck corrected errors on ${LUUID}." ozo-log
        # ElseIf determine if the check failed
        elif [[ ${STATUS} -ne 0 ]]
        then
            # Check failed; log
            LEVEL="err" MESSAGE="Filesystem check of ${LUUID} failed with exit status ${STATUS}." ozo-log
            RETURN=1
        fi
    fi
    # Return
    return ${RETURN}
}

function ozo-check-config-file {
    # Function   : ozo-check-config-file
    # Description: Determines if a configuration file is safe to source: a regular file owned by root (or by the user running the script) and not writable by group or others. Returns 0 (TRUE) if safe and 1 (FALSE) if not.
    # Arguments  :
    #   $1       : The path to the configuration file.

    # Control variables
    local FILE="$1"
    local OWNER
    local MODE
    # Determine if the file is not a regular file, or is a symbolic link
    if [[ ! -f "${FILE}" || -L "${FILE}" ]]
    then
        # File is not a regular file; log and return
        LEVEL="err" MESSAGE="Configuration file ${FILE} is not a regular file." ozo-log
        return 1
    fi
    # Read the owner and mode
    read -r OWNER MODE <<< "$( stat -c '%u %a' -- "${FILE}" 2>/dev/null )"
    # Determine if the owner is neither root nor the user running the script
    if [[ "${OWNER}" != "0" && "${OWNER}" != "${EUID}" ]]
    then
        # Owner is not root; log and return
        LEVEL="err" MESSAGE="Configuration file ${FILE} is not owned by root; refusing to use it." ozo-log
        return 1
    fi
    # Determine if the file is writable by group or others
    if [[ ! "${MODE}" =~ ^[0-7]+$ ]] || (( 8#${MODE} & 8#022 ))
    then
        # File is writable by group or others; log and return
        LEVEL="err" MESSAGE="Configuration file ${FILE} is writable by group or others; refusing to use it (chmod go-w)." ozo-log
        return 1
    fi
    # Return
    return 0
}

function ozo-job-files {
    # Function   : ozo-job-files
    # Description: Prints the job configuration files in LCONF_DIR (names ending in "conf"), one per line.

    local FILE
    # Iterate over the names ending in conf
    for FILE in "${LCONF_DIR}"/*conf
    do
        # Determine if the name is a regular file
        if [[ -f "${FILE}" ]]
        then
            # Name is a regular file; print it
            printf '%s\n' "${FILE}"
        fi
    done
}

function ozo-validate-configuration {
    # Function   : ozo-validate-configuration
    # Description: Performs a series of checks against the script configuration. Returns 0 (TRUE) if all checks pass and 1 (FALSE) if any check fails.

    # Control variables
    local RETURN=0
    local USERDEFVAR
    local COMMAND
    # Iterate over the required user-defined variables
    for USERDEFVAR in LUUID LBACKUP_DIRNAME LRESTORE_DIRNAME RDEF_INCLUDES RDEF_EXCLUDES LFSCK_DAY
    do
        # Determine if the variable is not set
        if [[ -z "${!USERDEFVAR}" ]]
        then
            # Variable is not set; log
            LEVEL="err" MESSAGE="User-defined variable ${USERDEFVAR} is not set." ozo-log
            RETURN=1
        fi
    done
    # Determine if LUUID looks like a filesystem UUID (and not a path)
    if [[ -n "${LUUID}" && ! "${LUUID}" =~ ^[A-Za-z0-9-]+$ ]]
    then
        # LUUID is not valid; log
        LEVEL="err" MESSAGE="LUUID ${LUUID} is not a valid filesystem UUID." ozo-log
        RETURN=1
    fi
    # Determine if LFSCK_DAY is a day number
    if [[ -n "${LFSCK_DAY}" && ! "${LFSCK_DAY}" =~ ^[0-7]$ ]]
    then
        # LFSCK_DAY is not a day number; log
        LEVEL="err" MESSAGE="LFSCK_DAY ${LFSCK_DAY} is not a day number (Sunday=0 through Saturday=6)." ozo-log
        RETURN=1
    fi
    # Iterate over the directory name variables
    for USERDEFVAR in LBACKUP_DIRNAME LRESTORE_DIRNAME
    do
        # Determine if the name is absolute or leaves LMOUNTPOINT
        if [[ "${!USERDEFVAR}" == /* || "/${!USERDEFVAR}/" == */../* ]]
        then
            # Name is not inside LMOUNTPOINT; log
            LEVEL="err" MESSAGE="${USERDEFVAR} must be a relative name inside ${LMOUNTPOINT}." ozo-log
            RETURN=1
        fi
    done
    # Determine if there are no job configuration files
    if [[ -z "$( ozo-job-files )" ]]
    then
        # No job configuration files; log
        LEVEL="err" MESSAGE="No job configuration files found in ${LCONF_DIR}." ozo-log
        RETURN=1
    fi
    # Iterate over the required commands
    for COMMAND in rdiff-backup ssh mount umount findmnt blkid
    do
        # Determine if the command is not installed
        if ! command -v "${COMMAND}" > /dev/null 2>&1
        then
            # Command is not installed; log
            LEVEL="err" MESSAGE="Rdiff-Backup System is missing ${COMMAND}." ozo-log
            RETURN=1
        fi
    done
    # Determine if the device is not present
    if [[ -n "${LUUID}" ]] && ! blkid -U "${LUUID}" > /dev/null 2>&1
    then
        # Device is not present; log
        LEVEL="err" MESSAGE="Could not find ${LUUID} on this system." ozo-log
        RETURN=1
    fi
    # Determine if the mountpoint does not exist
    if [[ ! -d "${LMOUNTPOINT}" ]]
    then
        # Mountpoint does not exist; log
        LEVEL="err" MESSAGE="Mountpoint ${LMOUNTPOINT} does not exist." ozo-log
        RETURN=1
    fi
    # Return
    return ${RETURN}
}

function ozo-build-selection {
    # Function   : ozo-build-selection
    # Description: Builds the rdiff-backup selection options in the JOB_SELECTION array from the comma-separated include and exclude lists. rdiff-backup applies the first option that matches a path, so the most specific (deepest) paths are given first, and on equal depth an exclude comes before an include. This way an exclude such as /var/lib/mysql works under an include such as /var, and an include such as /var/www works under an exclude such as /var. Entries are never expanded by the shell, so rdiff-backup's own globs reach it intact.

    # Control variables
    local KIND
    local LIST
    local ENTRY
    local ENTRIES
    local DEPTH
    local STRIPPED
    local SORTED
    local -a ITEMS
    JOB_SELECTION=()
    # Iterate over the kinds, collecting "depth<TAB>kind<TAB>path" lines; kind 0 is exclude and 1 is include
    for KIND in 0 1
    do
        # Determine if the kind is exclude
        if [[ ${KIND} -eq 0 ]]
        then
            # Kind is exclude; list the excludes and the mount point
            LIST="${RDEF_EXCLUDES},${RHOST_EXCLUDES},${LMOUNTPOINT}"
        else
            # Kind is include; list the includes
            LIST="${RDEF_INCLUDES},${RHOST_INCLUDES}"
        fi
        # Split the list at the commas
        IFS=',' read -r -a ITEMS <<< "${LIST}"
        # Iterate over the entries
        for ENTRY in "${ITEMS[@]}"
        do
            # Trim surrounding white space
            ENTRY="${ENTRY#"${ENTRY%%[![:space:]]*}"}"
            ENTRY="${ENTRY%"${ENTRY##*[![:space:]]}"}"
            # Determine if the entry is empty
            if [[ -z "${ENTRY}" ]]
            then
                # Entry is empty; skip it
                continue
            fi
            # Iterate while the entry ends in a slash and isn't "/"; remove the trailing slash
            while [[ "${ENTRY}" == */ && "${ENTRY}" != "/" ]]
            do
                ENTRY="${ENTRY%/}"
            done
            # Set the depth to the number of path components
            STRIPPED="${ENTRY//[!\/]/}"
            DEPTH=${#STRIPPED}
            # Determine if the entry is the root directory
            if [[ "${ENTRY}" == "/" ]]
            then
                # Entry is the root directory; set its depth to 0
                DEPTH=0
            fi
            # Add the line for this entry
            ENTRIES+="${DEPTH}"$'\t'"${KIND}"$'\t'"${ENTRY}"$'\n'
        done
    done
    # Sort deepest first, excludes before includes on equal depth, keeping the configured order otherwise
    SORTED="$( printf '%s' "${ENTRIES}" | sort -s -t $'\t' -k1,1nr -k2,2n )"
    # Iterate over the sorted lines
    while IFS=$'\t' read -r DEPTH KIND ENTRY
    do
        # Determine if the line is empty
        if [[ -z "${ENTRY}" ]]
        then
            # Line is empty; skip it
            continue
        fi
        # Determine if the entry is an exclude
        if [[ ${KIND} -eq 0 ]]
        then
            # Entry is an exclude; add --exclude
            JOB_SELECTION+=( --exclude "${ENTRY}" )
        else
            # Entry is an include; add --include
            JOB_SELECTION+=( --include "${ENTRY}" )
        fi
    done <<< "${SORTED}"
}

function ozo-validate-job {
    # Function   : ozo-validate-job
    # Description: Performs a series of checks against the job configuration. Returns 0 (TRUE) if all checks pass and 1 (FALSE) if any check fails.

    # Control variables
    local RETURN=0
    local USERDEFVAR
    # Iterate over the required user-defined variables
    for USERDEFVAR in RHOSTUSER RHOSTFQDN RAGE
    do
        # Determine if the variable is not set
        if [[ -z "${!USERDEFVAR}" ]]
        then
            # Variable is not set; log
            LEVEL="err" MESSAGE="User-defined variable ${USERDEFVAR} is not set." ozo-log
            RETURN=1
        fi
    done
    # Determine if RSSHPORT is not set
    if [[ -z "${RSSHPORT}" ]]
    then
        # RSSHPORT is not set; set it to 22
        RSSHPORT=22
    fi
    # Determine if RHOSTFQDN is not a valid host name, SSH alias or IPv4 address
    if [[ -n "${RHOSTFQDN}" ]] && { [[ ! "${RHOSTFQDN}" =~ ^[A-Za-z0-9_]([A-Za-z0-9_.-]*[A-Za-z0-9_])?$ ]] || [[ "${RHOSTFQDN}" == *..* ]]; }
    then
        # RHOSTFQDN is not valid; log
        LEVEL="err" MESSAGE="RHOSTFQDN is not a valid host name, SSH alias or IPv4 address." ozo-log
        RETURN=1
    fi
    # Determine if RHOSTUSER is not a valid user name
    if [[ -n "${RHOSTUSER}" && ! "${RHOSTUSER}" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]]
    then
        # RHOSTUSER is not valid; log
        LEVEL="err" MESSAGE="RHOSTUSER ${RHOSTUSER} is not a valid user name." ozo-log
        RETURN=1
    fi
    # Determine if RHOST_SERVER_COMMAND is not set
    if [[ -z "${RHOST_SERVER_COMMAND}" ]]
    then
        # RHOST_SERVER_COMMAND is not set; use the read-only rdiff-backup server, as in 1.0.x
        RHOST_SERVER_COMMAND="rdiff-backup server --restrict-mode read-only"
    fi
    # Determine if RHOST_SERVER_COMMAND contains anything but words of letters, digits and _ . / = + - separated by single spaces (no quotes, braces or shell metacharacters)
    if [[ ! "${RHOST_SERVER_COMMAND}" =~ ^[A-Za-z0-9_./=+-]+( [A-Za-z0-9_./=+-]+)*$ ]]
    then
        # RHOST_SERVER_COMMAND is not valid; log
        LEVEL="err" MESSAGE="RHOST_SERVER_COMMAND ${RHOST_SERVER_COMMAND} is not a valid command (letters, digits, _ . / = + - and single spaces only)." ozo-log
        RETURN=1
    fi
    # Determine if RSSHPORT is not a port number
    if [[ ! "${RSSHPORT}" =~ ^[0-9]{1,5}$ ]] || (( 10#${RSSHPORT} < 1 || 10#${RSSHPORT} > 65535 ))
    then
        # RSSHPORT is not valid; log
        LEVEL="err" MESSAGE="RSSHPORT ${RSSHPORT} is not a port number." ozo-log
        RETURN=1
    fi
    # Determine if RAGE is not a whole number of days (1 or more)
    if [[ -n "${RAGE}" ]] && { [[ ! "${RAGE}" =~ ^[0-9]+$ ]] || (( 10#${RAGE} < 1 )); }
    then
        # RAGE is not valid; log
        LEVEL="err" MESSAGE="RAGE ${RAGE} is not a whole number of days (1 or more)." ozo-log
        RETURN=1
    fi
    # Determine if any value is not valid; stop here, because the values can't be used safely
    if [[ ${RETURN} -ne 0 ]]
    then
        # A value is not valid; return
        return ${RETURN}
    fi
    # Build the rdiff-backup selection options
    ozo-build-selection
    # Set the remote schema; the remote host's forced command (see the README) replaces the command at its end
    REMOTE_SCHEMA="ssh -o BatchMode=yes -C -p ${RSSHPORT} {h} ${RHOST_SERVER_COMMAND}"
    # Set directory for storing increments for this job
    RHOSTFQDN_INCREMENTS_DIR="${LMOUNTPOINT}/${LBACKUP_DIRNAME}/${RHOSTFQDN}"
    # Determine if creating the job directory fails
    if ! ozo-run mkdir -p "${RHOSTFQDN_INCREMENTS_DIR}"
    then
        # Creating the job directory failed; log
        LEVEL="err" MESSAGE="Unable to create ${RHOSTFQDN_INCREMENTS_DIR} to store increments for ${RHOSTFQDN}." ozo-log
        RETURN=1
    fi
    # Determine if the remote rdiff-backup server can't be reached through the same path the backup uses, which works through the forced command in the remote host's authorized_keys where "ssh host true" can't
    if ! LEVEL="err" ozo-run rdiff-backup --api-version 201 --remote-schema "${REMOTE_SCHEMA}" test "${RHOSTUSER}@${RHOSTFQDN}::/"
    then
        # Remote rdiff-backup server is not reachable; log
        LEVEL="err" MESSAGE="Unable to reach rdiff-backup on ${RHOSTFQDN} over SSH with keys (is rdiff-backup installed there, and is the key in its authorized_keys?)." ozo-log
        RETURN=1
    fi
    # Return
    return ${RETURN}
}

function ozo-rdiff-backup {
    # Function   : ozo-rdiff-backup
    # Description: Performs the configured rdiff-backup for a remote host. Returns 0 (TRUE) if the job is successful and 1 (FALSE) if there are any errors.

    # Control variable
    local RETURN=0
    # Log an operation start message
    LEVEL="info" MESSAGE="Starting Rdiff-Backup job." ozo-log
    # Determine if the rdiff-backup operation is successful
    if LEVEL="err" ozo-run rdiff-backup -v 2 --api-version 201 --remote-schema "${REMOTE_SCHEMA}" backup --create-full-path "${JOB_SELECTION[@]}" --exclude-device-files --exclude-fifos "${RHOSTUSER}@${RHOSTFQDN}::/" "${RHOSTFQDN_INCREMENTS_DIR}"
    then
        # rdiff-backup succeeded; log
        LEVEL="info" MESSAGE="Rdiff-Backup job finished with success." ozo-log
    else
        # rdiff-backup failed; log
        LEVEL="err" MESSAGE="Rdiff-Backup job failed." ozo-log
        RETURN=1
    fi
    # Return
    return ${RETURN}
}

function ozo-rdiff-maintenance {
    # Function   : ozo-rdiff-maintenance
    # Description: Removes increments older than RAGE days. rdiff-backup does nothing when no increment is old enough (and exits with its "warning" status, 2), so this always runs. Returns 0 (TRUE) if maintenance is successful and 1 (FALSE) if it fails.

    # Control variables
    local RETURN=0
    local STATUS
    # Log a maintenance start message
    LEVEL="info" MESSAGE="Performing maintenance on increments for ${RHOSTFQDN}." ozo-log
    # Remove increments older than RAGE days
    LEVEL="warning" ozo-run rdiff-backup -v 2 --api-version 201 --force remove increments --older-than "${RAGE}D" "${RHOSTFQDN_INCREMENTS_DIR}"
    # Keep the exit status
    STATUS=$?
    # Determine if the exit status has the error (1) or file error (4) bit; rdiff-backup's status is a bit mask of 1 error, 2 warning, 4 file error and 8 file warning
    if (( STATUS & 5 ))
    then
        # Removing increments is not successful; log
        LEVEL="err" MESSAGE="Unable to remove increments older than ${RAGE} days for ${RHOSTFQDN}." ozo-log
        RETURN=1
    else
        # Removing increments is successful, or there was nothing to remove; log
        LEVEL="info" MESSAGE="Removed any increments older than ${RAGE} days for ${RHOSTFQDN}." ozo-log
    fi
    # Return
    return ${RETURN}
}

function ozo-program-loop {
    # Function   : ozo-program-loop
    # Description: Validates the script configuration, validates and runs jobs, performs increments and filesystem maintenance. Returns 0 (TRUE) if the configuration validates and all jobs run and 1 (FALSE) if the configuration does not validate or any job fails.

    # Control variables
    local RETURN=0
    local CONF
    local DEFAULT_RAGE
    local -a JOBS
    # Determine if the configuration file exists and is safe to read
    if [[ -f "${CONFIGURATION}" ]] && ozo-check-config-file "${CONFIGURATION}"
    then
        # Configuration file exists and is safe; source it
        # shellcheck source=/dev/null
        source "${CONFIGURATION}"
        # Keep the main configuration's RAGE as the default for every job
        DEFAULT_RAGE="${RAGE}"
        # Determine if the configuration validates
        if ozo-validate-configuration
        then
            # Configuration validates; determine if the LUUID mounts
            if ozo-mount-uuid
            then
                # LUUID is mounted; list the jobs
                mapfile -t JOBS < <( ozo-job-files )
                # Iterate over the jobs
                for CONF in "${JOBS[@]}"
                do
                    # Unset user-defined variables, and reset RAGE so one job's value can't leak into the next
                    unset RHOSTUSER RHOSTFQDN RSSHPORT RHOST_INCLUDES RHOST_EXCLUDES RHOST_SERVER_COMMAND
                    RAGE="${DEFAULT_RAGE}"
                    # Determine if the job configuration is safe to read
                    if ! ozo-check-config-file "${CONF}"
                    then
                        # Job configuration is not safe; skip it
                        RETURN=1
                        continue
                    fi
                    # Source the job configuration
                    # shellcheck source=/dev/null
                    source "${CONF}"
                    # Determine if the job validates
                    if ozo-validate-job
                    then
                        # Job validates; determine if the backup is successful
                        if ozo-rdiff-backup
                        then
                            # Backup is successful; determine if increment maintenance is not successful
                            if ! ozo-rdiff-maintenance
                            then
                                # Increment maintenance failed; set return
                                RETURN=1
                            fi
                        else
                            # Backup failed; set return
                            RETURN=1
                        fi
                    else
                        # Job did not validate; log
                        LEVEL="err" MESSAGE="Job configuration ${CONF} did not validate; skipping it." ozo-log
                        RETURN=1
                    fi
                done
                # Unset the user-defined variables of the last job
                unset RHOSTUSER RHOSTFQDN RSSHPORT RHOST_INCLUDES RHOST_EXCLUDES RHOST_SERVER_COMMAND
                # All jobs processed; determine if LUUID is unmounted
                if ozo-umount-uuid
                then
                    # LUUID is unmounted; determine if fsck fails
                    if ! ozo-fsck-uuid
                    then
                        # Fsck failed; set return
                        RETURN=1
                    fi
                else
                    # Unmount failed; set return
                    RETURN=1
                fi
            else
                # Mount failed; set return
                RETURN=1
            fi
        else
            # Configuration did not validate; set return
            RETURN=1
        fi
    else
        # Configuration file does not exist or is not safe to read; log
        LEVEL="err" MESSAGE="Configuration file ${CONFIGURATION} does not exist or is not readable." ozo-log
        RETURN=1
    fi
    # Return
    return ${RETURN}
}

function main {
    # Function   : main
    # Description: Runs one backup cycle under a lock and logs the result. Returns 0 on success and 1 on any failure.

    # Control variables
    local EXIT=0
    local OUTPUT
    # Make new files and directories readable by root only
    umask 077
    # Add the sbin directories to PATH after anything already there, because cron's default PATH lacks them on some systems
    PATH="${PATH:+${PATH}:}/usr/local/sbin:/usr/sbin:/sbin:/usr/local/bin:/usr/bin:/bin"
    # Set variables; the environment may override these for the tests, and the defaults are the installed locations
    LCONF_DIR="${LCONF_DIR:-/etc/ozo-rdiff-backup.conf.d}"
    LMOUNTPOINT="${LMOUNTPOINT:-/srv/ozo-rdiff}"
    CONFIGURATION="${CONFIGURATION:-/etc/ozo-rdiff-backup.conf}"
    LLOCK_FILE="${LLOCK_FILE:-/run/lock/ozo-rdiff-backup.lock}"
    # Log a process start message
    LEVEL="info" MESSAGE="Rdiff-Backup process starting." ozo-log
    # Determine if another run holds the lock
    if ! { exec 9>>"${LLOCK_FILE}" && flock -n 9; } 2>/dev/null
    then
        # Another run holds the lock; log and return
        LEVEL="err" MESSAGE="Another Rdiff-Backup run is in progress (lock ${LLOCK_FILE}); not starting." ozo-log
        return 1
    fi
    # Determine if the process finished with success; log anything not already logged
    if OUTPUT="$( ozo-program-loop 2>&1 )"
    then
        # Process finished with success; log
        LEVEL="warning" ozo-log-lines "${OUTPUT}"
        LEVEL="info" MESSAGE="Rdiff-Backup finished with success." ozo-log
    else
        # Process failed; log
        LEVEL="err" ozo-log-lines "${OUTPUT}"
        LEVEL="err" MESSAGE="Rdiff-Backup finished with errors." ozo-log
        EXIT=1
    fi
    # Log a process end message
    LEVEL="info" MESSAGE="Rdiff-Backup process finished." ozo-log
    # Return
    return ${EXIT}
}

# MAIN
# Run only when executed, not when sourced (the tests source this file to test its functions)
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]
then
    main "$@"
    exit $?
fi
