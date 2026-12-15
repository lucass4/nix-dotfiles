{
  config,
  lib,
  pkgs,
  username,
  ...
}:
let
  cfg = config.mediaServer.jellyfin;
  home = "/var/lib/jellyfin";
  account = "_jellyfin";
  library = "/Users/Shared/Media/Library";
  exportLibrary = cfg.nfsClients != [ ];
  server = pkgs.fetchurl {
    name = "server.tar.xz";
    url = "https://repo.jellyfin.org/files/server/macos/stable/v12.4/amd64/jellyfin_12.4-amd64.tar.xz";
    sha256 = "11377ece9296f488a8801b25006724aef0199ff90d84ba1b4f440f76d91c0864";
  };
  ffmpeg = pkgs.fetchurl {
    name = "ffmpeg.tar.xz";
    url = "https://repo.jellyfin.org/files/ffmpeg/macos/8.x/8.1.3-2/x86_64/jellyfin-ffmpeg_8.1.3-2_portable_mac64-gpl.tar.xz";
    sha256 = "d394180f1155f84857544a48a99869f5741ccc50c5a1f73d2797429a2b326448";
  };
  package = pkgs.runCommand "jellyfin-intel-12.4-ffmpeg-8.1.3-2" { } ''
    mkdir -p "$out/tools"
    cp ${./network.xml} "$out/network.xml"
    cp ${./encoding.xml} "$out/encoding.xml"
    tar -xJf ${server} -C "$out"
    tar -xJf ${ffmpeg} -C "$out/tools"
    test -x "$out/jellyfin/jellyfin"
    test -f "$out/jellyfin/jellyfin-web/index.html"
    test -x "$out/tools/ffmpeg"
    test -x "$out/tools/ffprobe"
  '';
in
{
  options.mediaServer.jellyfin = {
    enable = lib.mkEnableOption "native Jellyfin for Intel macOS";
    nfsClients = lib.mkOption {
      type = lib.types.listOf (lib.types.strMatching "([0-9]{1,3}[.]){3}[0-9]{1,3}");
      default = [ ];
      description = "LAN IPv4 addresses authorized to mount the permanent Jellyfin library over NFS.";
    };
    package = lib.mkOption {
      type = lib.types.package;
      default = package;
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.system == "x86_64-darwin";
        message = "The pinned Jellyfin binaries require an Intel Mac.";
      }
    ];
    users = {
      knownGroups = [ account ];
      groups.${account}.gid = 449;
      knownUsers = [ account ];
      users.${account} = {
        uid = 449;
        gid = 449;
        home = "/var/empty";
        shell = "/usr/bin/false";
        description = "Jellyfin";
      };
    };
    environment.etc.exports = lib.mkIf exportLibrary {
      text = "${library} -mapall=${account}:${account} ${lib.concatStringsSep " " cfg.nfsClients}\n";
    };
    # Boot activation refreshes etc but skips the launchd hook. Run after
    # media-nfs installs the boot files (mkAfter, order 1500).
    system.activationScripts.etc.text = lib.mkOrder 1600 (
      ''
        /usr/bin/install -d -o root -g ${account} -m 0750 ${home}
        /usr/bin/install -d -o ${account} -g ${account} -m 0700 ${home}/{data,cache,config,log}
        /usr/bin/install -d -o ${username} -g ${account} -m 0750 /Users/Shared/Media
      ''
      + lib.optionalString exportLibrary ''
        /usr/bin/install -d -o ${account} -g ${account} -m 0750 ${library} ${library}/{Movies,TV}
        /sbin/nfsd checkexports || exit 1
        if /usr/bin/pgrep -x nfsd >/dev/null; then
          /sbin/nfsd update
        else
          /sbin/nfsd start
        fi
      ''
    );
    launchd.daemons.jellyfin.serviceConfig = {
      Label = "local.media-server.jellyfin";
      UserName = account;
      GroupName = account;
      WorkingDirectory = home;
      EnvironmentVariables.HOME = "${home}/data";
      ProgramArguments = [
        "/bin/bash"
        "-ec"
        ''
          umask 077
          cd ${home}
          if [[ ! -e config/network.xml ]]; then
            (set -C; /bin/cat ${cfg.package}/network.xml > config/network.xml)
          fi
          if [[ ! -e config/encoding.xml ]]; then
            (set -C; /bin/cat ${cfg.package}/encoding.xml > config/encoding.xml)
          fi
          exec ${cfg.package}/jellyfin/jellyfin --service \
            --webdir ${cfg.package}/jellyfin/jellyfin-web --ffmpeg ${cfg.package}/tools/ffmpeg \
            --datadir ${home}/data --configdir ${home}/config --cachedir ${home}/cache --logdir ${home}/log
        ''
      ];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 20;
      ExitTimeOut = 60;
    };
  };
}
