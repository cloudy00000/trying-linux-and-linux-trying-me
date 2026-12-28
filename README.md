# Trying Linux and Linux Trying Me

This repository exists to catalogue the errors, trials and occasional questionable decisions I encounter while setting up and maintaining my operating system.

Welcome to **Orfeas**.

Named after Orpheus, one of my favourite figures in Greek mythology, but with an *f* instead of *ph*, because Fedora.

One important detail about me: I take aesthetics very seriously. Seriously enough to have my entire system held together by a thread just to maintain a very specific appearance.

This will probably explain some of the problems documented here.

## Meet Orfeas

| Component | Specification |
|---|---|
| Laptop | HP Victus 15 |
| CPU | Intel Core i5-12450H |
| RAM | 16 GB |
| Graphics | Intel UHD + NVIDIA RTX 3050 |
| Storage | External SK hynix 256 GB SSD |
| Distribution | Fedora 44 |
| Desktop environment | KDE Plasma |
| Display server | Wayland |
| Desktop customisation | Caelestia KDE |
| Filesystem | Btrfs with LUKS encryption |
| Shell | Bash |


The original idea was to have a personal, portable bioinformatics workstation. Somewhere I could develop, run analyses and experiment without interfering with my Windows installation, Ikaros.

It gradually evolved into the home of my programming projects, my research, my daily work and an increasingly questionable number of personal customisations.

Somewhere along the way, maintaining Linux became a project of its own.

## The inhabitants of my terminal

Orfeas is not alone. Two of my personal projects live inside its terminal:

- **Terminal Bat**
- **The Great Omniscient Guru**

Because apparently a functional terminal was not enough. You can find these projects on my other repos.


## About this repository

This is not a Linux tutorial written by someone who knows exactly what they are doing. It is a journal written by someone trying to understand what they are doing.

Each entry follows a problem I encountered, my attempts to diagnose it, the things I tried, the things that didn't work, and eventually, hopefully, the solution.

Some problems remain unresolved. Some solutions are temporary. Some might turn out to be entirely unnecessary. The point is to document the process and maybe learn something along the way.

And perhaps, eventually, reach a point where Orfeas can go to sleep and actually wake up again. (it cannot for now)


## The Journal

| # | Date | Codename | Description | Status |
|---|---|---|---|---|
| 01 | 12/26 | Orfeas, Not Morfeas | Suspend and resume failures | Unresolved |
| 02 | 12/26 | The Two-Body Problem | Hybrid graphics, Nouveau failures and GPU power management | Temporarily stabilised |
| 03 | 12/26 | I Swear I Study Here | UniBo VPN connection failure |  Resolved |
| 04 | 12/26 | Blue-Edentulism | Bluetooth audio failures and Quickshell log flooding | Partially resolved |
| 05 | 12/26 | Ctrl+Crisis | Clipboard persistence and service restart loop | resolved, with residual non-disruptive warnings |
| 06 | 12/26 | Klost in the Sauce | KWin tracker plugin incompatibility, framebuffer errors | Unresolved |
| 07 | 12/26 | Baby Im Losing Connection | Wi-Fi connection failure through the graphical interface | Recovered |
| 08 | 12/2026 | Missed Hairdresser's Appointment | SSD TRIM failure and Btrfs discard errors | Under investigation |


## Maintenance and Diagnostics

In addition to documenting individual incidents, this repository
contains a growing collection of tools and references for general
Linux system maintenance.

The [maintenance directory](maintenance/) includes:

- A diagnostic command and flag reference.
- Explanations of Linux services, resources and system logs.
- Basic Bash scripting concepts.
- General troubleshooting methodology.
- A reusable system health-check script.

The health-check script combines general system diagnostics
with monitoring tailored to Orfeas's previous problems.

Two personal terminal commands are available:

| Command | Purpose |
|---|---|
| `health-check` | Display a system health report |
| `health-check.txt` | Generate and save a timestamped diagnostic report |

The script is read-only and does not perform automatic repairs.

The objective is to recognise problems independently,
understand their causes and make informed maintenance decisions
rather than blindly executing commands.

