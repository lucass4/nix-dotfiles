{
  imports = [
    ../../modules/darwin/networking/media-nfs.nix
    ../../modules/darwin/media-server
    ../../modules/darwin/networking
  ];

  mediaServer = {
    power.closedLid = true;
    jellyfin = {
      enable = true;
      nfsClients = [
        "192.168.18.35"
        "192.168.18.36"
      ];
    };
    monitoring.enable = true;
    networking = {
      pia.enable = true;
      tailscale.enable = true;
    };
  };
  networking.applicationFirewall = {
    enable = true;
    blockAllIncoming = true;
    enableStealthMode = true;
  };
  # Serve connects to the native SSH socket over loopback.
  environment.etc."ssh/sshd_config.d/090-media-loopback.conf" = {
    text = "AllowUsers *@127.0.0.1 *@::1\n";
    knownSha256Hashes = [ (builtins.hashString "sha256" "AllowUsers *@127.0.0.1 *@::1\n") ];
  };
  # Authorized keys are provisioned locally, outside the public flake.
  services.openssh.enable = true;
}
