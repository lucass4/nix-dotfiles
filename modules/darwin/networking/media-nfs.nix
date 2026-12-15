{
  config,
  lib,
  pkgs,
  ...
}:
let
  clients = config.mediaServer.jellyfin.nfsClients;
  firewall = "/usr/libexec/ApplicationFirewall/socketfilterfw";
  expectedPf = pkgs.writeText "media-nfs-pf.conf" config.environment.etc."media-server/pf.conf".text;
  expectedExports = pkgs.writeText "media-nfs-exports" config.environment.etc.exports.text;
  applyFirewall = pkgs.writeShellScript "media-nfs-application-firewall" ''
    exec /bin/bash ${./media-nfs-application-firewall.sh} ${expectedPf} ${expectedExports} ${lib.escapeShellArgs clients}
  '';
in
{
  # Only imported on media-01. Apple loads pf.conf at boot. Never reload
  # the main ruleset during activation, since PIA adds its own live anchor.
  config = lib.mkIf (clients != [ ]) {
    # Reassert the restrictive policy during boot before the NFS startup hook.
    launchd.daemons.media-nfs-application-firewall = {
      command = "${applyFirewall}";
      serviceConfig = {
        Label = "local.media-server.nfs-firewall";
        RunAtLoad = true;
        StartInterval = 15;
      };
    };

    environment.etc."media-server/nfs.conf" = {
      text = ''
        nfs.server.port=2049
        nfs.server.mount.port=32765
        nfs.lockd.port=32766
        nfs.statd.port=32767
        nfs.lockd.send_using_tcp=1
        nfs.statd.send_using_tcp=1
        nfs.server.rquota.tcp=0
        nfs.server.rquota.udp=0
        nfs.server.udp=0
        nfs.server.mount.require_resv_port=1
      '';
    };
    environment.etc."media-server/pf.conf" = {
      text = ''
        library = "192.168.18.37"
        rpc_ports = "{ 111 2049 32765:32767 }"
        table <media_nodes> const persist { ${lib.concatStringsSep " " clients} }
        scrub-anchor "com.apple/*"
        nat-anchor "com.apple/*"
        rdr-anchor "com.apple/*"
        dummynet-anchor "com.apple/*"

        # PIA replays the root filter with pfctl -R. Keep table-dependent
        # rules in a named child. Allowed traffic still traverses Apple and PIA.
        anchor "local.media-nfs" quick {
          block drop in quick on ! lo0 proto tcp to any port { 1:110 112:2048 2050:32764 32768:65535 } flags S/SA
          block drop in quick on ! lo0 proto udp to any port { 1:67 69:545 547:1023 5353 }
          block drop in quick on ! lo0 proto udp to any port $rpc_ports
          block drop in quick on ! lo0 inet6 proto tcp to any port $rpc_ports
          block drop in quick on ! lo0 inet proto tcp to ! $library port $rpc_ports
          block drop in quick on ! en10 inet proto tcp to $library port $rpc_ports
          block drop in quick on en10 inet proto tcp from ! <media_nodes> to $library port $rpc_ports
        }

        anchor "com.apple/*"
        load anchor "com.apple" from "/etc/pf.anchors/com.apple"
      '';
    };
    # Apple can start PF before the separate Nix volume is mounted.
    # Adopt only stock files or the verified previous media PF configuration.
    system.activationScripts.checks.text = lib.mkAfter ''
      mediaPfBackup=before-media
      mediaNfsBackup=before-media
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
        if [[ "$1" == pf.conf && "$digest" == "dae4944c0991210b637b0e8cad0bf9d2adb7d7805066c7555177bdaaa02590d2  $file" ||
              "$1" == nfs.conf && "$digest" == "83980dd9bd19d6705db70934641a83fa8a1bf394dbf549f78b43d44e6026487c  $file" ]]; then
          [[ -f "$file.before-media" && ! -L "$file.before-media" ]] || exit 1
          [[ "$(/usr/bin/shasum -a 256 "$file.before-media")" == "$expected  $file.before-media" ]] || exit 1
          [[ ! -e "$file.before-inbound-guard" && ! -L "$file.before-inbound-guard" ]] || exit 1
          if [[ "$1" == pf.conf ]]; then
            mediaPfBackup=before-inbound-guard
          else
            mediaNfsBackup=before-inbound-guard
          fi
          return
        fi
        if [[ "$1" == pf.conf && "$digest" == "edd3889e4bd87e20cc50e2b8bd4e24e017ec79d9adbea458d3e08cc0b161c962  $file" ]]; then
          # Preserve the stock backup and keep the previous Nix rules for rollback.
          [[ -f "$file.before-media" && ! -L "$file.before-media" ]] || exit 1
          [[ "$(/usr/bin/shasum -a 256 "$file.before-media")" == "$expected  $file.before-media" ]] || exit 1
          [[ ! -e "$file.before-anchor" && ! -L "$file.before-anchor" ]] || exit 1
          mediaPfBackup=before-anchor
          return
        fi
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
          backup="$mediaNfsBackup"
          if [[ "$name" == pf.conf ]]; then
            backup="$mediaPfBackup"
          fi
          /bin/ln "$file" "$file.$backup" || exit 1
          tempFile=$(/usr/bin/mktemp "$file.XXXXXXXX") || exit 1
          /usr/bin/install -o root -g wheel -m 0644 "$sourceFile" "$tempFile" || exit 1
          /bin/mv -f "$tempFile" "$file" || exit 1
        fi
      done
      ${firewall} --setblockall on || exit 1
    '';
  };
}
