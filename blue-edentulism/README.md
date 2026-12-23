# Blue-Edentulism

**Date:** December 2026  
**System:** Fedora 44 / KDE Plasma / Caelestia  
**Status:** Mitigated — original headphones pending retest

## 1. Problem description

On December 15, 2026, Orfeas began experiencing
unexpected system freezes and desktop instability.

Initially, the symptoms appeared unrelated:

- Caelestia and Quickshell crashed.
- The system occasionally became unresponsive.
- Dolphin, Kate and System Settings stopped opening.
- Bluetooth headphones repeatedly disconnected.
- Connected headphones sometimes produced no audio.

The system had been working normally the previous day,
including several hours of Bluetooth audio playback.

I initially suspected that an interrupted DNF upgrade
or a graphics-related problem might have been responsible.

However, after experiencing another freeze shortly after
connecting my JBL TUNE520BT headphones, I began investigating
a possible connection between Bluetooth and desktop instability.

## 2. Investigating the desktop failure

Although applications could not be opened normally,
I could still access the terminal.

Launching Dolphin from the terminal allowed me to inspect
the errors associated with the desktop failure.

One of the errors was:

```text
kf.kio.gui: Failed to launch process as service:
org.freedesktop.systemd1.NoSuchUnit
```

KDE could not successfully launch certain applications
through its normal systemd-based mechanism.

I initially suspected a resource exhaustion problem and
checked available disk space, inodes and memory.

```bash
df -h / /tmp /run /run/user/$(id -u)

df -i / /tmp /run /run/user/$(id -u)

free -h
```

### Results

| Resource | Observation |
|----------|-------------|
| Root filesystem | 202 GiB available |
| RAM | Approximately 11 GiB available |
| Swap | 5.5 GiB available |
| User runtime filesystem | 100% full |

The critical finding was:

```text
Filesystem    Size    Used    Avail    Use%
tmpfs         1.6G    1.6G    0        100%

Mounted on /run/user/1000
```

Despite having plenty of available RAM and permanent
storage, the user runtime filesystem was completely full.

## 3. Understanding the runtime filesystem

`/run/user/1000` is a temporary filesystem associated
with my user session.

It contains runtime files such as:

- Wayland sockets.
- Inter-process communication sockets.
- Temporary systemd service files.
- Session-specific application data.
- Quickshell runtime logs.

The filesystem is implemented using tmpfs and has
its own size limit.

Having free space on the SSD or additional available
physical memory does not automatically increase this limit.

When the runtime filesystem reached 100% capacity,
applications could no longer reliably create the temporary
files required for normal desktop functionality.

## 4. Finding what occupied the filesystem

I examined the largest files and directories:

```bash
du -ahx /run/user/$(id -u) | sort -hr | head -n 25
```

The results revealed an unusually large Quickshell log.

```text
1.6G    /run/user/1000/quickshell
1.5G    /run/user/1000/quickshell/by-id/1i95nf3qt/log.log
33M     /run/user/1000/quickshell/by-id/1i95nf3qt/log.qslog
```

A single log file had consumed almost the entire
runtime filesystem.

I inspected the log instead of immediately deleting it.

The same warning appeared repeatedly:

```text
QSocketNotifier: Invalid socket 36 and type 'Read',
disabling...
```

Quickshell was generating warnings at an exceptionally
high frequency.

The logging itself had become a resource exhaustion problem.

## 5. Investigating the origin of the log flood

I wanted to identify what had happened immediately
before the first repeated socket warning.

```bash
grep -m 1 -B 35 'QSocketNotifier: Invalid socket' \
    /run/user/1000/quickshell/by-id/1i95nf3qt/log.log \
    | tee ~/quickshell_error_origin.txt
```

This extracted the first occurrence of the warning
and the 35 preceding lines.

The relevant sequence contained:

```text
16:45:02.699 WARN org.kde.pulseaudio:
No object for name "bluez_output.[REDACTED]"

16:45:02.706 WARN org.kde.pulseaudio:
No object for name "bluez_input.[REDACTED]"

16:45:02.712 WARN:
QSocketNotifier: Socket notifiers cannot be enabled
or disabled from another thread

16:45:02.714 WARN:
QSocketNotifier: Invalid socket 36 and type 'Read',
disabling...
```

The Bluetooth audio objects disappeared immediately
before the socket warnings began.

This suggested that a Bluetooth connection or audio
device transition might have triggered a failure in
Quickshell's handling of socket notifications.

However, the sequence alone does not establish which
specific software defect caused the behaviour.

The working hypothesis was:

```text
Bluetooth audio instability
            |
            v
Bluetooth audio objects change or disappear
            |
            v
Quickshell socket notification errors
            |
            v
Uncontrolled log generation
            |
            v
User runtime filesystem becomes full
            |
            v
Desktop applications fail to launch
```

