# media-01 bootstrap

The flake currently uses `lucass-MacBook-Pro` for this Intel Mac. Keep that
name until the host is migrated, including the existing nixbld GID 30000.
The flake imports the matching host file when Git includes it.

## Remote access policy

Set up PIA and private Tailscale Serve from the local console before relying
on remote administration. The macOS firewall blocks nonessential inbound
connections, including LAN sharing. Stealth mode is enabled. Remote Login
can still show a wildcard listener because launchd owns the socket.
OpenSSH accepts only loopback sources, including the local Serve proxy.
Local processes can still connect. Never enable Funnel, router forwarding
or DMZ for this host. Tailscale port mapping is disabled.

On the Mac,
verify Remote Login includes lucas and print the host fingerprint with
`ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub`. Compare that fingerprint
on the administration computer before accepting the connection.

Keep authorized keys outside this public repository. On a new Mac, install
the administrator's public key in `~/.ssh/authorized_keys` with mode 0600.
The existing standalone installation uses the root-managed file
`/etc/ssh/nix_authorized_keys.d/lucas`. Back it up separately and verify
access before closing a local session. Review both locations when revoking
access. Set `MEDIA_DNS` to the DNS name shown by Serve
and test from a second authorized tailnet device.

```sh
ssh -o BatchMode=yes -o PreferredAuthentications=publickey "lucas@$MEDIA_DNS" 'id -un; uptime'
```

Keep a local console available during setup. FileVault remains enabled.
Plan for local disk unlock after a cold boot.

## Planned restarts with FileVault

For a planned restart, connect AC power, save open work and pause library
writes. Keep someone at the console for the first test. From an interactive
terminal on the Mac or an authorized SSH session with a TTY, run the
following from this checkout.

```sh
just media-restart
```

Confirm the immediate restart and authenticate at the native sudo and
FileVault prompts. Never put a password or recovery key in the command,
a script or the flake. The recipe can run directly from the checkout.
Applying a Nix generation never invokes it.

Apple's `fdesetup authrestart` temporarily retains an unlock key, reducing
physical protection until the next successful unlock. It authorizes one
restart. The Mac may remain at the login window while system services run.
A cold boot, power loss, ordinary restart or failed authenticated restart
can still require local disk unlock. Keep FileVault enabled.

Before signing in graphically, reconnect over SSH and check `uptime`,
`fdesetup status`, `media-tailscale serve status`, `nfsd status` and
`rpcinfo -p localhost`. Verify PIA and Jellyfin using the checks below.
If SSH stays unavailable, inspect the console for a FileVault prompt and
check PIA before Tailscale. If the recipe refuses to run, plan a supervised
restart with local unlock.

## Monitoring before desktop login

The node exporter and sensor collector are system LaunchDaemons running as
the configured user. The exporter listens on loopback. Tailscale Serve
provides private access. After switching, verify the old user agents are
absent from `~/Library/LaunchAgents` before signing in graphically.

After a planned restart, use SSH while the Mac is at the login screen.

```sh
launchctl print system/local.media-server.exporter
launchctl print system/local.media-server.sensors
curl -fsS http://127.0.0.1:9100/metrics | grep -E '^(node_exporter_build_info|homelab_smc_)'
```

The exporter should be running. The sensor job runs every 30 seconds and
can be idle between samples. Check that the sample timestamp advances and
that Prometheus reports the host up.

## Power and recovery

Check `pmset -g custom`. AC sleep should be 0 and battery sleep 1.
Display sleep should remain 10 minutes on AC and 2 on battery.
With the lid open and AC connected, leave the Mac idle for 12 minutes
without an SSH session. Then repeat the login test.

Check lid behavior with `ioreg -r -c IOPMrootDomain | grep AppleClamshell`.
Keep the lid open unless the AC guard is running and SleepDisabled is Yes.
Test lid closure only with someone present to reopen it. Check new SSH
connections from a second host after 2 and 12 minutes. Repeat after reboot
and FileVault unlock with the intended display and power setup.

To restore the previous AC sleep timer, remove the pmset line from
`modules/darwin/media-server/power.nix` and run `sudo /usr/bin/pmset -c sleep 1`. Removing
the activation line alone leaves the saved setting in effect.

## Closed-lid service

