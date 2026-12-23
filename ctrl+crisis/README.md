# Ctrl+Crisis

**Date:** December 2026  
**Status:** Functional — startup verification pending  
**System:** Fedora 44 / KDE Plasma / Caelestia

## 1. Problem description

While investigating system instability on Orfeas,
I discovered that Caelestia's clipboard history service
was repeatedly failing and restarting.

The service had accumulated 198 restarts before
I manually stopped it.

I also experienced problems with clipboard persistence,
particularly when taking screenshots. Screenshots would
sometimes become unavailable before I could paste them.

The objective was to restore clipboard functionality
without compromising the rest of the desktop environment.

## 2. Initial diagnostics

I examined the clipboard service logs:

```bash
journalctl --user -u cliphist.service -b -n 30 --no-pager
```

The recurring error was:

```text
Failed to get clipboard manager (ZwlrDataControlManagerV1)
Error: global with interface "zwlr_data_control_manager_v1"
not found
```

I inspected the service configuration:

```bash
systemctl --user cat cliphist.service
cat ~/.local/bin/caelestia-cliphist
```

The service runs three processes:

| Component | Purpose |
|-----------|---------|
| wl-paste | Monitors clipboard events |
| cliphist | Stores clipboard history |
| wl-clip-persist | Preserves clipboard contents after the source application closes |

The service was configured with `Restart=always` and
`RestartSec=3`, resulting in repeated attempts to restart
the failing processes.

As an immediate containment measure, I disabled it:

```bash
systemctl --user disable --now cliphist.service
```

This stopped the restart loop but did not solve
the underlying problem.

## 3. Understanding the incompatibility

Wayland applications communicate with the compositor
through defined protocols.

The error indicated that a clipboard component was
requesting a protocol that the compositor was not
advertising.

I examined the installed package versions:

```bash
rpm -q wl-clipboard wl-clip-persist cliphist
```

| Package | Installed version |
|---------|-------------------|
| wl-clipboard | 2.2.1 development snapshot |
| wl-clip-persist | 0.4.1 (Fedora 43 package) |
| cliphist | 0.7.0 |

The initial hypothesis was that one or more clipboard
components were incompatible with the current KDE
Wayland environment.

## 4. Preparing the build environment

Newer versions of the clipboard tools were available
upstream, so I decided to compile them from source.

First, I checked which development tools were
already installed:

```bash
rpm -q gcc meson ninja-build pkgconf-pkg-config \
    wayland-devel wayland-protocols-devel rust cargo
```

I installed the missing dependencies:

```bash
sudo dnf install meson wayland-protocols-devel rust cargo
```

### What these tools do

| Tool | Purpose |
|------|---------|
| GCC | Compiles C source code |
| Meson | Configures and manages software builds |
| Ninja | Executes the compilation steps |
| pkgconf | Locates installed development libraries |
| wayland-devel | Provides Wayland development headers |
| wayland-protocols-devel | Provides Wayland protocol definitions |
| Rust | Compiles Rust source code |
| Cargo | Manages Rust dependencies and builds |

The DNF transaction also included `rust-std-static`,
a dependency required by the Rust development environment.

The transaction requested approximately 83 MiB of
downloads and 312 MiB of additional disk space.

## 5. First attempt: compiling wl-clipboard

I downloaded wl-clipboard 2.3.0 from its upstream repository.

```bash
mkdir -p ~/src
cd ~/src

git clone --depth 1 --branch v2.3.0 \
    https://github.com/bugaevc/wl-clipboard.git \
    wl-clipboard-2.3.0

cd wl-clipboard-2.3.0
```

The selected release was checked out at commit:

    67a7b937895bceec1ae5ccebb10216f63f70ca1b

I configured and compiled the source:

```bash
meson setup build \
    --prefix="$HOME/.local/opt/caelestia-clipboard"

meson compile -C build
meson install -C build
```

The intention was to install the newer version locally,
without replacing Fedora's system-managed binaries.

### Installation complication

Although a local installation prefix was specified,
Meson attempted to install Fish shell completion files
under `/usr/share/fish/vendor_completions.d`.

I accepted its request for elevated privileges,
which resulted in two Fedora-managed completion files
being modified.

I identified these changes using:

```bash
rpm -V wl-clipboard
```

I restored the original package files:

```bash
sudo dnf reinstall wl-clipboard
rpm -V wl-clipboard
```

The final verification returned no output, indicating
that the package files matched RPM's recorded metadata.

### Revising the hypothesis

Before replacing the system version, I tested Fedora's
existing wl-paste binary directly:

```bash
timeout 15s /usr/bin/wl-paste --type text --watch \
    sh -c 'cat >/dev/null; echo "Clipboard event received"'
```

The binary successfully detected clipboard events.

This demonstrated that replacing wl-clipboard was
not necessary for the tested functionality.

The locally compiled 2.3.0 version was therefore
not incorporated into the final service configuration.

In retrospect, testing the installed components
individually before compiling replacements would
have saved time.

## 6. Second attempt: compiling wl-clip-persist

The remaining suspect was wl-clip-persist 0.4.1.

