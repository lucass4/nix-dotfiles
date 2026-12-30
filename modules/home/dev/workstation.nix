# Additional tools for developer workstations. The Intel media host keeps
# its existing package set and manually installed Homebrew tools.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # CLI tools and editors
    jq
    neovim
    pgcli
    trippy
    yq-go

    # Coding agents
    antigravity-cli # agy
    codex
    opencode
    rtk

    # Development tools
    copier
    goreleaser
    pipx

    # Infrastructure and containers
    argocd
    aws-iam-authenticator
    devspace
    eksctl
    granted
    kubeseal
    kustomize
    skopeo
    steampipe
    trivy
    vcluster
  ];

  programs.zsh.shellAliases.assume = "source ${pkgs.granted}/bin/assume";
}
