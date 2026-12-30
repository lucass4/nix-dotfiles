# Dotfiles management with Just
# Run `just` to list recipes.

darwin_host := if os() == "macos" { `scutil --get LocalHostName` } else { "" }

default:
    @just --list

# Install or open Tailscale on a client Mac without switching the system
[macos]
tailscale-client:
    ./scripts/setup-tailscale-client

# Install the Ubuntu system prerequisites without removing other packages
[linux]
ubuntu-apt:
    #!/usr/bin/env bash
    set -euo pipefail
    source /etc/os-release
    [[ "$ID" == ubuntu ]] || { echo "Requires Ubuntu." >&2; exit 1; }
    sudo apt-get update
    sudo apt-get install --no-remove build-essential ca-certificates curl git openssh-client python3 unzip xdg-utils xz-utils

# Evaluate and build without activating
[linux]
build:
    nix --extra-experimental-features 'nix-command flakes' build --no-link .#homeConfigurations.ubuntu.activationPackage

# Activate the pinned standalone Home Manager profile as the current user
[linux]
switch:
    test "$(id -un)" = lucas && test "$HOME" = /home/lucas || { echo "Run as lucas with HOME=/home/lucas." >&2; exit 1; }
    NIX_CONFIG='extra-experimental-features = nix-command flakes' nix run .#home-manager -- switch -b before-ubuntu --flake .#ubuntu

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
    darwin-rebuild build --flake '.#{{darwin_host}}'

# Authorize one immediate FileVault restart on the Intel media host
[macos]
[confirm("Restart media-01 now? Save work first. FileVault protection is temporarily reduced.")]
media-restart:
    #!/bin/bash
    set -eu
    [[ -t 0 && -t 1 ]] || { echo "Use an interactive terminal." >&2; exit 1; }
    [[ "$(/usr/sbin/scutil --get LocalHostName)" == lucass-MacBook-Pro ]] || { echo "Run on media-01." >&2; exit 1; }
    [[ "$(/usr/bin/fdesetup isactive)" == true && "$(/usr/bin/fdesetup supportsauthrestart)" == true ]] || { echo "Active FileVault with authenticated restart support is required." >&2; exit 1; }
    exec /usr/bin/sudo /usr/bin/fdesetup authrestart

# Build and activate system configuration
[macos]
switch:
    sudo darwin-rebuild switch --flake '.#{{darwin_host}}'

# Show diff between current and new configuration
[macos]
diff:
    darwin-rebuild build --flake '.#{{darwin_host}}'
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
check-updates:
    nix flake check
    darwin-rebuild build --flake '.#{{darwin_host}}'
    nix store diff-closures /nix/var/nix/profiles/system ./result
    if [ "$(uname -m)" != x86_64 ]; then brew update >/dev/null 2>&1 && brew upgrade -n -g; fi

# Show diff between current and previous system generations
[macos]
show-updates:
    zsh -c "nix store diff-closures /nix/var/nix/profiles/system-*-link(om[2]) /nix/var/nix/profiles/system-*-link(om[1])"

# Remove build artifacts (result symlinks)
clean:
    rm -rf result

# Clean old Nix generations (keeps last 7 days)
clean-nix:
    sudo nix-env --delete-generations +7 --profile /nix/var/nix/profiles/system
    sudo nix-collect-garbage --delete-older-than 7d
    nix store optimise

# Deep clean old Nix generations (keeps last 30 days)
clean-nix-deep:
    sudo nix-env --delete-generations +30 --profile /nix/var/nix/profiles/system
    sudo nix-collect-garbage --delete-older-than 30d
    nix store optimise

# Run all cleanup tasks
clean-all: clean clean-nix

# Give omp its own copy of the Claude Code plugin set (idempotent)
[macos]
omp-sync:
    ./scripts/omp-sync.sh

# Format Nix files
fmt:
    nix fmt

# Lint Nix files with statix
lint:
    nix run nixpkgs#statix -- check .

# Find dead/unused Nix code
deadcode:
    nix run nixpkgs#deadnix -- .

# Run all checks (format, lint, deadcode)
ci: fmt lint deadcode