The precise relationship between the Bluetooth failure
and Quickshell's internal socket handling remains
unconfirmed.

## 6. Recovering the desktop

After preserving a sample of the diagnostic evidence,
I emptied the problematic log file.

```bash
truncate -s 0 \
    /run/user/1000/quickshell/by-id/1i95nf3qt/log.log
```

`truncate -s 0` reduces the file to zero bytes without
removing the file itself.

I then checked the available runtime filesystem space.

```bash
df -h /run/user/1000
```

Results:

| Before | After |
|--------|-------|
| 1.6 GiB used | 34 MiB used |
| 100% usage | 3% usage |

To check whether the log was still growing:

```bash
sleep 5

ls -lh /run/user/1000/quickshell/by-id/1i95nf3qt/log.log
```

The file remained empty during the observation.

Dolphin, System Settings, VSCode and other applications
were able to launch normally again.

This confirmed that the full runtime filesystem was
responsible for at least the application-launch failures.

However, clearing the log addressed the immediate
consequence, not the underlying cause.

Note: the Quickshell instance identifier in the file
path was specific to this incident and can change.

## 7. Checking the Quickshell installation

I inspected the running process and package ownership:

```bash
pgrep -a -x quickshell

rpm -qf /usr/bin/quickshell

/usr/bin/quickshell --version
```

The installed package was:

```text
quickshell-git-0.3.3^879.gitbf6302e-1.fc44.12.x86_64
```

The executable reported:

```text
Quickshell 0.3.2
Revision bf6302e33c34b2fd0a56bf542eb81e8f404ba876
```

It was distributed through the Fedora COPR repository
`avengemedia/quickshell`.

I also collected information about the most recent crash:

```bash
sudo coredumpctl -1 --no-pager info /usr/bin/quickshell \
    > ~/quickshell_latest_crash.txt 2>&1
```

## 8. Updating the system

An earlier DNF upgrade had been interrupted due to
connection problems.

Before modifying individual audio packages, I completed
a full system update to determine whether newer packages
already resolved the instability.

```bash
sudo dnf upgrade --refresh
```

The update involved hundreds of packages.

I rebooted successfully and examined the relevant
software versions.

```bash
uname -r

rpm -q quickshell-git kwin qt6-qtbase \
    pipewire pipewire-pulseaudio wireplumber bluez

systemctl --failed --no-pager

systemctl --user --failed --no-pager
```

### System versions after the update

| Component | Version |
|-----------|---------|
| Kernel | 7.3.8-200.fc44 |
| KDE KWin | 6.8.4 |
| Qt 6 | 6.11.3 |
| PipeWire | 1.6.12 |
| WirePlumber | 0.5.19 |
| BlueZ | 5.88 |
| Quickshell | Git revision bf6302e |

The user runtime filesystem returned to normal
usage after rebooting.

Unfortunately, Bluetooth audio instability persisted.

## 9. Investigating the Bluetooth audio stack

The headphones would connect but sometimes produce
no audio despite visible audio playback activity.

Repeated disconnections and changes in the selected
audio output were also observed.

To investigate the problem, I examined the audio
devices and their connections:

```bash
wpctl status
```

The output showed that the JBL headphones were
recognized as a Bluetooth audio device.

They were selected as the default output, and Spotify
had active audio streams connected to them.

This suggested that the application was attempting
to deliver audio to the correct device.

The problem was therefore not simply that the incorrect
audio output had been selected.

### Relevant software components

| Component | Function |
|-----------|----------|
| BlueZ | Linux Bluetooth protocol stack and device connections |
| PipeWire | Audio and multimedia processing |
| WirePlumber | Audio device discovery, configuration and routing |
| pipewire-pulseaudio | Compatibility with applications using PulseAudio |
| KDE / Caelestia | User interface and desktop integration |

A Bluetooth device can appear connected while its
audio transport is not functioning correctly.

## 10. Examining Bluetooth and audio service logs

I investigated the recent Bluetooth daemon logs:

```bash
sudo journalctl -b -u bluetooth \
    --since "10 minutes ago" --no-pager
```

Relevant errors included:

```text
profiles/audio/avdtp.c:cancel_request()
Start: Connection timed out (110)

profiles/audio/avdtp.c:cancel_request()
Abort: Connection timed out (110)

No matching connection for device

error updating services: Input/output error (5)

Transport endpoint is not connected (107)
```

I then examined PipeWire and WirePlumber:

```bash
journalctl --user -b \
    -u pipewire -u pipewire-pulse -u wireplumber \
    --since "10 minutes ago" --no-pager
```

The relevant errors included:

