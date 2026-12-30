{ pkgs, ... }:
{
  home.packages = [ pkgs.fira-code ];

  dconf.settings = {
    # Match the mauve accents in the terminal with Ubuntu's native Yaru theme.
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
      accent-color = "purple";
      gtk-theme = "Yaru-purple-dark";
      icon-theme = "Yaru-purple-dark";
      monospace-font-name = "Fira Code 11";
    };

    "org/gnome/shell/extensions/dash-to-dock" = {
      dock-position = "BOTTOM";
      extend-height = false;
      dock-fixed = false;
      dash-max-icon-size = 44;
    };
  };

  # GNOME may start before the Nix profile is in XDG_DATA_DIRS.
  xdg.dataFile."applications/tailscale.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Tailscale
    Icon=network-vpn
    Exec=/usr/bin/tailscale systray
    Categories=Network;
  '';
}
