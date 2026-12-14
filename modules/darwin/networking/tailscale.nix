{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  cfg = config.mediaServer.networking.tailscale;
  home = "/Users/${username}";
  state = "${home}/.local/share/tailscale";
  client = pkgs.writeShellScriptBin "media-tailscale" ''
    exec ${pkgs.tailscale}/bin/tailscale --socket=${lib.escapeShellArg state}/tailscaled.sock "$@"
  '';
in
{
  options.mediaServer.networking.tailscale.enable =
    lib.mkEnableOption "userspace Tailscale for private media services";

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ client ];
    assertions = [
      {
        assertion = !config.services.tailscale.enable;
        message = "Run only the userspace media daemon on this host.";
      }
    ];
    launchd.daemons.media-server-tailscale.serviceConfig = {
      Label = "local.media-server.tailscale";
      UserName = username;
      EnvironmentVariables = {
        HOME = home;
        # Follow the PIA tunnel route and never request router port mappings.
        TS_BIND_TO_INTERFACE_BY_ROUTE = "true";
        TS_DISABLE_PORTMAPPER = "true";
      };
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 20;
      ProgramArguments = [
        "/bin/bash"
        "-ec"
        ''
          umask 077
          /bin/mkdir -p ${lib.escapeShellArg state}
          # Wait for PIA before contacting the control plane on boot.
          pia='/Applications/Private Internet Access.app/Contents/MacOS/piactl'
          until [ "$("$pia" -t 5 get connectionstate)" = Connected ]; do /bin/sleep 5; done
          exec ${pkgs.tailscale}/bin/tailscaled --tun=userspace-networking \
            --statedir=${lib.escapeShellArg state} --socket=${lib.escapeShellArg state}/tailscaled.sock
        ''
      ];
    };
  };
}
