{ pkgs, ... }:
{
  home.username = "lucas";
  home.homeDirectory = "/home/lucas";
  targets.genericLinux.enable = true;
  fonts.fontconfig.enable = true;

  home.sessionPath = [ "$HOME/.local/bin" ];
  home.sessionVariables.BROWSER = "xdg-open";

  home.packages = with pkgs; [
    argocd
    aws-iam-authenticator
    claude-code
    codex
    go
    granted
    jq
    kubeseal
    kustomize
    neovim
    rtk
    talosctl
    terraform
    terragrunt
    trivy
    wl-clipboard
    yq-go
  ];

  services.gpg-agent = {
    enable = true;
    pinentry.package = pkgs.pinentry-curses;
  };
}
