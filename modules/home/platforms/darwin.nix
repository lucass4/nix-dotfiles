{ lib, pkgs, osConfig, ... }:
let
  intel = pkgs.stdenv.hostPlatform.isx86_64;
  brew = osConfig.homebrew.prefix;
  notifier =
    if intel then
      pkgs.terminal-notifier.overrideAttrs
        (old: {
          # The upstream 10.10 target requires libarclite, absent in modern Clang.
          xcbuildFlags = old.xcbuildFlags ++ [ "MACOSX_DEPLOYMENT_TARGET=11.0" ];
        }) else pkgs.terminal-notifier;
  pinentry = if intel then "${pkgs.pinentry_mac}/bin/pinentry-mac" else "${brew}/bin/pinentry-mac";
in
{
  imports = [ ../agents/omp.nix ];

  _module.args.desktop = {
    copy = "pbcopy";
    notify = ''terminal-notifier -title "Terminal" -message "$1" -group "$2" -sound default'';
  };

  programs = {
    helix.settings.editor.clipboard-provider = "pasteboard";
    tmux.shell = "$SHELL";
    zsh.shellAliases = {
      clean-dsstore = "fd -H '\\.DS_Store$' -x rm";
      # The Intel host retains its existing manual Homebrew installation.
      assume = lib.mkIf intel "source ${brew}/bin/assume";
    };
  };

  xdg.configFile."ghostty/config".text = lib.mkAfter "macos-option-as-alt = true\n";

  home = {
    packages = with pkgs; [
      coreutils
      ghostty-bin
      reattach-to-user-namespace
      notifier
      colima
      docker-client
    ];

    sessionVariables = {
      LANG = "en_CA.UTF-8";
      LC_ALL = "en_CA.UTF-8";
      BROWSER = "open -a Firefox";
      HOMEBREW_NO_AUTO_UPDATE = 1;
    };

    # Keychain-backed signing also works in non-interactive shells.
    file.".gnupg/gpg-agent.conf" = {
      force = true;
      text = ''
        default-cache-ttl 600
        max-cache-ttl 7200

        pinentry-program ${pinentry}
      '';
    };
  };
}
