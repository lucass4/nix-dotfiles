{ pkgs, ... }:
{
  targets.genericLinux = {
    enable = true;
    # Ubuntu's native desktop apps use the system graphics stack.
    gpu.enable = false;
  };
  fonts.fontconfig.enable = true;

  _module.args.desktop = {
    copy = "wl-copy";
    notify = ''notify-send "Terminal" "$1"'';
  };

  programs = {
    helix.settings.editor.clipboard-provider = "wayland";
    tmux.shell = "${pkgs.zsh}/bin/zsh";
  };

  home = {
    sessionPath = [ "$HOME/.local/bin" ];
    sessionVariables.BROWSER = "xdg-open";
    packages = with pkgs; [ libnotify wl-clipboard ];
  };

  services.gpg-agent = {
    enable = true;
    pinentry.package = pkgs.pinentry-curses;
  };
}
