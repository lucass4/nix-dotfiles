{ pkgs, ... }:
{
  targets.genericLinux.enable = true;
  fonts.fontconfig.enable = true;

  home = {
    username = "lucas";
    homeDirectory = "/home/lucas";
    sessionPath = [ "$HOME/.local/bin" ];
    sessionVariables.BROWSER = "xdg-open";

    packages = with pkgs; [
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
  };

  services.gpg-agent = {
    enable = true;
    pinentry.package = pkgs.pinentry-curses;
  };
}
