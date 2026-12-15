{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  cfg = config.mediaServer.monitoring;
  state = "/Users/${username}/.local/share/media-monitoring";
  exporter = pkgs.writeShellScript "media-node-exporter" ''
    set -eu
    umask 077
    dir=${lib.escapeShellArg state}
    /bin/mkdir -p "$dir"
    exec ${pkgs.prometheus-node-exporter}/bin/node_exporter \
      --web.listen-address=127.0.0.1:9100 \
      --collector.textfile.directory="$dir"
  '';
  sensors = pkgs.writeShellScript "media-sensors" ''
    set -eu
    umask 077
    dir=${lib.escapeShellArg state}
    /bin/mkdir -p "$dir"
    export LC_ALL=C
    tmp=$(/usr/bin/mktemp "$dir/sensors.XXXXXX")
    trap '/bin/rm -f "$tmp"' EXIT
    read_sensor() {
      ${pkgs.osx-cpu-temp}/bin/osx-cpu-temp "$2" -C |
        /usr/bin/awk -v sensor="$1" '/^[0-9]+([.][0-9]+)?/ && $1+0 > 0 && $1+0 < 130 {
          printf "homelab_smc_temperature_celsius{sensor=\"%s\"} %.1f\n",sensor,$1+0
        }'
    }
    {
      read_sensor cpu -c
      read_sensor gpu -g
      /usr/bin/pmset -g therm | /usr/bin/awk '/CPU_Speed_Limit/ {print "homelab_cpu_speed_limit_ratio", $NF/100}'
      echo "homelab_smc_sample_timestamp_seconds $(/bin/date +%s)"
    } > "$tmp"
    /bin/mv -f "$tmp" "$dir/sensors.prom"
  '';
in
{
  options.mediaServer.monitoring.enable = lib.mkEnableOption "private media host metrics";
  config = lib.mkIf cfg.enable {
    # nix-darwin wraps command with /bin/wait4path before executing store paths.
    launchd.daemons.media-node-exporter = {
      command = "${exporter}";
      serviceConfig = {
        Label = "local.media-server.exporter";
        UserName = username;
        RunAtLoad = true;
        KeepAlive = true;
        ThrottleInterval = 30;
      };
    };
    launchd.daemons.media-sensors = {
      command = "${sensors}";
      serviceConfig = {
        Label = "local.media-server.sensors";
        UserName = username;
        RunAtLoad = true;
        StartInterval = 30;
      };
    };
  };
}