The Intel host enables `mediaServer.power.closedLid`. The initial deployment
installed just the Nix-generated plist, outside a full system activation.
After a reboot, check `sudo launchctl print system/local.media-server.lid`
and `ioreg -r -c IOPMrootDomain | grep SleepDisabled`. Expect Yes on AC
and No on battery within a few seconds. Verify before packing the Mac.

### Rollback

Remove the option from the host file. For the standalone installation,
unload and move the job before resetting sleep. For a generation managed
by nix-darwin, switch to the updated configuration instead, then reset sleep.

```sh
sudo launchctl bootout system/local.media-server.lid
sudo mv -n /Library/LaunchDaemons/local.media-server.lid.plist /var/root/
sudo pmset -a disablesleep 0
ioreg -r -c IOPMrootDomain | grep SleepDisabled
```

## Closed-lid trial

Run only when the persistent service is unloaded.

The AC idle timer alone does not prevent lid sleep. The experimental
`mediaServer.power.closedLid` option defaults to false. It uses the
undocumented global `pmset disablesleep` switch. The guard checks the power
source every three seconds. Battery or an unreadable power source restores
normal sleep. A crash or forced termination can leave the override set.
Keep the laptop on a ventilated surface and verify normal sleep before moving it.

For a supervised trial, confirm AC power and `SleepDisabled = No` first.
Run from the repository root. The guard accepts a timeout in seconds.
Schedule a second reset independently of the guard.

```sh
sudo /bin/bash -c '
  ( /bin/sleep 96; /usr/bin/pmset -a disablesleep 0 ) &
  watchdog=$!
  /bin/bash modules/darwin/media-server/lid-guard.sh 90
  result=$?
  wait "$watchdog"
  exit "$result"
'
```

After seeing `SleepDisabled = Yes`, close the lid for 30 seconds. From
another tailnet device test a new SSH connection. Reopen before timeout.
Check for continuous timestamps three seconds apart with
`AppleClamshellState = Yes`. Unplug AC with the lid open. The trial should
exit and `ioreg -r -c IOPMrootDomain | grep SleepDisabled` should show No.
Wait for the independent reset before another trial.

## Native Jellyfin

The Intel host enables `mediaServer.jellyfin.enable`. The module downloads
the official Intel archives for Jellyfin 12.4 and jellyfin-ffmpeg 8.1.3-2
using SHA-256 pins measured on the initial downloads. These hashes detect
changes on future builds. Independent publisher signatures were not verified.

The launch daemon runs as the non-login account `_jellyfin` (UID and GID 449).
Check those IDs are free on a replacement Mac before activation. Boot requires
FileVault unlock. launchd starts the service, including after an unexpected exit.
Allow a few minutes for database initialization on the first start.

### Setup and verification

The initial network configuration binds IPv4 loopback only. Remote access,
UPnP and discovery are disabled. Use http://127.0.0.1:8096/web/ locally.
From another computer with SSH access, run the following and browse to
http://127.0.0.1:18096/web/ on that computer. Use the Serve DNS name.

```sh
ssh -N -L 127.0.0.1:18096:127.0.0.1:8096 "lucas@$MEDIA_DNS"
```

Create a unique administrator password in the wizard. Leave remote access
and automatic port mapping off. Add media under `/Users/Shared/Media`.
Grant the _jellyfin group read and directory traversal access to imports.
This is an internal SSD directory. No external disk is mounted or formatted.

### Permanent library over NFS

`mediaServer.jellyfin.nfsClients` declares the two Talos client addresses.
nix-darwin manages `/etc/exports` and creates the dedicated Movies and TV
directories under `/Users/Shared/Media/Library`. The native Apple NFS service
uses this file and maps incoming requests to the unprivileged Jellyfin
account. Add these local folders as Movies and TV libraries in Jellyfin
and enable real-time monitoring and periodic library scans.

Before activation, verify the fixed LAN addresses and review any existing
`/etc/exports` configuration so other exports are preserved. Build the
Intel generation using the locked inputs, then switch on media-01 after
review. Check `sudo /sbin/nfsd checkexports`, `/sbin/nfsd status`, and
`/usr/sbin/showmount -e 127.0.0.1`. Verify an NFSv3 TCP mount and mapped
read/write access from both Talos nodes before enabling automatic imports.
If the existing firewall blocks NFS, verify a LAN-only firewall change
separately before proceeding.

