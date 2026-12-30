# Add one quoted package name per line, then run `just switch`.
{
  apt = [
    # Build tools and system utilities
    "build-essential"
    "ca-certificates"
    "curl"
    "git"
    "openssh-client"
    "python3"
    "unzip"
    "xdg-utils"
    "xz-utils"
    "snapd"

    # Applications and services
    "ansiweather"
    "original-awk"
    "ghostty"
    "gnome-tweaks"
    "tailscale"

    # Docker
    "docker.io"
    "docker-buildx"
    "docker-compose-v2"
    "golang-docker-credential-helpers"
  ];

  snaps = [
    "1password"
    "discord"
    "firefox"
    "spotify"
    "todoist"
  ];

  # Only for snaps that require --classic.
  classicSnaps = [
    "code"
    "obsidian"
  ];
}
