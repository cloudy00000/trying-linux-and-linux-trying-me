# I Swear I Study Here

**Date:** December 8–10, 2026  
**System:** Fedora 44 / KDE Plasma  
**Status:** Resolved

## 1. Problem description

While working on a university bioinformatics project,
I encountered an issue connecting to the University
of Bologna's VPN from Orfeas.

The VPN is required to access university computing
resources, including the virtual machine used for
our bioinformatics coursework.

The connection had previously worked on Fedora,
and I could still connect successfully from Windows.

This suggested that the problem was specific to
the Linux VPN configuration rather than a general
university VPN outage or invalid credentials.

## 2. Understanding the connection

Accessing the university VM involves several
independent components.

```text
Orfeas
   |
NetworkManager
   |
OpenVPN
   |
University VPN
   |
University network
   |
SSH connection to VM
```

| Component | Purpose |
|-----------|---------|
| NetworkManager | Manages network connections and VPN profiles |
| OpenVPN | Establishes the encrypted VPN connection |
| NetworkManager OpenVPN plugin | Translates the saved VPN profile into OpenVPN parameters |
| SELinux | Enforces system security policies and access controls |
| SSH | Provides remote access to the university VM |

The failure occurred before the SSH connection
could be established.

Therefore, the VM itself was not the main suspect.

## 3. Initial diagnostics

I examined recent system logs related to OpenVPN,
NetworkManager and SELinux.

```bash
sudo journalctl -b --since "10 minutes ago" --no-pager \
    | grep -Ei 'openvpn|vpn-connection|avc.*denied|vpn plugin' \
    | tail -60
```

The initial investigation revealed an SELinux
Access Vector Cache (AVC) denial.

This indicated that a security policy was preventing
an operation required by the VPN connection.

The investigation focused on the certificate files
used by the NetworkManager OpenVPN profile.

## 4. Understanding the certificates

OpenVPN can use certificates and private keys
to authenticate the client and server.

These files are not ordinary application preferences.
They are part of the authentication mechanism and
must be accessible to the relevant VPN process while
remaining protected from unauthorized users.

The certificate files were originally located under:

    /root/.local/share/networkmanagement/certificates/nm-openvpn/

I decided to relocate the files needed by the profile
to a dedicated OpenVPN configuration directory:

    /etc/openvpn/client/unibo/

The objective was to correct file accessibility,
ownership and SELinux labelling without disabling
SELinux.

## 5. Correcting certificate access

I created a dedicated directory and copied
the existing certificate files.

```bash
OLD="/root/.local/share/networkmanagement/certificates/nm-openvpn"
NEW="/etc/openvpn/client/unibo"

sudo mkdir -p "$NEW"

sudo cp -n "$OLD/"* "$NEW/" 2>/dev/null || true
```

The `-n` option prevents existing files from being
overwritten.

Note: this is the historical command used during
the investigation. Accessing a wildcard inside
/root from an unprivileged shell can fail before
sudo is invoked, so the resulting files should
always be checked.

I then corrected ownership and file permissions:

```bash
sudo chown -R root:root "$NEW"

sudo find "$NEW" -type f -exec chmod 600 {} +
```

Permission mode 600 grants the file owner read
and write access while preventing access by other
users.

Finally, I restored the expected SELinux file contexts:

```bash
sudo restorecon -RF "$NEW"
```

These operations address different mechanisms:

| Command | Purpose |
|---------|---------|
| chown | Corrects file ownership |
| chmod | Controls traditional Linux file permissions |
| restorecon | Restores SELinux security labels |

Correct traditional Unix permissions do not necessarily
mean that SELinux will permit access to a file.

The VPN profile also needed to reference the new
certificate locations.

## 6. Updating the NetworkManager profile

I initially attempted to update the certificate
paths by retrieving the entire VPN configuration
dictionary and replacing the old path.

```bash
VPN="<VPN_PROFILE_NAME>"

DATA="$(nmcli -g vpn.data connection show "$VPN")"

nmcli connection modify "$VPN" \
    vpn.data "${DATA//$OLD/$NEW}"
```

The `vpn.data` property contains configuration
parameters specific to the VPN plugin.

The Bash expression `${DATA//$OLD/$NEW}` replaces
occurrences of the old directory path with the
new directory path.

This appeared to provide a convenient way to
update multiple certificate references at once.

Following the initial repair on December 8,
the VPN connection worked again.

However, this did not prove to be a permanent
solution.

## 7. The problem returns

On December 10, the VPN connection failed again.

NetworkManager reported an unspecified activation
failure.

I repeated the diagnostic procedure:

```bash
nmcli --ask connection up "$VPN"

sudo journalctl -b --since "10 minutes ago" --no-pager \
    | grep -Ei 'openvpn|vpn-connection|avc.*denied|vpn plugin' \
    | tail -60
```

This time, the relevant error was different.