Version 0.5.0 supports the newer ext-data-control-v1
Wayland protocol in addition to the older wlroots protocol.

I downloaded the tagged release:

```bash
cd ~/src

git clone --depth 1 --branch v0.5.0 \
    https://github.com/Linus789/wl-clip-persist.git \
    wl-clip-persist-0.5.0

cd wl-clip-persist-0.5.0
```

Release commit:

    e26fde01c13922e3a65049dafb7d5adfbc52626e

I compiled it using Cargo:

```bash
cargo build --release --locked --jobs 4
```

The flags specify:

- `--release`: produce an optimized executable.
- `--locked`: use the dependency versions recorded
  in Cargo.lock.
- `--jobs 4`: limit compilation to four parallel jobs.

Cargo downloaded 56 dependency crates, approximately
5.4 MiB in total.

Compilation completed successfully in 42.39 seconds.

```bash
./target/release/wl-clip-persist --version
```

Output:

    wl-clip-persist 0.5.0

## 7. Testing compatibility

Before installing the binary, I ran it independently
of Caelestia:

```bash
timeout --kill-after=2s 15s \
    ./target/release/wl-clip-persist --clipboard regular

echo "Exit code: $?"
```

Output:

    Exit code: 124

The process remained running until the timeout
terminated it, without producing the previous
Wayland protocol error.

This was sufficient to proceed with integration
testing, although it did not yet establish complete
clipboard functionality.

## 8. Installing the compatible version

Rather than overwriting the Fedora package,
I installed the compiled executable in an isolated
directory:

```bash
install -Dm755 target/release/wl-clip-persist \
    ~/.local/opt/wl-clip-persist-0.5.0/bin/wl-clip-persist
```

This approach was chosen because it:

- Avoids modifying system-managed executables.
- Does not require root privileges.
- Allows Fedora to continue managing its own packages.
- Makes the local replacement easily reversible.

## 9. Configuring the clipboard service

I created a systemd drop-in configuration:

```bash
mkdir -p ~/.config/systemd/user/cliphist.service.d

vim ~/.config/systemd/user/cliphist.service.d/90-local-persist.conf
```

Configuration:

```ini
[Unit]
StartLimitIntervalSec=60s
StartLimitBurst=3

[Service]
Environment="PATH=%h/.local/opt/wl-clip-persist-0.5.0/bin:/usr/bin"
RestartSec=5s
```

The modified PATH makes the clipboard service find
the locally compiled wl-clip-persist first, while
continuing to use Fedora's wl-paste and cliphist.

The restart limits prevent the rapid, uncontrolled
restart loop encountered during the original failure.

I reloaded systemd and started the service manually:

```bash
systemctl --user daemon-reload
systemctl --user start cliphist.service
systemctl --user status cliphist.service --no-pager
```

## 10. Verification

The service successfully launched all three processes.

I verified that the expected local executable
was running:

```bash
readlink -f /proc/8731/exe
```

Output:

    /home/maria/.local/opt/wl-clip-persist-0.5.0/bin/wl-clip-persist

Note: 8731 was the process ID during this particular
test, not a constant value.

I examined the service state:

```bash
systemctl --user show cliphist.service \
    -p ActiveState -p SubState -p NRestarts -p MemoryCurrent
```

Results:

| Diagnostic | Result |
|------------|--------|
| ActiveState | active |
| SubState | running |
| NRestarts | 0 |
| Memory consumption | 13.8 MiB |
| Original protocol error | Absent |
| Clipboard functionality | Restored |

The runtime filesystem was also checked because of
previous problems with excessive Quickshell logging.

```bash
df -h /run/user/$(id -u)
du -sh /run/user/$(id -u)/quickshell
```

Runtime filesystem usage remained at 1%.

## 11. Secondary issue: startup timing

After enabling the service and rebooting, I observed
one failed startup followed by a successful restart.

The journal revealed the cause:

| Time | Event |
|------|-------|
| 23:39:30 | Clipboard service starts and fails |
| 23:39:33 | KWin starts and Wayland becomes available |
| 23:39:35 | Graphical session becomes ready |
| 23:39:35 | Clipboard service restarts successfully |

The initial failure included:

    Failed to connect to a Wayland server:
    No such file or directory

    WAYLAND_DISPLAY is unset

The clipboard service was being launched before
the graphical environment it depended on was ready.

### Proposed correction

Associate the service with KDE's Wayland workspace
startup target rather than the general user target.

The proposed configuration change still requires
verification following a reboot.

## 12. Outstanding observations

Occasional warnings remain:

    New advertised mime type:
    got event for unknown offer

Their exact cause has not yet been established.

They have not caused failures or excessive logging
during testing and will be monitored.

## 13. Long-term maintenance

The locally compiled executable is a temporary
compatibility solution.

Once Fedora provides a compatible wl-clip-persist
package, the distribution-managed version should
be tested again.

If successful, the local executable and its PATH
override can be removed.

The locally compiled wl-clipboard 2.3.0 installation
is not required by the current solution and can
also be cleaned up.

## References

- https://github.com/bugaevc/wl-clipboard
- https://github.com/Linus789/wl-clip-persist
- https://github.com/caelestia-kde/caelestia