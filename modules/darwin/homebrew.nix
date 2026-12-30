# Enabled by the Apple Silicon host. Portable CLIs live in Home Manager.
{
  homebrew = {
    onActivation = {
      upgrade = true;
      autoUpdate = true;
      # Keep existing installs during the transition to Nix. Review removals manually.
      cleanup = "none";
    };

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
      "todoist-app"
      "tailscale-app"
    ];

    brews = [
      "defaultbrowser"
      "pinentry-mac"
      "docker-compose"
      "docker-credential-helper"
      "go@1.26" # Required by m1-terraform-provider-helper
      "ansiweather"
      "awk"
      "can1357/tap/omp"
    ];
  };
}
