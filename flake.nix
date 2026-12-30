{
  description = "Lucas Santanna's macOS and Ubuntu dotfiles";

  inputs = {
    # Nixpkgs - primary package source
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # Keep the tested Intel stack together when updating Apple Silicon.
    nixpkgs-intel.url = "github:NixOS/nixpkgs/e8273b29fe1390ec8d4603f2477357555291432e";
    darwin-intel.url = "github:lnl7/nix-darwin/a1fa429e945becaf60468600daf649be4ba0350c";
    darwin-intel.inputs.nixpkgs.follows = "nixpkgs-intel";
    home-manager-intel.url = "github:nix-community/home-manager/b2e4390ff35319c52935d6a700b615da4c0f204d";
    home-manager-intel.inputs.nixpkgs.follows = "nixpkgs-intel";

    # Systems - standard system definitions
    systems.url = "github:nix-systems/default";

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

  outputs = inputs@{ flake-parts, systems, ... }:
    let
      inputsFor = system:
        if system == "x86_64-darwin" then inputs // {
          nixpkgs = inputs.nixpkgs-intel;
          darwin = inputs.darwin-intel;
          home-manager = inputs.home-manager-intel;
        } else inputs;
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      # Import systems from the systems input
      systems = import systems;

      # Flake-wide configuration
      flake = {
        homeConfigurations.ubuntu = inputs.home-manager.lib.homeManagerConfiguration {
          pkgs = import inputs.nixpkgs {
            system = "x86_64-linux";
            config.allowUnfree = true;
          };
          modules = [ ./modules/home ./hosts/ubuntu.nix ];
        };

        # Darwin system configurations
        darwinConfigurations =
          let
            inherit (inputs.nixpkgs) lib;

            # Define hosts and their architectures
            hosts = {
              "lucass-MacBook-Pro" = {
                system = "x86_64-darwin";
                username = "lucas";
              };
              "lucas" = {
                system = "aarch64-darwin";
                username = "lucas";
              };
            };

            mkDarwinSystem = hostName: { system, username }:
              let
                hostInputs = inputsFor system;
                # Check if host-specific config exists
                hostConfigPath = ./hosts + "/${hostName}.nix";
                hasHostConfig = builtins.pathExists hostConfigPath;
              in
              hostInputs.darwin.lib.darwinSystem {
                inherit system;

                specialArgs = {
                  inputs = hostInputs;
                  inherit hostName username;
                };

                modules = [
                  # Core Darwin configuration
                  ./modules/darwin

                  # Home Manager integration
                  hostInputs.home-manager.darwinModules.home-manager
                  {
                    home-manager = {
                      useGlobalPkgs = true;
                      useUserPackages = true;
                      backupFileExtension = "backup";

                      users.${username} = {
                        imports = [ ./modules/home ./modules/home/cli/omp.nix ];
                      };

                      extraSpecialArgs = {
                        inputs = hostInputs;
                        inherit hostName username;
                      };
                    };
                  }
                ]
                # Conditionally add host-specific configuration
                ++ lib.optional hasHostConfig hostConfigPath;
              };
          in
          lib.mapAttrs mkDarwinSystem hosts;
      };

      # Per-system configuration
      perSystem = { pkgs, system, ... }: {
        # Custom package set configuration
        _module.args.pkgs = import (inputsFor system).nixpkgs {
          inherit system;
          config = {
            allowUnfree = true;
          };
        };

        # Formatter for `nix fmt`
        formatter = pkgs.nixpkgs-fmt;

        # Bootstrap with the same Home Manager revision used by the profile.
        packages = pkgs.lib.optionalAttrs (system == "x86_64-linux") {
          home-manager = inputs.home-manager.packages.${system}.home-manager;
        };

        # Development shells
        devShells = {
          default = pkgs.mkShell {
            name = "dotfiles-dev";

            packages = with pkgs; [
              # Nix tooling
              nixpkgs-fmt
              nil # Nix LSP
              nixd # Alternative Nix LSP
              statix # Nix linter
              deadnix # Find dead Nix code

              # Utilities
              git
              just # Command runner
            ];

          };
        };

      };
    };
}
