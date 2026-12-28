# Orfeas — Maintenance and Diagnostics

The incident journal documents problems encountered while
setting up and maintaining Orfeas.

This directory serves a different purpose: understanding
how to monitor the system, identify abnormal behaviour,
and perform initial diagnostics independently.

The objective is to maintain a reliable workstation,
not to achieve an entirely error-free system journal.

Also an automatic and erasy to understand system specific diagnostics run pipeline where i would not have to run all commands manually.

## 1. The health-check script

`health-check.sh` collects information about the current
state of the system, including:

- Running kernel and uptime.
- RAM and swap utilisation.
- Filesystem capacity.
- Failed system and user services.
- Clipboard service status.
- Quickshell runtime space usage.
- Graphics device detection.
- Network connectivity.
- Recent system and kernel errors.

The script is read-only. It does not install packages,
restart services, delete files or modify configurations.

### Running the script

From the repository root:

```bash
bash maintenance/health-check.sh
```


### Creating a terminal command

Make the script executable:

```bash
chmod +x maintenance/health-check.sh
```

Create a symbolic link:

```bash
ln -s "$(pwd)/maintenance/health-check.sh" ~/.local/bin/health-check
```

The command can then be executed from any directory,
provided ~/.local/bin is included in PATH:

```bash
health-check
```

A symbolic link points to the original script rather
than creating a separate copy. Changes to the original
script are therefore reflected automatically.

### Saving diagnostic reports

Creating an automatic timestamped report command. By addint to the `~/.bashrc`

```bash
# Generate a timestamped system health report
health-check.txt() {
    mkdir -p ~/orfeas-diagnostics || return

    health-check 2>&1 | tee \
        ~/orfeas-diagnostics/health-$(date +%F-%H%M%S).txt
}
```

The date and time are added automatically, preventing
reports generated at different times from overwriting
one another. Also different versions for the same day.


## 2. General diagnostic commands

Help understanding the script

| Command | Purpose |
|---|---|
| `uname -r` | Display the currently running kernel |
| `uptime` | Display uptime and system load averages |
| `nproc` | Display the number of available logical CPUs |
| `free -h` | Display RAM and swap utilisation |
| `df -h` | Display filesystem capacity |
| `df -i` | Display inode utilisation |
| `du -sh PATH` | Calculate the total size of a directory |
| `top` | Monitor processes and resource utilisation |
| `systemctl --failed` | List failed system services |
| `systemctl --user --failed` | List failed user services |
| `journalctl -b -p err` | Display errors from the current boot |
| `journalctl -k -b` | Display kernel messages |
| `lsblk -f` | Display storage devices and filesystems |
| `lspci -nnk` | Display PCI devices and associated drivers |
| `lsusb` | Display connected USB devices |
| `nmcli device status` | Display network device state |
| `ip -br addr` | Display IP addresses and interface states |
| `ip route` | Display the routing table |
| `wpctl status` | Display PipeWire audio devices and streams |



## 3. Memory and CPU utilisation

### Checking memory

```bash
free -h
```

| Field | Meaning |
|---|---|
| total | Total memory available to the OS |
| used | Memory currently in use |
| free | Completely unused memory |
| shared | Memory used by shared allocations, including tmpfs |
| buff/cache | Memory used for buffers and caches |
| available | Estimated memory available for new applications without swapping |
| swap | Space used to move memory pages out of RAM |

Linux deliberately uses otherwise unused RAM for caching.

A low amount of free RAM does not necessarily indicate
a memory problem. The available column is generally
more useful.

Swap utilisation is not automatically a problem either.
However, increasing swap activity combined with low
available memory and poor responsiveness may indicate
memory pressure.

### Checking CPU load

```bash
uptime
nproc
top
```

Uptime displays three load averages representing the
last 1, 5 and 15 minutes.

These values represent runnable tasks and tasks waiting
in certain types of uninterruptible I/O.

They should be interpreted relative to the number of
available logical CPU cores and the workload currently
being executed.

A temporary increase during a computationally demanding
task is expected.

## 4. Storage and temporary filesystems

```bash
df -h / /tmp /run /run/user/$(id -u)
```

### Filesystem and directory flags

| Command | Flag | Meaning |
|---|---|---|
| df | -h | Human-readable filesystem sizes |
| df | -i | Display inode utilisation |
| du | -s | Display only the total size |
| du | -h | Human-readable sizes |
| du | -a | Include individual files |
| du | -x | Remain within the same filesystem |
| sort | -h | Sort human-readable numerical sizes |
| sort | -r | Reverse sorting order |
| head | -n 25 | Display the first 25 lines |

