# Losing Connection

**Date:** December 26, 2026  
**Status:** Recovered — root cause unconfirmed  
**System:** Fedora 44, KDE Plasma, Wayland, Caelestia  
**Kernel:** 7.3.6-200.fc44.x86_64

## The problem

After experiencing a Nouveau-related failure on kernel 7.3.8,
I successfully booted into the previous kernel, 7.3.6.

However, I could no longer connect to Wi-Fi through the
graphical interface. Available networks were visible, but
selecting them did not establish a connection.

I tested both my home Wi-Fi and my phone's hotspot,
with the same result.

## Diagnostics

First, I checked whether NetworkManager recognised
the network interfaces:

    nmcli device status

The wireless interface (wlp3s0) was recognised but disconnected.

I then checked the assigned IP addresses and routing table:

    ip -br addr
    ip route

The wireless interface was down, had no IP address,
and there was no default network route.

Finally, I tested connectivity directly:

    ping -c 3 -W 2 1.1.1.1

This returned:

    ping: connect: Network is unreachable

A hostname resolution test also returned no results:

    timeout 10s getent hosts google.com

The problem was therefore more fundamental than DNS
resolution: the system had not established a network
connection in the first place.

## Understanding the problem

The Wi-Fi adapter was recognised, and available wireless
networks could be discovered.

This suggested that the hardware and its driver were
at least partially functional.

To determine whether the problem was with the graphical
interface or the underlying networking service, I bypassed
the graphical interface and used NetworkManager directly
through its command-line tool, nmcli.

## Solution

I connected to the wireless network manually:

    nmcli --ask device wifi connect "YOUR_WIFI_NAME"

The connection was established successfully, and internet
access was restored.

The --ask option allows NetworkManager to request any
required credentials interactively, without placing the
Wi-Fi password directly in the command.

## What is nmcli?

nmcli is the command-line interface for NetworkManager, (nm from network manager and cli from client)
the service responsible for managing network connections
on Fedora.

It allows users to:

- Discover available wireless networks.
- Establish and disconnect network connections.
- Inspect network devices.
- Manage saved connection profiles.
- Diagnose connectivity problems without relying on a GUI.

No additional software was required for this fix.

## Conclusion

The successful manual connection confirmed that the Wi-Fi
hardware, driver and NetworkManager were sufficiently
functional to establish a connection.

The graphical connection failure may have originated
from KDE, Caelestia or connection profile management.
The exact cause was not established.

Although this incident occurred during the investigation
of The Two-Body Problem, there is currently no evidence
that the two problems share a cause.

## If it happens again

- Check whether NetworkManager recognises the Wi-Fi adapter.
- List available wireless networks.
- Attempt a manual connection using nmcli.
- Verify that an IP address and network route are assigned.
- Investigate NetworkManager logs if the problem persists.

For now, connectivity has been restored without modifying
drivers, installing packages or changing system configuration.