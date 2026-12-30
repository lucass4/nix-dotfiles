{
  description = "Lucas Santanna's macOS and Ubuntu dotfiles";

  inputs = {
    # Nixpkgs - primary package source
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Ubuntu equivalent of the can1357/tap/omp formula.
    omp = {
      url = "github:can1357/oh-my-pi/nix-release";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-darwin-x64.follows = "nixpkgs-intel";
    };

    # Keep the tested Intel stack together when updating Apple Silicon.
    nixpkgs-intel.url = "github:NixOS/nixpkgs/e8273b29fe1390ec8d4603f2477357555291432e";
    darwin-intel.url = "github:lnl7/nix-darwin/a1fa429e945becaf60468600daf649be4ba0350c";
    darwin-intel.inputs.nixpkgs.follows = "nixpkgs-intel";
    home-manager-intel.url = "github:nix-community/home-manager/b2e4390ff35319c52935d6a700b615da4c0f204d";
    home-manager-intel.inputs.nixpkgs.follows = "nixpkgs-intel";

    # Flake-parts - modular flake framework
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # Home Manager - dotfile and user environment management
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Nix-Darwin - macOS system configuration
    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs@{ flake-parts, ... }:
    let
      inherit (inputs.nixpkgs) lib;
      hosts = import ./hosts;
      allHosts = builtins.attrValues hosts.darwin ++ builtins.attrValues hosts.home;
      inputsFor = system:
        if system == "x86_64-darwin" then inputs // {
          nixpkgs = inputs.nixpkgs-intel;
          darwin = inputs.darwin-intel;
          home-manager = inputs.home-manager-intel;
        } else inputs;

      darwinConfigurations = lib.mapAttrs (import ./lib/mk-darwin.nix inputsFor) hosts.darwin;
      homeConfigurations = lib.mapAttrs (import ./lib/mk-home.nix inputsFor) hosts.home;
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Derive the toolchain targets from our hosts, including the pinned Intel Mac.
      # Keep the existing ARM Linux development shell available without a host.
      systems = lib.unique (map (host: host.system) allHosts ++ [ "aarch64-linux" ]);
      flake = { inherit darwinConfigurations homeConfigurations; };

      perSystem = { config, pkgs, system, ... }:
        let
          onSystem = lib.filterAttrs (_: host: host.system == system);
          hostInputs = inputsFor system;
          ubuntu = system == hosts.home.ubuntu.system;
          bootstrap =
            if pkgs.stdenv.hostPlatform.isDarwin then {
              darwin-rebuild = hostInputs.darwin.packages.${system}.darwin-rebuild;
            } else
              lib.optionalAttrs ubuntu {
                home-manager = hostInputs.home-manager.packages.${system}.home-manager;
                ubuntu-packages = pkgs.callPackage ./modules/ubuntu/installer.nix (import ./modules/ubuntu/packages.nix);
              };
          ubuntuTests = lib.optionalAttrs ubuntu {
            ubuntu-profile-test = pkgs.runCommand "ubuntu-profile-test"
              { generation = homeConfigurations.ubuntu.activationPackage; }
              (builtins.readFile ./tests/ubuntu-profile.sh);
            ubuntu-installer-test = pkgs.runCommand "ubuntu-installer-test"
              {
                # Use fixed examples so users can freely edit the native package lists.
                installer = bootstrap.ubuntu-packages.override {
                  apt = [ "git" "ghostty" ];
                  snaps = [ "firefox" "spotify" ];
                  classicSnaps = [ "code" ];
                };
              }
              (builtins.readFile ./tests/ubuntu-installer.sh);
          };
        in
        {
          _module.args.pkgs = import hostInputs.nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };

          formatter = pkgs.nixpkgs-fmt;
          packages = bootstrap // {
            inherit (pkgs) gitleaks;
          } // lib.optionalAttrs ubuntu {
            # Build the native checks together without enumerating other platforms.
            ubuntu-build = pkgs.linkFarm "ubuntu-build" config.checks;
          };

          # Force each system or activation derivation even in a cross-platform evaluation.
          checks = bootstrap
            // lib.mapAttrs (name: _: darwinConfigurations.${name}.system) (onSystem hosts.darwin)
            // lib.mapAttrs (name: _: homeConfigurations.${name}.activationPackage) (onSystem hosts.home)
            // ubuntuTests;

          devShells.default = pkgs.mkShell {
            name = "dotfiles-dev";
            packages = with pkgs; [
              nixpkgs-fmt
              nil
              nixd
              statix
              deadnix
              git
              just
              pre-commit
            ];
          };
        };
    };
}
