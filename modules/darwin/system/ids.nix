{ hostName, ... }:
{
  # Match the existing Nix installation on each Mac.
  ids.gids.nixbld = if hostName == "lucass-MacBook-Pro" then 30000 else 350;
}