The df command reports available space on filesystems,
whereas du calculates the space occupied by specific
files and directories.

### Why /run/user/1000 matters

During Blue-Edentulism, Quickshell produced a log file
approximately 1.5 GB in size.

This filled the entire 1.6 GB user runtime filesystem,
causing applications to stop launching despite there
being approximately 202 GB of free SSD space.

The user runtime directory is a separate temporary,
memory-backed filesystem. Its capacity is independent
of the remaining SSD storage capacity.

Check its utilisation:

```bash
df -h /run/user/$(id -u)
```

Check Quickshell's directory:

```bash
du -sh /run/user/$(id -u)/quickshell
```

Identify the largest files and directories:

```bash
du -ahx /run/user/$(id -u) | sort -hr | head -n 25
```

Identify the source of excessive space consumption
before deleting or truncating any files.

## 5. System and user services

Systemd manages services and other system units.

System services operate at the operating-system level,
whereas user services belong to a particular user's
session.

### Checking failed services

```bash
systemctl --failed --no-pager
systemctl --user --failed --no-pager
```

### Useful systemctl options

| Option or command | Meaning |
|---|---|
| --user | Access the current user's service manager |
| --failed | Display failed units |
| status SERVICE | Display service status and recent messages |
| show SERVICE | Display service properties |
| -p PROPERTY | Select a particular property |
| is-enabled SERVICE | Check the unit's enablement state |
| --no-pager | Print directly to the terminal |

A failed optional service does not necessarily mean
the operating system is malfunctioning.

Similarly, a service being active does not prove that
its intended functionality is working correctly.

### Checking the clipboard service

Related incident: Ctrl+Crisis.

```bash
systemctl --user show cliphist.service \
    -p LoadState \
    -p UnitFileState \
    -p ActiveState \
    -p SubState \
    -p NRestarts \
    -p MemoryCurrent
```

| Property | Expected result |
|---|---|
| LoadState | loaded |
| UnitFileState | enabled |
| ActiveState | active |
| SubState | running |
| NRestarts | Ideally 0, or otherwise stable |
| MemoryCurrent | Stable memory utilisation |

Previously, the clipboard service reached 198 restarts
because the old clipboard persistence helper failed
to obtain a required Wayland protocol.

The replacement helper restored functionality.

An isolated startup retry is less concerning than a
continuously increasing restart count.

NRestarts does not represent the entire lifetime of
the service. Its value may reset after a reboot or
changes in service-manager state.

Check recent clipboard logs:

```bash
journalctl --user -u cliphist.service -b -n 30 --no-pager
```

Search the retained logs from the past seven days:

```bash
journalctl --user -u cliphist.service \
    --since "7 days ago" --no-pager \
    | grep -Ei 'error|warn|fail|restart|not found' \
    | tail -n 40
```

This searches for error-related words even when the
application does not assign an error severity to its
journal messages.

Functional verification should also include:

- Copying and pasting text.
- Retrieving previous clipboard entries.
- Copying and pasting screenshots after a delay.
- Repeating the tests after reboot.

## 6. Reading the system journal

The system journal contains messages generated by the
kernel, system services and user applications.

Rather than reading the entire journal, it is useful
to filter messages by component, severity, boot or time.

### Journalctl flag reference

| Flag | Meaning | Example |
|---|---|---|
| -b | Current boot if no value is supplied | `journalctl -b` |
| -b -1 | Previous recorded boot | `journalctl -b -1` |
| -k | Kernel messages only | `journalctl -k -b` |
| --user | Current user's journal | `journalctl --user -b` |
| -u UNIT | Filter by service or unit | `journalctl -u bluetooth.service` |
| -p LEVEL | Given severity or higher | `journalctl -p err` |
| -n NUMBER | Last N matching entries | `journalctl -n 50` |
| --since | Starting time | `journalctl --since "1 hour ago"` |
| --until | Ending time | `journalctl --until "today 12:00"` |
| -g PATTERN | Filter using a regular expression | `journalctl -g 'nouveau'` |
| -f | Follow new messages live | `journalctl -f` |
| --no-pager | Disable the interactive pager | `journalctl --no-pager` |
| --list-boots | List recorded boots | `journalctl --list-boots` |
| --disk-usage | Display total journal storage | `journalctl --disk-usage` |

