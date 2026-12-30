inputsFor: hostName: { system, username, homeModules ? [ ] }:
let
  inputs = inputsFor system;
in
inputs.home-manager.lib.homeManagerConfiguration {
  pkgs = import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
  };
  extraSpecialArgs = {
    inherit hostName;
    inherit (inputs) omp;
  };
  modules = [
    ../modules/home
    ../modules/home/platforms/linux.nix
    {
      home = {
        inherit username;
        homeDirectory = "/home/${username}";
      };
    }
  ] ++ homeModules;
}