```text
Unsupported cipher in --data-ciphers: AES-128-GCM\\

Options error: --data-ciphers list contains
unsupported ciphers or is too long.
```

The failure was no longer simply associated
with certificate access.

OpenVPN was receiving an invalid cipher name
containing unexpected backslashes.

## 8. Understanding the cipher configuration

A cipher is an algorithm used to encrypt data
transmitted through the VPN.

The OpenVPN `data-ciphers` option specifies the
ciphers available for negotiation when establishing
the encrypted data channel.

My profile was intended to contain:

```text
AES-128-GCM:AES-128-CBC
```

The colon separates the two cipher names.

However, extra escaping characters had appeared
in the configuration consumed by OpenVPN.

These characters caused OpenVPN to interpret
the cipher name incorrectly.

The earlier approach of retrieving the entire
VPN dictionary from nmcli, modifying it as text
and writing it back was a likely contributor
to the escaping problem.

Values displayed by a command-line utility may
contain escaping intended for presentation or
parsing. They cannot always be safely written
back in the same form.

## 9. Correcting the cipher value

Rather than rewriting the entire VPN configuration,
I modified only the affected dictionary entry.

```bash
sudo nmcli connection modify "$VPN" \
    +vpn.data "data-ciphers=AES-128-GCM:AES-128-CBC"
```

The intention was to preserve the other VPN settings
while correcting the malformed cipher list.

After this correction, another error became apparent.

```text
Options error: --nobind doesn't make sense
unless used with --remote
```

OpenVPN was now reporting that it had not received
a valid remote server configuration.

## 10. Investigating the remote server configuration

I inspected selected VPN parameters:

```bash
nmcli -g vpn.data connection show "$VPN" \
    | tr ',' '\n' \
    | grep -Ei 'remote|port|proto|connection-type|cipher|cert|key'
```

The output revealed excessive escaping in both the
cipher and remote endpoint representations.

The intended remote configuration consisted of:

```text
SERVER_ADDRESS:PORT:PROTOCOL
```

For this connection, the protocol was UDP.

The unexpected escaping prevented OpenVPN from
correctly processing the remote server parameter.

The `--nobind` option allows OpenVPN to establish
a client connection without binding to a fixed
local port.

Without a valid remote endpoint, there was no
valid connection destination.

## 11. Correcting the remote endpoint

I modified the remote dictionary entry directly,
using the original server configuration supplied
by the university.

```bash
sudo nmcli connection modify "$VPN" \
    +vpn.data 'remote=SERVER_ADDRESS:PORT:udp'
```

The server address and port have intentionally
been redacted from this public journal.

I then attempted to connect again:

```bash
nmcli connection up "$VPN"
```

The VPN connected successfully.

## 12. Verification

The final result was a functioning University
of Bologna VPN connection.

I subsequently resumed working with the university
VM and transferred project files between the VM
and Orfeas.

The identified problems were:

| Problem | Solution |
|---------|----------|
| Certificate accessibility | Relocated certificate files |
| File ownership | Set ownership to root:root |
| File permissions | Applied restrictive permissions |
| SELinux file contexts | Restored the expected labels |
| Malformed cipher configuration | Corrected the specific dictionary entry |
| Malformed remote endpoint | Corrected the specific dictionary entry |
| VPN connection failure | Resolved |
| Access to university resources | Restored |

No additional software installation was required
for the confirmed repair.

## 13. Lessons learned

### Read the actual service logs

NetworkManager's generic activation failure was
not sufficient to identify the problem.

The OpenVPN logs provided more specific information
about which configuration parameter was invalid.

### Security mechanisms should not be disabled
to solve configuration problems

SELinux was identifying an access problem.

Disabling it would have removed a security mechanism
rather than corrected the underlying configuration.

### Never blindly rewrite serialized configuration

Reusing the complete text output of `nmcli` as
configuration input introduced a risk of duplicated
escaping characters.

Where possible, modifying individual configuration
entries is preferable to reconstructing the entire
VPN dictionary through text substitution.

### Multiple errors can exist simultaneously

Correcting certificate accessibility did not
guarantee that the remaining VPN configuration
was valid.

Each subsequent failure exposed a separate problem.

### A successful connection from another operating
system is useful diagnostic evidence

The fact that Windows could still connect helped
narrow the investigation to the local Fedora
configuration.

## 14. Outstanding considerations

The exact event that caused the original VPN
failure has not been established.

The configuration worked previously, and I had
not intentionally modified it before the initial
failure.

The later escaping errors may have been introduced
during the repair process itself.

The successful connection confirms that correcting
the affected parameters resolved the observed
failure, but it does not establish why the original
problem appeared.

## References

- https://networkmanager.dev/docs/api/latest/nm-settings-nmcli.html
- https://openvpn.net/community-docs/
- https://docs.fedoraproject.org/en-US/quick-docs/selinux/