The first firewall stage keeps Block All enabled. NFS clients will still
be blocked. Activation writes regular boot files for PF and NFS, preserving
their original versions with the suffix `.before-media`. It does not reload
the live PF rules. Avoid reloading the main ruleset while PIA is running.
The upgrade from the previous Nix rules also saves `/etc/pf.conf.before-anchor`.
After a planned reboot and again after a supervised PIA reconnect, run

```sh
sudo /sbin/pfctl -s rules
sudo /sbin/pfctl -a local.media-nfs -s rules
sudo /sbin/pfctl -t media_nodes -T show
rpcinfo -p localhost
```

Verify the quick media anchor precedes the Apple and PIA filter anchors,
the NFS and additional inbound deny rules are present, and the table contains exactly the
two Talos addresses. Verify PIA, Tailscale Serve and the fixed RPC ports.
Keep Block All enabled until these checks pass and unrelated listeners
are protected. To undo only the anchor migration, restore the verified
`pf.conf.before-anchor` from the console before reverting the generation
and rebooting. Keep the original `.before-media` backups.

The inbound guard blocks new TCP connections outside the NFS ports on
non-loopback interfaces. It also blocks low UDP service ports except
DHCP client ports and blocks mDNS. The NFS-specific rules continue to
restrict NFS to the two Talos addresses. Quota RPC is disabled because
the import workflow does not query NFS quotas. Keep Block All enabled
during this rollout. After startup and PIA reconnect, check Tailscale SSH
and Jellyfin and confirm quota RPC is absent from `rpcinfo -p localhost`.
Before relaxing Block All, verify the live guards and review the remaining
application allowances. To revert this stage, restore both verified
`.before-inbound-guard` files at the console, switch to the previous
generation, and reboot.

For rollback, stop the Kubernetes importers. From the console, verify and
restore the original backups for each changed file (`/etc/pf.conf` and
`/etc/nfs.conf`). A generation switch alone leaves these files in place.
Switch to the previous
nix-darwin generation and stop the Apple NFS service if it has no remaining
exports. Reboot and verify the expected rules and exports. Preserve the library directories
and files. The download client can continue using its independent staging
volume while media-01 is unavailable.

### Verify private access

Existing configuration is preserved during upgrades. Confirm in Dashboard →
Networking that only 127.0.0.1 is bound. Remove any additional bindings
and restart Jellyfin. Keep discovery and automatic port mapping disabled.
On the server, check the firewall, private forwards and local health.

```sh
/usr/libexec/ApplicationFirewall/socketfilterfw --getblockall
./scripts/media-tailscale funnel status
netstat -an -p tcp | grep '8096 .*LISTEN'
sudo launchctl print system/local.media-server.jellyfin
curl -fsS http://127.0.0.1:8096/health
curl -fsS http://127.0.0.1:8096/System/Info/Public
```

The initial encoding settings request VideoToolbox for H.264 and HEVC
decoding and hardware encoding. Confirm with playback of a known H.264
source, force a lower bitrate and resolution, and inspect the dashboard
and FFmpeg logs for videotoolbox decoding and h264_videotoolbox encoding.
Direct play does not exercise the encoder. Check thermal behavior with
the lid closed separately before relying on sustained capacity.

### Rebuild and recovery

The initial deployment installed only the generated plist and used
`/nix/var/nix/gcroots/media-server-jellyfin` to retain the package.
The rest of the working tree was not activated. For a full restore use
the matching Git revision, including the Intel flake inputs and lock file.
Review all host changes before switching. From the repository root run

```sh
nix build --no-write-lock-file --no-link .#darwinConfigurations.lucass-MacBook-Pro.config.mediaServer.jellyfin.package
sudo darwin-rebuild switch --flake .#lucass-MacBook-Pro
```

The XML templates only seed missing configuration files. The database,
credentials, library definitions and dashboard changes live outside Git.
Before upgrades, stop the daemon and back up both `data` and `config`
from `/var/lib/jellyfin` together to encrypted storage. Back up media
separately. Logs and cache are disposable. Keep credentials out of Git.

```sh
sudo launchctl bootout system/local.media-server.jellyfin
# Back up or restore data and config here while the server is stopped.
sudo launchctl bootstrap system /Library/LaunchDaemons/local.media-server.jellyfin.plist
```

