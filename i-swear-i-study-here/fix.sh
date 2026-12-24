#!/usr/bin/env bash

# I Swear I Study Here
# UniBo OpenVPN / NetworkManager repair
# Fedora 44
# December 2026
#
# Historical command record.
# Review and execute individual sections manually.
# Personal VPN identifiers have been redacted.

VPN="<VPN_PROFILE_NAME>"
OLD="/root/.local/share/networkmanagement/certificates/nm-openvpn"
NEW="/etc/openvpn/client/unibo"

# 1. Examine VPN and SELinux errors.

sudo journalctl -b --since "10 minutes ago" --no-pager \
    | grep -Ei 'openvpn|vpn-connection|avc.*denied|vpn plugin' \
    | tail -60

# 2. Create the OpenVPN certificate directory.

sudo mkdir -p "$NEW"

# Original certificate-copy command:
# Verify source accessibility and file names first.
#
# sudo cp -n "$OLD/"* "$NEW/" 2>/dev/null || true

# 3. Correct ownership, permissions and SELinux labels.

sudo chown -R root:root "$NEW"

sudo find "$NEW" -type f -exec chmod 600 {} +

sudo restorecon -RF "$NEW"

# 4. Original attempt to replace certificate paths.
# Recorded for historical purposes.
# Do not repeat without reviewing the escaping issue.
#
# DATA="$(nmcli -g vpn.data connection show "$VPN")"
#
# nmcli connection modify "$VPN" \
#     vpn.data "${DATA//$OLD/$NEW}"

# 5. Inspect the VPN parameters.

nmcli -g vpn.data connection show "$VPN" \
    | tr ',' '\n' \
    | grep -Ei 'remote|port|proto|connection-type|cipher|cert|key'

# 6. Correct the malformed cipher configuration.

sudo nmcli connection modify "$VPN" \
    +vpn.data "data-ciphers=AES-128-GCM:AES-128-CBC"

# 7. Correct the remote endpoint.
# Replace placeholders using the original university profile.
#
# sudo nmcli connection modify "$VPN" \
#     +vpn.data 'remote=SERVER_ADDRESS:PORT:udp'

# 8. Establish the VPN connection.

nmcli --ask connection up "$VPN"

# 9. Verify the active connection.

nmcli connection show --active

# 10. Verify access to the university VM.

ssh unibo-vm