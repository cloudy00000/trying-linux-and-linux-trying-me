#!/bin/bash

# Losing Connection
# Date: 2026-12-26
#
# Record of diagnostic and recovery commands.
# No additional packages or driver changes required.

# 1. Check the running kernel
uname -r

# 2. Check network interfaces
nmcli device status

# 3. Check IP addresses
ip -br addr

# 4. Check the routing table
ip route

# 5. Test internet connectivity
ping -c 3 -W 2 1.1.1.1

# 6. Test hostname resolution
timeout 10s getent hosts google.com

# 7. List available Wi-Fi networks
nmcli device wifi list

# 8. Connect manually
# Replace YOUR_WIFI_NAME with the actual network name.
nmcli --ask device wifi connect "YOUR_WIFI_NAME"

# 9. Verify connectivity after connecting
nmcli device status
ip -br addr
ip route
ping -c 3 -W 2 1.1.1.1

# Additional diagnostics if the problem returns:
# sudo journalctl -b -u NetworkManager --no-pager -n 100