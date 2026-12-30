{
  system = "aarch64-darwin";
  username = "lucas";
  homeModules = [ ../../modules/home/dev/workstation.nix ];
  modules = [
    {
      homebrew.enable = true;
      ids.gids.nixbld = 350;
      nixpkgs.config.allowUnfreePackages = [ "antigravity-cli" ];
    }
  ];
}