Flags can be combined.

For example:

```bash
sudo journalctl -k -b -1 -p warning -n 50 --no-pager
```

This displays the last 50 kernel messages with warning
severity or higher from the previous recorded boot.

### Journal severity levels

| Level | Name | Meaning |
|---|---|---|
| 0 | emerg | System unusable |
| 1 | alert | Immediate action required |
| 2 | crit | Critical condition |
| 3 | err | Error condition |
| 4 | warning | Warning condition |
| 5 | notice | Normal but significant event |
| 6 | info | General information |
| 7 | debug | Detailed diagnostic information |

Lower numerical values indicate higher severity.

When using:

```bash
journalctl -p err
```

The output includes levels 0 through 3, not exclusively
level 3.

Severity is assigned by the component producing the
message. A warning repeated thousands of times can
be more problematic than an isolated error.

### Checking current system errors

```bash
sudo journalctl -b -p err -n 30 --no-pager
```

### Checking errors after a crash

```bash
sudo journalctl -b -1 -p err -n 50 --no-pager
```

For previous kernel messages specifically:

```bash
sudo journalctl -k -b -1 -n 100 --no-pager
```

Previous boot logs are only available if they have
been retained. A sudden crash may also prevent the
final messages from being saved.

## 7. Filtering command output

Commands can be combined using pipes to extract
relevant information from larger outputs.

| Syntax or flag | Meaning |
|---|---|
| `command1 \| command2` | Pass the first command's output into the second |
| `grep` | Search text for matching patterns |
| `grep -i` | Ignore case |
| `grep -E` | Enable extended regular expressions |
| `grep -A4` | Include four lines after each match |
| `grep -B4` | Include four lines before each match |
| `grep -C4` | Include four lines before and after each match |
| `grep -m 1` | Stop after the first matching line |
| `head -n 20` | Return the first 20 lines |
| `tail -n 20` | Return the last 20 lines |
| `>` | Redirect output into a file, overwriting it |
| `>>` | Append output to a file |
| `2>&1` | Redirect standard error into standard output |
| `tee` | Display output while simultaneously saving it |
| `tee -a` | Display output while appending it to a file |

For example:

```bash
lspci -nnk | grep -EA4 'VGA|3D|Display'
```

This filters the PCI device list to graphics-related
devices and includes the following four lines to
provide additional context.

## 8. Understanding the health-check script

### The shebang

```bash
#!/usr/bin/env bash
```

Specifies that the script should be interpreted using Bash.

### Functions

```bash
section() {
    printf '\n=== %s ===\n' "$1"
}
```

Functions allow a sequence of instructions to be
defined once and reused throughout the script.

| Syntax | Meaning |
|---|---|
| section() | Define a function |
| $1 | First argument passed to the function |
| "$@" | All arguments, preserving argument boundaries |
| printf | Print formatted output |
| %s | String placeholder |
| \n | New line |

The section function is responsible for formatting
the headings in the terminal output.

### Command timeouts

```bash
run() {
    local rc

    timeout --kill-after=2s 10s "$@"
    rc=$?

    if (( rc != 0 )); then
        printf '[Check returned exit code %s; continuing.]\n' "$rc"
    fi
}
```

The run function executes diagnostic commands with
a time limit.

This reduces the likelihood of an unresponsive
diagnostic command preventing subsequent checks.

| Syntax | Meaning |
|---|---|
| local rc | Define a function-local variable |
| timeout 10s | Request termination after 10 seconds |
| --kill-after=2s | Force termination after another 2 seconds if necessary |
| $? | Exit code of the preceding command |
| (( rc != 0 )) | Check whether the exit code is non-zero |
| fi | End of an if statement |

A timeout cannot guarantee termination of a process
stuck in an uninterruptible kernel operation.

### Common command exit codes

| Code | Common meaning |
|---|---|
| 0 | Successful execution |
| 1 | General failure or command-specific condition |
| 2 | Often incorrect usage or arguments |
| 124 | Timeout exceeded |
| 126 | Command found but cannot be executed |
| 127 | Command not found |
| 130 | Interrupted by SIGINT, usually Ctrl+C |
| 137 | Terminated by SIGKILL |

Individual commands may define additional exit codes.

A non-zero exit code must be interpreted in the
context of the command that produced it.

### Variables and command substitution

```bash
runtime_dir="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
```

This identifies the runtime directory belonging
to the current user without hardcoding the user ID.

