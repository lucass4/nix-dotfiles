{ config, lib, ... }:
let
  clients = config.mediaServer.jellyfin.nfsClients;
in
{
  # Only imported on media-01. Apple loads pf.conf at boot. Never reload
  # the main ruleset during activation, since PIA adds its own live anchor.
  config = lib.mkIf (clients != [ ]) {
    environment.etc."media-server/nfs.conf" = {
      text = ''
        nfs.server.port=2049
        nfs.server.mount.port=32765
        nfs.lockd.port=32766
        nfs.statd.port=32767
        nfs.lockd.send_using_tcp=1
        nfs.statd.send_using_tcp=1
        nfs.server.udp=0
        nfs.server.mount.require_resv_port=1
      '';
    };
    environment.etc."media-server/pf.conf" = {
      text = ''
        library = "192.168.18.37"
        rpc_ports = "{ 111 2049 32765:32767 }"
        table <media_nodes> const { ${lib.concatStringsSep " " clients} }
        scrub-anchor "com.apple/*"
        nat-anchor "com.apple/*"
        rdr-anchor "com.apple/*"
        dummynet-anchor "com.apple/*"

        # Deny only. Matching Talos TCP requests still traverse Apple and PIA.
        block drop in quick on ! lo0 proto udp to any port $rpc_ports
        block drop in quick on ! lo0 inet6 proto tcp to any port $rpc_ports
        block drop in quick on ! lo0 inet proto tcp to ! $library port $rpc_ports
        block drop in quick on ! en10 inet proto tcp to $library port $rpc_ports
        block drop in quick on en10 inet proto tcp from ! <media_nodes> to $library port $rpc_ports

        anchor "com.apple/*"
        load anchor "com.apple" from "/etc/pf.anchors/com.apple"
      '';
    };
    # Apple can start PF before the separate Nix volume is mounted.
    # Keep regular boot files and only adopt the observed stock versions.
    system.activationScripts.checks.text = lib.mkAfter ''
      checkMediaFile() {
        local file="/etc/$1" expected="$2" digest
        if [[ ! -f "$file" || -L "$file" ]]; then
          echo "Expected a regular file at $file" >&2
          exit 1
        fi
        if /usr/bin/cmp -s "$file" "$systemConfig/etc/media-server/$1"; then
          return
        fi
        digest=$(/usr/bin/shasum -a 256 "$file")
        if [[ "$digest" != "$expected  $file" || -e "$file.before-media" || -L "$file.before-media" ]]; then
          echo "Review $file and its backup before activation" >&2
          exit 1
        fi
      }
      checkMediaFile pf.conf 6fb5b260918922ca5ca4dfb296967d8edb9c12f2c043f26b64590758441d682d
      checkMediaFile nfs.conf 933a32202a6ca9d47c1a0af25f8577369b0134ce749002de1228f2b23a909142
      /sbin/pfctl -nf "$systemConfig/etc/media-server/pf.conf" || exit 1
    '';
    system.activationScripts.etc.text = lib.mkAfter ''
      for name in pf.conf nfs.conf; do
        file="/etc/$name"
        sourceFile="$systemConfig/etc/media-server/$name"
        if ! /usr/bin/cmp -s "$sourceFile" "$file"; then
          /bin/ln "$file" "$file.before-media" || exit 1
          tempFile=$(/usr/bin/mktemp "$file.XXXXXXXX") || exit 1
          /usr/bin/install -o root -g wheel -m 0644 "$sourceFile" "$tempFile" || exit 1
          /bin/mv -f "$tempFile" "$file" || exit 1
        fi
      done
    '';
  };
}
