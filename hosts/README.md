# Host registry

[default.nix](default.nix) maps names to host definitions. Names are the
public flake keys. The host selects the system, username and optional modules.

| Host | Configuration | Extra modules |
| --- | --- | --- |
| [lucas](lucas/default.nix) | `darwinConfigurations.lucas` | Workstation tools and managed Homebrew |
| [lucass-MacBook-Pro](lucass-MacBook-Pro/default.nix) | `darwinConfigurations.lucass-MacBook-Pro` | [Intel media server](lucass-MacBook-Pro/media.nix) |
| [ubuntu](ubuntu/default.nix) | `homeConfigurations.ubuntu` | GNOME desktop and workstation tools |

## Adding a machine

1. Create `hosts/<name>/default.nix` using the closest host as a template.
   Set `system` and `username`. Both constructors import shared Home Manager
   defaults and one platform module. Add optional Home Manager modules to
   `homeModules`.
2. On macOS, use `modules` for nix-darwin settings. Choose Homebrew management
   explicitly and match the existing Nix build group ID on that machine.
   The Intel media services are specific to the server.
3. Register the directory in [default.nix](default.nix) under `darwin`
   or `home`. For example, add `laptop = import ./laptop;` inside `darwin`.
4. Make the new files visible to Git with `git add -N hosts/<name>`.
   Run `just check` to evaluate all hosts.
5. On the target platform, use `just darwin_host=laptop build` for a Mac or
   `nix build --no-link .#homeConfigurations.laptop.activationPackage` for
   a standalone profile. The Ubuntu switch and package recipes target the
   `ubuntu` profile and Ubuntu 26.04 specifically.

[mk-darwin.nix](../lib/mk-darwin.nix) and [mk-home.nix](../lib/mk-home.nix)
construct the outputs. [flake.nix](../flake.nix) selects the Intel pins and
derives the supported toolchains and checks from the registry.
