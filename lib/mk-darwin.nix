inputsFor: hostName: { system, username, modules ? [ ], homeModules ? [ ] }:
let
  inputs = inputsFor system;
in
inputs.darwin.lib.darwinSystem {
  inherit system;
  specialArgs = { inherit hostName username; };

  modules = [
    ../modules/darwin
    inputs.home-manager.darwinModules.home-manager
    {
      home-manager = {
        useGlobalPkgs = true;
        useUserPackages = true;
        backupFileExtension = "backup";
        users.${username}.imports = [
          ../modules/home
          ../modules/home/platforms/darwin.nix
        ] ++ homeModules;
      };
    }
  ] ++ modules;
}