```text
spa.bluez5: Acquire ... returned error:
org.bluez.Error.Failed

Failure in Bluetooth audio transport

pw.node: running -> error (Received error event)

spa.bluez5.device: failed to switch codec (-5)
```

These errors suggested a failure in establishing or
maintaining the Bluetooth audio transport.

Reconnecting the headphones and experimenting with
the audio settings did not provide a reliable solution.

## 11. Downgrading BlueZ

Since Bluetooth had previously worked and the current
BlueZ version continued producing connection and
transport errors, I decided to test an older release.

This was a controlled downgrade of the Bluetooth
software stack, rather than a downgrade of the
entire operating system.

I first checked the installed BlueZ packages:

```bash
rpm -qa 'bluez*' | sort
```

Installed packages:

```text
bluez-5.88-1.fc44.x86_64
bluez-cups-5.88-1.fc44.x86_64
bluez-libs-5.88-1.fc44.x86_64
bluez-obexd-5.88-1.fc44.x86_64
```

I checked which versions Fedora's repositories offered:

```bash
sudo dnf repoquery --available 'bluez*' | sort
```

An older release, `5.86-4.fc44`, was available.

### Previewing the downgrade

Before applying any changes, I performed a dry run:

```bash
sudo dnf downgrade --assumeno \
    bluez-5.86-4.fc44.x86_64 \
    bluez-cups-5.86-4.fc44.x86_64 \
    bluez-libs-5.86-4.fc44.x86_64 \
    bluez-obexd-5.86-4.fc44.x86_64
```

DNF proposed downgrading exactly four packages.

| Package | Purpose |
|---------|---------|
| bluez | Core Bluetooth software and daemon |
| bluez-libs | Shared Bluetooth libraries |
| bluez-cups | Bluetooth printing integration |
| bluez-obexd | Bluetooth object and file transfer daemon |

Downgrading the related packages together avoided
retaining a mixture of BlueZ component versions.

The proposed transaction required approximately 2 MiB
of downloads and did not request the removal of
unrelated packages.

### Applying the downgrade

The downgrade command was:

```bash
sudo dnf downgrade \
    bluez-5.86-4.fc44.x86_64 \
    bluez-cups-5.86-4.fc44.x86_64 \
    bluez-libs-5.86-4.fc44.x86_64 \
    bluez-obexd-5.86-4.fc44.x86_64
```

The system was subsequently shut down and started again.

On December 23, I confirmed that the main BlueZ
package was still on the downgraded version:

```bash
rpm -q bluez
```

Output:

```text
bluez-5.86-4.fc44.x86_64
```

## 12. Results

Following the downgrade, I successfully connected
and used a different Bluetooth device.

The desktop continued functioning normally, and the
runtime filesystem remained well below its capacity.

| Problem | Outcome |
|---------|---------|
| Full runtime filesystem | Recovered |
| Applications failing to launch | Resolved |
| Bluetooth functionality | Restored with another device |
| Original JBL headphones | Pending retest |
| Quickshell log flooding | Not observed again during subsequent checks |
| Underlying Quickshell defect | Not permanently resolved |

The downgrade appears to have improved Bluetooth
functionality, although the original headphones still
need to be tested before drawing stronger conclusions.

## 13. Lessons learned

### Free disk space does not guarantee that all
filesystems have available space

The system had approximately 202 GiB of free disk
space, yet the desktop could not function normally.

A temporary filesystem with its own capacity limit
had been exhausted.

### Logs can become part of the problem

Logs are essential for diagnosing software failures,
but uncontrolled logging can itself consume resources
and cause additional failures.

### A connected Bluetooth device is not necessarily a functioning audio device

The headphones appeared connected and Spotify was
actively sending audio to them, despite the audio
transport failing.

### Downgrades should be targeted

Instead of reverting the entire operating system,
I inspected the affected component and previewed
a downgrade of its related packages.

## 14. Long-term maintenance

The BlueZ downgrade is a temporary mitigation.

Future updates may replace the downgraded version
unless the packages are explicitly version-locked.

No permanent version lock has been confirmed as part
of this investigation.

When a newer compatible BlueZ release becomes available,
I should test it rather than remain indefinitely on
an older version.

The Quickshell socket-notification failure also
deserves further investigation if it recurs.

Simply increasing the runtime filesystem limit or
repeatedly deleting the log would only delay the
consequences of another uncontrolled log flood.

## References

- https://github.com/bluez/bluez
- https://pipewire.org/
- https://pipewire.pages.freedesktop.org/wireplumber/
- https://quickshell.org/
- https://dnf5.readthedocs.io/en/stable/commands/downgrade.8.html
- https://www.freedesktop.org/software/systemd/man/latest/logind.conf.html