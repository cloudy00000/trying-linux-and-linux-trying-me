#!/usr/bin/env bash

# Blue-Edentulism
# Fedora 44 / KDE Plasma / Caelestia
# December 2026
#
# Historical repair commands.
# Review and execute individual sections manually.

# 1. Identify resource exhaustion.

df -h / /tmp /run /run/user/$(id -u)

df -i / /tmp /run /run/user/$(id -u)

free -h

du -ahx /run/user/$(id -u) | sort -hr | head -n 25

# 2. Preserve diagnostic evidence.
# This path was specific to the affected Quickshell instance.

grep -m 1 -B 35 'QSocketNotifier: Invalid socket' \
    /run/user/1000/quickshell/by-id/1i95nf3qt/log.log \
    | tee ~/quickshell_error_origin.txt

# 3. Recover runtime filesystem space.
# Historical path: do not execute without verifying
# the affected file in the current session.

# truncate -s 0 \
#     /run/user/1000/quickshell/by-id/1i95nf3qt/log.log

df -h /run/user/$(id -u)

# 4. Complete system updates.

sudo dnf upgrade --refresh

# Reboot performed manually.

# 5. Inspect Bluetooth audio routing.

wpctl status

# 6. Examine Bluetooth and audio logs.

sudo journalctl -b -u bluetooth \
    --since "10 minutes ago" --no-pager

journalctl --user -b \
    -u pipewire -u pipewire-pulse -u wireplumber \
    --since "10 minutes ago" --no-pager

# 7. Identify installed and available BlueZ packages.

rpm -qa 'bluez*' | sort

sudo dnf repoquery --available 'bluez*' | sort

# 8. Preview the downgrade.

sudo dnf downgrade --assumeno \
    bluez-5.86-4.fc44.x86_64 \
    bluez-cups-5.86-4.fc44.x86_64 \
    bluez-libs-5.86-4.fc44.x86_64 \
    bluez-obexd-5.86-4.fc44.x86_64

# 9. Apply the downgrade.

sudo dnf downgrade \
    bluez-5.86-4.fc44.x86_64 \
    bluez-cups-5.86-4.fc44.x86_64 \
    bluez-libs-5.86-4.fc44.x86_64 \
    bluez-obexd-5.86-4.fc44.x86_64

# System shutdown and restart performed manually.

# 10. Verify the installed version and runtime resources.

rpm -qa 'bluez*' | sort

df -h /run/user/$(id -u)

systemctl --failed --no-pager