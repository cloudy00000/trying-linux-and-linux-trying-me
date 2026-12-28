#!/usr/bin/env bash

# Orfeas — System Health Check
# Read-only diagnostics.

# Function to execute diagnostic commands
run() {
    local rc

    timeout --kill-after=2s 10s "$@"
    rc=$?

    if (( rc != 0 )); then
        printf '[Check returned exit code %s; continuing.]\n' "$rc"
    fi
}

# Function to format section headings
section() {
    printf '\n=== %s ===\n' "$1"
}

# Prevent execution as root
if (( EUID == 0 )); then
    echo "Run this script as your regular user, not root."
    exit 1
fi

# Locate the user's runtime directory
runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"

# General information
section "ORFEAS — HEALTH CHECK"
date --iso-8601=seconds

section "KERNEL AND UPTIME"
run uname -r
run uptime
run nproc

# Resources
section "MEMORY"
run free -h

section "FILESYSTEM SPACE"
run df -h / /tmp /run "$runtime_dir"

section "STORAGE DEVICES"
run lsblk -o NAME,TYPE,SIZE,MODEL,TRAN,FSTYPE,MOUNTPOINTS

section "FILESYSTEM INODES"
run df -i / /tmp /run "$runtime_dir"

# Services
section "FAILED SYSTEM SERVICES"
run systemctl --failed --no-pager

section "FAILED USER SERVICES"
run systemctl --user --failed --no-pager

# Ctrl+Crisis
section "CLIPBOARD SERVICE"
run systemctl --user show cliphist.service \
    -p LoadState \
    -p UnitFileState \
    -p ActiveState \
    -p SubState \
    -p NRestarts \
    -p MemoryCurrent

section "RECENT CLIPBOARD LOGS"
run journalctl --user -u cliphist.service \
    -b -n 20 --no-pager

# Blue-Edentulism
section "QUICKSHELL RUNTIME SPACE"

if [[ -d "$runtime_dir/quickshell" ]]; then
    run du -sh "$runtime_dir/quickshell"
else
    echo "No Quickshell runtime directory found."
fi

# The Two-Body Problem
section "GRAPHICS DEVICES"
run bash -o pipefail -c \
    "lspci -nnk | grep -EA4 'VGA|3D|Display'"

# Losing Connection
section "NETWORK"
run nmcli device status

# System journal
section "RECENT SYSTEM ERRORS"
run journalctl -b -p err -n 30 --no-pager

section "CRITICAL SYSTEM ERRORS"
run journalctl -b -p crit -n 20 --no-pager

section "JOURNAL STORAGE USAGE"
run journalctl --disk-usage

section "RECENT KERNEL WARNINGS AND ERRORS"
run journalctl -k -b -p warning -n 20 --no-pager

section "HEALTH CHECK COMPLETE"