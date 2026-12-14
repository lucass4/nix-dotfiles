{
  config,
  lib,
  username,
  ...
}:
{
  options.mediaServer.networking.pia.enable =
    lib.mkEnableOption "connect the installed PIA client at boot";

  config = lib.mkIf config.mediaServer.networking.pia.enable {
    # The signed vendor daemon owns routing and the kill switch. This job
    # only requests a connection, and exits once the tunnel is up.
    launchd.daemons.media-server-pia.serviceConfig = {
      Label = "local.media-server.pia";
      UserName = username;
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 60;
      ProgramArguments = [
        "/bin/bash"
        "-ec"
        (builtins.readFile ./pia-connect.sh)
      ];
    };
  };
}