For rollback, restore the matching package revision and pre-upgrade data
and config together. Preserve ownership by _jellyfin and private permissions.
Do not open a migrated database with older binaries. Verify the HTTP health
endpoint and library access after restarting. Keep the standalone GC root
until the active nix-darwin generation retains the package.

### Repeatable VideoToolbox check

Run `./scripts/jellyfin-videotoolbox.sh` from the repo. For CPU, GPU
and pressure readings, run `sudo powermetrics -s smc,thermal -i 5000 -n 18`
in a second terminal during the test. It generates 90 seconds of H.264
at 1080p30 and decodes, scales and re-encodes to 720p30 as _jellyfin.
The source generator uses a second hardware encoder. This checks FFmpeg
independently of client playback. Expect 2,700 frames and zero drops.

## PIA on the Mac

PIA covers host-originated internet traffic. No other LAN client
uses this Mac as a gateway. Subnet and exit-node routes remain disabled.

Install the signed Private Internet Access macOS client (tested with
3.7.2) and sign in locally. Keep account files and tokens out of Git and
the Nix store. Enable Advanced Kill Switch, LAN traffic and IPv6 blocking.
Use PIA DNS, disable split tunneling and port forwarding, and clear bypass
subnets. Choose a region in PIA. Verify PIA locally before starting Tailscale.
Use the built-in client for changes to privacy settings.

The Intel host imports `modules/darwin/networking/pia.nix`. With
`mediaServer.networking.pia.enable = true`, launchd runs
`local.media-server.pia` as lucas at boot. It checks PIA preference keys
for the tested client version, enables background operation, and requests
a connection if disconnected. It exits on success. PIA handles reconnects
and firewalling. A failed startup retries after at least 60 seconds. If
the settings schema changes, review the script and the client's privacy
settings. The script does not enforce a firewall itself and does not
guarantee protection before the vendor daemon starts.

After FileVault unlock check the following from the console.

```sh
launchctl print system/com.privateinternetaccess.vpn.daemon
launchctl print system/local.media-server.pia
piactl get connectionstate
route -n get 1.1.1.1 | grep interface
ipconfig getifaddr en10
scutil --dns | grep nameserver
sudo pfctl -a com.privateinternetaccess.vpn/100.blockAll -sr
sudo pfctl -a com.privateinternetaccess.vpn/250.blockIPv6 -sr
curl --noproxy '*' -fsS "http://127.0.0.1:8096/health"
```

Expect the vendor daemon running, the boot job exited with status 0,
Connected, an internet route through utun, an Ethernet LAN route and
active outbound and IPv6 block rules. Verify the resolver routes through
the VPN as well. If the vendor job is missing, check the installed app
signature and use the PIA installer to repair it. A loaded job can be
retried with `sudo launchctl kickstart system/local.media-server.pia`.
For manual recovery use `piactl background enable` and `piactl connect`.
A deliberate disconnect with Advanced Kill Switch enabled blocks internet
access including remote tools. Keep local access during testing.

To retire the boot job, disable the host option, remove the standalone
job with `sudo launchctl bootout system/local.media-server.pia` and move
its plist out of /Library/LaunchDaemons before switching. This leaves
PIA's privacy settings intact. Do not disable the kill switch as part of
an unattended recovery.

## Private Tailscale access

The Intel host enables `mediaServer.networking.tailscale.enable`. The
locked Nix package supplies the open-source daemon and CLI. The launchd
job `local.media-server.tailscale` runs as lucas after PIA reports Connected.
It uses userspace networking to avoid competing with PIA for macOS routes.
This is an application endpoint. It does not install a system-wide Tailscale
interface, accept tailnet DNS or routes, advertise LAN routes, or act as an exit node. Explicit Serve rules forward only Jellyfin HTTPS
and macOS SSH. PIA remains responsible for internet traffic.

Run the following from the repository as lucas. The standalone install uses
`/nix/var/nix/gcroots/media-server-tailscale` and the generated plist in
`/Library/LaunchDaemons`. After a full nix-darwin switch, the wrapper uses
`media-tailscale` from the active system. Keep the standalone root until
the switched generation references the daemon. Do not run a second client.

