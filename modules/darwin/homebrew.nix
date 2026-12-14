# Homebrew package management configuration
{ pkgs, ... }:
{
  homebrew = {
    onActivation = {
      upgrade = true;
      cleanup = "zap";
      autoUpdate = true;
    };
    # Leave existing Intel installations alone, including unsupported casks.
    enable = pkgs.stdenv.hostPlatform.isAarch64;
    taps = [
      "aws/tap"
      "common-fate/granted"
      "aquasecurity/trivy"
    ];

    casks = [
      "gpg-suite"
      "swiftdefaultappsprefpane"
      "firefox"
      "discord"
      "font-fira-code"
      "1password"
      "spotify"
      "raycast"
      "visual-studio-code"
      "obsidian"
      "claude-code"
      "codex"
      "todoist-app"
      "tailscale-app"
    ];

    masApps = { };

    brews = [
      # Networking and monitoring
      "trippy"

      # Development
      "pre-commit"
      "neovim"
      "node"
      "defaultbrowser"

      # CLI tools
      "ansiweather"
      "awk"
      "aws-iam-authenticator"
      "cookiecutter"
      "docker-compose"
      "docker-credential-helper"
      "eksctl"
      "goreleaser"
      "jq"
      "yq"
      "just"
      "pipx"
      "rtk"
      "helm@4"
      "pgcli"

      # GPG: headless commit signing via macOS Keychain.
      # Required by programs.git.signing.signByDefault — without it gpg-agent
      # falls back to pinentry-curses, which needs a TTY and hangs.
      "pinentry-mac"

      # Kubernetes
      "kubeseal"
      "kustomize"
      "vcluster"

      # AWS and infrastructure
      "granted"
      "steampipe"

      # Additional utilities
      "go@1.26" # Required by m1-terraform-provider-helper
      "trivy"
      "devspace"
      "copier"
      "gemini-cli"
      "skopeo"
      "argocd"
      "opencode"
      "can1357/tap/omp"
    ];
  };
}
