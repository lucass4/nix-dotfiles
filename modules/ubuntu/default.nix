{ pkgs, omp, ... }:
{
  imports = [ ./desktop.nix ];

  # The Mac uses native packages for Go and the coding agents, and version
  # managers for Terraform. Ubuntu can install these directly from Nix.
  home.packages = with pkgs; [
    claude-code
    go
    omp.packages.${pkgs.stdenv.hostPlatform.system}.omp
    talosctl
    terraform
    terragrunt
  ];
}