```sh
piactl get connectionstate
launchctl print system/local.media-server.tailscale
./scripts/media-tailscale status
./scripts/media-tailscale serve status
```

If restoring onto a fresh Mac, enroll the node interactively. Keep the
private state and socket directory `~/.local/share/tailscale` out of Git
and do not copy a live identity between hosts. Remove stale devices in
the tailnet admin console when replacing a server.

```sh
./scripts/media-tailscale up --hostname=media-01 --accept-dns=false --accept-routes=false
```

After enrollment, confirm the device belongs to the intended tailnet and
check its access rules before sharing. Serve is private to permitted
tailnet devices. Never enable Funnel for this setup. Check the service
from another connected device, including playback, before relying on it.

### Jellyfin Serve

Check that the existing Serve configuration is empty or already points to
Jellyfin. With HTTPS enabled on the tailnet, publish the loopback listener
and use the exact HTTPS URL reported by the second command.

```sh
./scripts/media-tailscale serve --bg --https=443 http://127.0.0.1:8096
./scripts/media-tailscale serve status
```

If Tailscale requires a tailnet administrator to enable HTTPS, review that
request in the admin console. Public certificate transparency logs can
include the issued DNS name. The service itself stays private. Do not use
a public forwarding rule. Append `/health` to the Serve URL to check it
from a second device. The expected body is `Healthy`. Serve's background
configuration is stored in private daemon state across restarts.

To withdraw this listener, run
`./scripts/media-tailscale serve --https=443 off`. To disconnect the
node, run `./scripts/media-tailscale down`. For standalone removal,
unload the job with `sudo launchctl bootout system/local.media-server.tailscale`
and move its plist outside /Library/LaunchDaemons. Disable the host option
before the next switch. Preserve PIA and the Jellyfin daemon.

### PIA coexistence on the USB Ethernet adapter

The tested service is `USB 10/100/1000 LAN 3` on en10, using IPv4 DHCP.
Automatic global IPv6 caused repeated Seattle relay TLS failures while
PIA blocked IPv6. Keep the PIA block. The daemon uses the macOS
route-aware binding setting `TS_BIND_TO_INTERFACE_BY_ROUTE=true`.
For this adapter the one-time macOS setting below cleared the warning.
It persists separately from the Nix module. Check the service name
after a reinstall or hardware change.

```sh
networksetup -listnetworkserviceorder
sudo networksetup -setv6linklocal 'USB 10/100/1000 LAN 3'
./scripts/media-tailscale status
./scripts/media-tailscale debug derp sea
./scripts/media-tailscale serve status
```

Expect IPv6 probes to fail with link-local only. Confirm IPv4 relay
access and check PIA and Jellyfin again. UDP probes may fail, so test
streaming throughput from another tailnet client. To restore the original
adapter setting, use `sudo networksetup -setv6automatic 'USB 10/100/1000 LAN 3'`.
This can reintroduce the relay problem. The Mac is using userspace mode,
so use a second device on the tailnet for the end-to-end HTTPS check.

### macOS SSH through Tailscale

The private TCP forward uses the same macOS Remote Login accounts and
host keys as local SSH. Tailscale's built-in SSH server stays disabled.
On a newly enrolled replacement server, verify the local host fingerprint
and confirm port 22 is free in Serve before restoring this rule as lucas.

```sh
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
./scripts/media-tailscale serve status
./scripts/media-tailscale serve --bg --tcp=22 tcp://127.0.0.1:22
./scripts/media-tailscale serve status
```

From an authorized tailnet device, use the actual DNS name shown by Serve.
Set `MEDIA_DNS` to that name and run `ssh "lucas@$MEDIA_DNS"`. Compare
the displayed host fingerprint with the one on the Mac before accepting.
Install only public keys from trusted administration devices. Keep private
keys on those devices. Verify key login before changing password access.

Limit TCP 22 in the tailnet network access policy to the intended
administrators. Check for broader grants that might also allow TCP 22.
The forwarding proxy connects to loopback, so macOS SSH sees the proxy
as the source. Use tailnet rules to restrict device access.

Remove only the SSH forward with `./scripts/media-tailscale serve --tcp=22 off`.
This leaves HTTPS active. Restore SSH from the local console. The rule persists in Tailscale
state across restarts. It must be recreated if the node state is lost.
FileVault unlock after cold boot still requires local access.
