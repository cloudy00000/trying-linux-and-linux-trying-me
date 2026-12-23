#!/usr/bin/env bash

# Ctrl+Crisis - Caelestia clipboard compatibility fix
# System: Fedora 44 / KDE Plasma / Wayland
# Run as a normal user, not with sudo.

set -euo pipefail

version=0.5.0
commit=e26fde01c13922e3a65049dafb7d5adfbc52626e
unit=cliphist.service

prefix="$HOME/.local/opt/wl-clip-persist-$version"
dropin="$HOME/.config/systemd/user/$unit.d/90-local-persist.conf"

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

# 1. Check prerequisites

[[ $EUID -ne 0 ]] || fail 'Do not run with sudo.'
[[ -n ${WAYLAND_DISPLAY:-} ]] || fail 'Run inside your Wayland session.'

for cmd in git cargo rustc cc /usr/bin/wl-paste /usr/bin/cliphist; do
    command -v "$cmd" >/dev/null 2>&1 ||
        fail "Missing dependency: $cmd"
done

[[ -f "$HOME/.config/systemd/user/$unit" ]] ||
    fail 'Caelestia clipboard service not found.'

[[ -x "$HOME/.local/bin/caelestia-cliphist" ]] ||
    fail 'Caelestia clipboard helper not found.'

systemctl --user is-active --quiet graphical-session.target ||
    fail 'Graphical session is not ready.'

# Create a temporary build directory and clean it up on exit.

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

# 2. Prepare the service override

cat > "$work/override.conf" <<'CONF'
[Unit]
StartLimitIntervalSec=60s
StartLimitBurst=3

[Service]
Environment="PATH=%h/.local/opt/wl-clip-persist-0.5.0/bin:/usr/bin"
RestartSec=5s
CONF

# Do not overwrite a different existing configuration.

if [[ -e "$dropin" || -L "$dropin" ]]; then
    cmp -s "$work/override.conf" "$dropin" ||
        fail "Different existing override: $dropin"
fi

# 3. Download and compile the tested upstream release

git clone --depth 1 --branch "v$version" \
    https://github.com/Linus789/wl-clip-persist.git \
    "$work/source"

[[ $(git -C "$work/source" rev-parse HEAD) == "$commit" ]] ||
    fail 'Unexpected source revision.'

(
    cd "$work/source"
    cargo build --release --locked --jobs 4
)

# 4. Install locally without modifying Fedora packages

install -Dm755 \
    "$work/source/target/release/wl-clip-persist" \
    "$prefix/bin/wl-clip-persist"

"$prefix/bin/wl-clip-persist" --version

if [[ ! -e "$dropin" ]]; then
    install -Dm644 "$work/override.conf" "$dropin"
fi

# 5. Reload and start the repaired clipboard service

systemctl --user daemon-reload

if systemctl --user is-failed --quiet "$unit"; then
    systemctl --user reset-failed "$unit"
fi

systemctl --user restart "$unit"

sleep 15

# 6. Verify service status

systemctl --user show "$unit" \
    -p ActiveState \
    -p SubState \
    -p NRestarts \
    -p MemoryCurrent

systemctl --user is-active --quiet "$unit" ||
    fail 'Clipboard service is not running.'

echo 'Test text and image copying, persistence, and history (Super+V).'
echo 'Automatic startup configuration was not changed.'

#A few useful Bash concepts used here

#set -euo pipefail	
#Makes the script more likely to stop on errors rather than silently continue.

#mktemp -d	
#Creates an isolated temporary directory for compilation.

#trap ... EXIT	
#Cleans up the temporary directory when the script exits.

#fail()
#A reusable function for reporting errors and stopping execution.

#cmp -s	
#Checks whether two files are identical without printing differences.

#git rev-parse HEAD	
#Verifies that we downloaded the exact source revision tested on Orfeas.