# System environment configuration
{ config, ... }:
{
  programs.zsh.enable = true;

  environment = {
    systemPath = [ "${config.homebrew.prefix}/bin" ];
    pathsToLink = [ "/Applications" ];
  };
}
