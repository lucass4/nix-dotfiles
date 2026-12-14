{
  imports = [
    ../modules/darwin/media-server
    ../modules/darwin/networking
  ];

  mediaServer = {
    power.closedLid = true;
    jellyfin.enable = true;
    networking = {
      pia.enable = true;
      tailscale.enable = true;
    };
  };
  # Authorized keys are provisioned locally, outside the public flake.
  services.openssh.enable = true;
}