| Syntax | Meaning |
|---|---|
| $VARIABLE | Retrieve a variable's value |
| $(command) | Substitute the output of a command |
| ${VARIABLE:-fallback} | Use a fallback when a variable is unset or empty |
| id -u | Display the current user's numerical ID |
| $EUID | Effective user ID |

On Orfeas, this runtime directory is normally
/run/user/1000.

### Conditional checks

```bash
if [[ -d "$runtime_dir/quickshell" ]]; then
    run du -sh "$runtime_dir/quickshell"
else
    echo "No Quickshell runtime directory found."
fi
```

This checks whether a directory exists before
attempting to calculate its size.

### Bash file test flags

| Flag | Meaning |
|---|---|
| -d | Directory exists |
| -f | Regular file exists |
| -e | Filesystem entry exists |
| -r | File is readable |
| -w | File is writable |
| -x | File is executable |
| -s | File exists and is not empty |

### Running pipelines

```bash
run bash -o pipefail -c \
    "lspci -nnk | grep -EA4 'VGA|3D|Display'"
```

The -c flag tells Bash to execute a command string.

The pipefail option allows a failure earlier in
a pipeline to be reflected in the pipeline's exit
code, rather than considering only the final command.

### Date formatting

```bash
date +%F-%H%M%S
```

| Format | Meaning |
|---|---|
| %F | YYYY-MM-DD |
| %Y | Four-digit year |
| %m | Month |
| %d | Day |
| %H | Hour in 24-hour format |
| %M | Minute |
| %S | Second |

This is used to generate unique timestamped names
for diagnostic reports.

## 9. Targeted diagnostics

These commands are intended for investigating
specific symptoms rather than routine daily use.

### The Two-Body Problem — Graphics

```bash
uname -r
lspci -nnk | grep -EA4 'VGA|3D|Display'
lspci -nn -d 10de:
lsmod | grep -E '^(nouveau|nvidia|i915|xe|nova)'
```

Kernel graphics messages:

```bash
sudo journalctl -k -b \
    -g 'nouveau|nvidia|i915|GPU|D3cold' --no-pager \
    | tail -n 60
```

Hardware detection, loaded kernel modules and
the driver assigned to a device are different
aspects of the graphics configuration.

### Blue-Edentulism — Bluetooth

```bash
rpm -q bluez pipewire pipewire-pulseaudio wireplumber
wpctl status
```

```bash
sudo journalctl -b -u bluetooth.service \
    --since "10 minutes ago" --no-pager
```

```bash
journalctl --user -b \
    -u pipewire.service \
    -u pipewire-pulse.service \
    -u wireplumber.service \
    --since "10 minutes ago" --no-pager
```

These commands help distinguish Bluetooth connection
problems from audio routing and streaming problems.

### Losing Connection — Networking

```bash
nmcli device status
ip -br addr
ip route
ping -c 3 -W 2 1.1.1.1
timeout 10s getent hosts google.com
```

The tests examine different stages of connectivity:

- Network interface detection and connection state.
- IP address assignment.
- Availability of a network route.
- Reachability of an external IP address.
- Hostname resolution.

Some networks block ping traffic even when internet
access is otherwise functional.

Additional NetworkManager diagnostics:

```bash
sudo journalctl -b -u NetworkManager.service \
    -n 50 --no-pager
```

### Orfeas, Not Morfeas — Suspend and resume

```bash
sudo journalctl -b -u systemd-suspend.service --no-pager
```

```bash
sudo journalctl -k -b \
    -g 'PM:|suspend|resume|D3cold' --no-pager \
    | tail -n 60
```

After a forced restart, inspect the previous boot
using -b -1 instead of -b.

## 10. When should I actually investigate?

| Normal | Monitor | Investigate promptly |
|---|---|---|
| RAM used for caching | Increasing memory pressure | System freezes |
| Isolated warnings | Repeated warnings | Kernel crashes |
| Stable log sizes | Rapidly growing logs | Full filesystems |
| Temporary CPU spikes | Sustained unusual CPU usage | Storage I/O errors |
| Functional services | New failed optional services | Continuous restart loops |
| Normal boot and shutdown | Increasing shutdown times | Unexpected shutdowns |
| Detected hardware | Intermittent disconnections | Unexpectedly missing hardware |

The existence of a warning does not automatically
justify changing the system.

Repeated messages, increasing resource utilisation
and errors that correlate with actual symptoms
deserve more attention.

