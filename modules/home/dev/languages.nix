# Language runtimes, package managers and development tools.
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    # General dev
    act
    mise

    # Bash
    shfmt

    # Go
    golines
    gopls
    delve
    revive
    gotools
    golangci-lint

    # Lua
    lua
    luarocks
    stylua

    # Markup / web
    prettier

    # Nix
    nil
    nixfmt
    nixpkgs-fmt

    # Node
    nodejs_24
    yarn

    # Python
    pre-commit
    cookiecutter
    poetry
    yapf
    uv

    # Rust
    cargo
    rustc
    rustfmt

    # Language servers also used outside Helix
    yaml-language-server
    bash-language-server
    typescript-language-server
  ];
}
