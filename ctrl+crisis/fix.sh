#!/usr/bin/env bash

# Ctrl+Crisis
# Fedora 44 / KDE Plasma / Caelestia
# December 2026
#
# Record of the clipboard compatibility repair.
# Commands are intended to be reviewed and run individually.

# 1. Stop the failing clipboard service.

systemctl --user disable --now cliphist.service

# 2. Install the development tools.
# Meson and Wayland protocol headers were installed during
# the first investigation, but were not needed for the final fix.

sudo dnf install meson wayland-protocols-devel rust cargo

# 3. Download wl-clip-persist 0.5.0.

mkdir -p ~/src
cd ~/src

git clone --depth 1 --branch v0.5.0 \
    https://github.com/Linus789/wl-clip-persist.git \
    wl-clip-persist-0.5.0

cd wl-clip-persist-0.5.0

# 4. Compile and verify the version.

cargo build --release --locked --jobs 4

./target/release/wl-clip-persist --version

# 5. Test compatibility with KDE.
# Expected exit code: 124 (timeout).

timeout --kill-after=2s 15s \
    ./target/release/wl-clip-persist --clipboard regular

echo "Exit code: $?"

# 6. Install the executable locally.

install -Dm755 target/release/wl-clip-persist \
    ~/.local/opt/wl-clip-persist-0.5.0/bin/wl-clip-persist

# 7. Create the systemd service override.

mkdir -p ~/.config/systemd/user/cliphist.service.d

vim ~/.config/systemd/user/cliphist.service.d/90-local-persist.conf

# Contents of the configuration file:
#
# [Unit]
# StartLimitIntervalSec=60s
# StartLimitBurst=3
#
# [Service]
# Environment="PATH=%h/.local/opt/wl-clip-persist-0.5.0/bin:/usr/bin"
# RestartSec=5s

# 8. Reload and start the clipboard service.

systemctl --user daemon-reload
systemctl --user start cliphist.service

sleep 15

# 9. Verify the service.

systemctl --user status cliphist.service --no-pager

systemctl --user show cliphist.service \
    -p ActiveState -p SubState -p NRestarts -p MemoryCurrent

journalctl --user -u cliphist.service -b -n 30 --no-pager

# 10. Enable automatic startup.

systemctl --user enable cliphist.service

# Boot-time startup ordering correction pending verification.