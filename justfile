# Dotfiles management with Just
# Run `just` to list recipes.

# Store the machine-to-profile mapping only in this clone's .git/config.
darwin_host := if os() == "macos" { `git config --local --get "dotfiles.$(/usr/sbin/scutil --get LocalHostName).profile" || true` } else { "" }
# A build is safe to preview by architecture. Activation requires a choice.
build_host := if darwin_host != "" { darwin_host } else if arch() == "aarch64" { "mac-arm" } else { "mac-intel" }

# Standalone Home Manager also works before flakes are enabled globally.
export NIX_CONFIG := env("NIX_CONFIG", "") + "\nextra-experimental-features = nix-command flakes"

default: help

# List commands for this operating system
help:
    @just --list

# Show flake outputs for every supported architecture
show:
    nix flake show --all-systems --no-write-lock-file

# Enter the pinned development shell
dev:
    nix develop --no-write-lock-file

# Evaluate all hosts, dev shells and formatters, without building or activating
check:
    nix flake check --all-systems --no-build --no-write-lock-file

# Install or open Tailscale on a client Mac without switching the system
[macos]
tailscale-client:
    ./scripts/setup-tailscale-client

# Build the Ubuntu generation, bootstrap tools and smoke tests
[linux]
build:
    @test "$(uname -m)" = x86_64 || { echo "Ubuntu builds require x86_64 Linux." >&2; exit 1; }
    nix build --no-link --no-write-lock-file .#ubuntu-build
    @echo "Ubuntu profile, installer and smoke tests passed."

# Apply both layers. A native package failure leaves the home profile usable.
[linux]
switch: switch-home ubuntu-packages

# Activate just the pinned Ubuntu Home Manager configuration
[linux]
switch-home:
    #!/usr/bin/env bash
    set -euo pipefail
    source /etc/os-release
    [[ "$ID" == ubuntu && "$VERSION_CODENAME" == resolute ]] || { echo "Requires Ubuntu 26.04 (resolute)." >&2; exit 1; }
    expected=$(nix eval --raw --no-write-lock-file .#homeConfigurations.ubuntu.config.home --apply 'home: home.username + ":" + home.homeDirectory')
    [[ "$(id -un):$HOME" == "$expected" ]] || { echo "Expected user and home directory $expected." >&2; exit 1; }
    nix run --no-write-lock-file .#home-manager -- switch -b before-ubuntu --flake .#ubuntu

# Install missing APT and Snap packages independently of Home Manager
[linux]
ubuntu-packages:
    nix run --no-write-lock-file .#ubuntu-packages

# Install Homebrew and Nix
[macos]
setup:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! command -v brew >/dev/null 2>&1; then
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    fi
    if ! command -v nix >/dev/null 2>&1; then
        curl -L https://nixos.org/nix/install | sh
    fi

# Build system configuration (doesn't activate)
[macos]
build:
    nix build --no-write-lock-file '.#darwinConfigurations.{{build_host}}.system'

# Authorize one immediate FileVault restart on the Intel media host
[macos]
[confirm("Restart the Intel media server now? Save work first. FileVault protection is temporarily reduced.")]
media-restart:
    #!/bin/bash
    set -eu
    [[ -t 0 && -t 1 ]] || { echo "Use an interactive terminal." >&2; exit 1; }
    # Ignore command-line profile overrides for a restart.
    name=$(/usr/sbin/scutil --get LocalHostName)
    [[ "$(git config --local --get "dotfiles.$name.profile")" == mac-intel ]] || { echo "This Mac is not registered as the Intel media server." >&2; exit 1; }
    [[ "$(/usr/bin/fdesetup isactive)" == true && "$(/usr/bin/fdesetup supportsauthrestart)" == true ]] || { echo "Active FileVault with authenticated restart support is required." >&2; exit 1; }
    exec /usr/bin/sudo /usr/bin/fdesetup authrestart

# Build and activate system configuration
[macos]
switch:
    @test -n '{{darwin_host}}' || { echo "Register this Mac as described in README.md or pass darwin_host explicitly." >&2; exit 1; }
    sudo darwin-rebuild switch --flake '.#{{darwin_host}}'

# Show diff between current and new configuration
[macos]
diff: build
    nix store diff-closures /run/current-system ./result

# Update flake inputs, Homebrew, and apply
[macos]
update: update-flake
    if [ "$(uname -m)" != x86_64 ]; then just update-brew; fi
    just switch
    just show-updates

# Update only flake inputs
update-flake:
    nix flake update

# Refresh the Nixpkgs, nix-darwin, and Home Manager pins
update-nix:
    nix flake update nixpkgs darwin home-manager

# Update only Homebrew packages
[macos]
update-brew:
    brew update
    brew upgrade
    brew upgrade --cask --greedy

# Check for available updates without applying
[macos]
check-updates: check build
    nix store diff-closures /nix/var/nix/profiles/system ./result
    if [ "$(uname -m)" != x86_64 ]; then brew update >/dev/null 2>&1 && brew upgrade -n -g; fi

# Show diff between current and previous system generations
[macos]
show-updates:
    zsh -c "nix store diff-closures /nix/var/nix/profiles/system-*-link(om[2]) /nix/var/nix/profiles/system-*-link(om[1])"

# Remove build artifacts (result symlinks)
clean:
    if [ -L result ]; then unlink result; fi

# Clean old Nix generations (keeps last 7 days)
[macos]
clean-nix:
    sudo nix-env --delete-generations +7 --profile /nix/var/nix/profiles/system
    sudo nix-collect-garbage --delete-older-than 7d
    nix store optimise

# Deep clean old Nix generations (keeps last 30 days)
[macos]
clean-nix-deep:
    sudo nix-env --delete-generations +30 --profile /nix/var/nix/profiles/system
    sudo nix-collect-garbage --delete-older-than 30d
    nix store optimise

# Run all cleanup tasks
[macos]
clean-all: clean clean-nix

# Give omp its own copy of the Claude Code plugin set (idempotent)
[macos]
omp-sync:
    ./scripts/omp-sync.sh

# Format Nix files with the pinned formatter
fmt:
    nix fmt -- .

# Check formatting without rewriting the working tree
fmt-check:
    nix fmt --no-write-lock-file -- --check .

# Lint using the pinned development shell
lint:
    nix develop --no-write-lock-file -c statix check .

# Fail on unused Nix code
deadcode:
    nix develop --no-write-lock-file -c deadnix --fail .

# Scan committed history, including merge resolutions. Override Git's relative dates.
secrets:
    nix run --no-write-lock-file .#gitleaks -- git --redact --no-banner --log-opts="--date=default --format=medium --diff-merges=first-parent HEAD"

# Run read-only repository checks for every host
ci: fmt-check lint deadcode check
