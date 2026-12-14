{
  config,
  lib,
  ...
}:
let
  cfg = config.mediaServer.power;
  guard = builtins.readFile ./lid-guard.sh;
in
{
  options.mediaServer.power.closedLid = lib.mkEnableOption "AC-only closed-lid operation on the Intel media server";

  config = {
    # Preserve battery and display timers.
    system.activationScripts.power.text = lib.mkAfter ''
      /usr/bin/pmset -c sleep 0
    '';

    launchd.daemons.media-server-lid = lib.mkIf cfg.closedLid {
      serviceConfig = {
        Label = "local.media-server.lid";
        ProgramArguments = [
          "/bin/bash"
          "-c"
          guard
        ];
        RunAtLoad = true;
        KeepAlive = true;
        ThrottleInterval = 10;
      };
    };
  };
}
