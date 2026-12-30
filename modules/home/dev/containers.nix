{ pkgs, ... }:
{
  # The runtime comes from Colima on macOS and Docker Engine on Ubuntu.
  home.packages = with pkgs; [
    hadolint
    lazydocker
    dockerfile-language-server
  ];
  home.shellAliases.dc = "docker compose";
}
