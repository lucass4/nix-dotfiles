# dotfiles

Home Manager keeps the same Ghostty → tmux → Helix workflow on Ubuntu and
macOS. The [host registry](hosts/default.nix) selects the system configuration
and the extra tools each machine needs.

| Profile | Platform | System and native packages |
| --- | --- | --- |
| [ubuntu](hosts/ubuntu/default.nix) | Ubuntu 26.04, x86-64 | Standalone Home Manager, APT and Snap |
| [lucas](hosts/lucas/default.nix) | Apple Silicon | nix-darwin with Home Manager and Homebrew |
| [lucass-MacBook-Pro](hosts/lucass-MacBook-Pro/default.nix) | Intel Mac | Pinned nix-darwin and Home Manager, manual Homebrew, [media services](hosts/media-01.md) |

Ghostty opens the `main` tmux session. Use `Ctrl-a` as the tmux prefix and
`Ctrl-r` for Atuin history. Zsh sends desktop notifications for long commands.
Helix and tmux use the Wayland clipboard on Ubuntu and the system pasteboard on
macOS. Git uses delta, SSH for GitHub and signed commits.

Ubuntu and Apple Silicon use Antigravity CLI (`agy`) in place of Gemini CLI
(`gemini`). The Apple Silicon host allows this specific unfree Nix package.

## Quick tour

With Nix and flakes enabled, these commands leave the installed system alone.

```bash
nix develop -c just help
nix develop -c just show
nix develop -c just ci
```

## Ubuntu Desktop

This profile targets Ubuntu 26.04 LTS on Intel or AMD PCs with the
`lucas` login and `/home/lucas`. Use the default Wayland desktop.
Ubuntu handles drivers, desktop integration and service updates. Run
`just switch` to apply both package lists and the Home Manager profile.

Install [multi-user Nix](https://nixos.org/download/#nix-install-linux)
if needed, then open a fresh terminal as `lucas`. Use a temporary Nix
shell for Git, SSH and Just until the profile is ready. Configure your
GitHub SSH key before cloning.

```bash
nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#git nixpkgs#openssh nixpkgs#just
git clone git@github.com:lucass4/nix-dotfiles.git ~/dotfiles
cd ~/dotfiles
just build
just switch
```

Run Just as your normal user. Keep at least 15 GiB free. `just build`
builds the profile, installer and pinned Home Manager CLI. It tests the
generated configuration and simulates APT and Snap without installing anything.

`just switch` runs the two steps below in order. You can run either separately.

1. `just switch-home` activates the profile as the configured user. Home
   Manager backs up conflicting files with a `.before-ubuntu` suffix.
   Review and move any existing backup before retrying.
2. `just ubuntu-packages` requests sudo to install missing system packages.
   If a package fails, the home profile stays active. Retry this step after
   resolving the failure.

Add native apps in [modules/ubuntu/packages.nix](modules/ubuntu/packages.nix).
For example, append `"htop"` inside `apt` and run `just ubuntu-packages`.
Use `snaps` for Snap Store apps and `classicSnaps` only when the store
requires `--classic`.

- APT installs Ghostty, Docker Engine, Buildx, Compose, credential
  helpers, Tailscale and build prerequisites. The installer adds
  [Tailscale's signed APT repository](https://pkgs.tailscale.com/stable/#ubuntu-resolute)
  if needed. Docker group membership stays unchanged.
- Snap supplies Firefox, 1Password, Discord, Spotify, Todoist, VS Code
  and Obsidian. VS Code and Obsidian use classic confinement. Existing
  snaps are kept. Ubuntu's native packages use the system graphics stack.
- [Home Manager](modules/ubuntu/default.nix) supplies Fira Code, the portable CLI
  tools and the Ghostty configuration. Oh My Pi comes from its
  [release flake](https://github.com/can1357/oh-my-pi/tree/nix-release).
  The Mac-specific Keychain and agent settings stay on macOS.

Use GNOME Tweaks to try different fonts and themes. To keep changes to
the dark Yaru theme, Fira Code or the compact bottom dock, edit
`dconf.settings` in [modules/ubuntu/desktop.nix](modules/ubuntu/desktop.nix). Home Manager
reapplies those settings on each `just switch`.

For the Tailscale tray, run `sudo tailscale set --operator="$USER"` once
to let your account manage Tailscale without sudo. Then run `tailscale up`
to sign in and launch Tailscale from GNOME. Its menu appears in the top
bar. For root-only management, skip the tray and use `sudo tailscale up`.

Ubuntu uses GnuPG and terminal pinentry in place of GPG Suite and
`pinentry-mac`. Use Settings → Default Apps or `xdg-settings` in place
of SwiftDefaultApps and `defaultbrowser`. Press Super to launch apps
with GNOME search. [Raycast has no Linux version](https://www.raycast.com/faq).

Sign out and back in for desktop launchers and fonts. Launch Ghostty
for Zsh and tmux. The system login shell stays unchanged. Git uses SSH
for GitHub and signs commits by default. Configure your GitHub SSH key
and existing signing key locally before pushing or committing. Sign in
to the AI CLIs separately. No credentials are provisioned here.

For later changes, run `just build` and `just switch` again. To roll
back, use `home-manager generations` to find the previous generation
and run its `/nix/store/…-home-manager-generation/activate` script.
On the first installation, use `home-manager uninstall` if needed and
restore the saved files. Removing an entry from a list or rolling back
Home Manager leaves APT and Snap installations in place. Ubuntu updates
them independently of `flake.lock`.

## macOS quick start

Install [Nix](https://nixos.org/download) and enable flakes. Install Homebrew
on Apple Silicon before the first switch. Configure GitHub SSH access, then
build the system for your host. The examples below use the Apple Silicon
profile. The Intel media host has its own [setup and recovery guide](hosts/media-01.md).

```bash
git clone git@github.com:lucass4/nix-dotfiles.git ~/dotfiles
cd ~/dotfiles
nix develop -c just darwin_host=lucas build
sudo nix --extra-experimental-features 'nix-command flakes' run .#darwin-rebuild -- switch --flake '.#lucas'
```

The bootstrap command uses the same nix-darwin revision as the host.
After the first switch, use `just build`, `just diff` and `just switch`.
These default to the Mac's LocalHostName. Pass `darwin_host=lucas` to Just
if your local name differs.

### Migrating an existing Apple Silicon machine

Home Manager now supplies shared tools including Just, Codex, Neovim, jq,
Helm and the Kubernetes CLIs. Homebrew continues to supply native apps,
Go 1.26, Keychain pinentry and Docker helpers. Automatic Homebrew cleanup
is disabled. Previously installed formulae and casks can still be on PATH.
After switching, open a new shell and check `type -a just codex nvim jq helm`
before deciding which old copies to remove. The Intel host keeps its
existing package policy.

## Common commands

| Command | Effect |
| --- | --- |
| `just help`, `just show` | List local recipes or flake outputs |
| `just dev` | Open the pinned Nix development shell |
| `just fmt` | Format Nix files |
| `just check` | Evaluate every host, formatter, development shell and check |
| `just ci` | Check formatting, run statix and deadnix, then run `just check` |
| `just build` | Build the local configuration without activating it |
| `just switch` | Activate the local configuration |
| `just update-nix` | Refresh the regular Nixpkgs, nix-darwin and Home Manager inputs |
| `just update-flake` | Update all unlocked flake inputs |
| `just diff` | Compare Mac system generations |
| `just update` | Update flake inputs and switch on macOS, including Homebrew on Apple Silicon |

## Where to edit

| Change | File or directory |
| --- | --- |
| Host identity and enabled modules | [hosts/](hosts/README.md) |
| Flake outputs and constructors | [flake.nix](flake.nix), [lib/](lib/) |
| All hosts' tools, dotfiles and language servers | [modules/home/](modules/home/default.nix) |
| Additional Ubuntu and Apple Silicon CLIs | [dev/workstation.nix](modules/home/dev/workstation.nix) |
| Clipboard, notification, terminal and GPG integration | [platforms/](modules/home/platforms/) |
| Claude and Oh My Pi settings | [agents/](modules/home/agents/) |
| macOS system preferences and applications | [modules/darwin/](modules/darwin/default.nix), [homebrew.nix](modules/darwin/homebrew.nix) |
| GNOME preferences and native Ubuntu packages | [modules/ubuntu/](modules/ubuntu/) |

Prefer Home Manager for portable tools. Keep each native package with its
platform. To add a machine, follow the [host guide](hosts/README.md).
When adapting this configuration, change the host username and
[Git identity and signing key](modules/home/cli/git.nix). Keep credentials
and private host details out of Git.

Run `just ci` and `just build` before pushing. CI evaluates both Mac systems
and builds the Ubuntu configuration on Linux. Run a native build on each
affected Mac before switching.

## Tailscale on a second Mac

From the repository root on the **client Mac** (macOS 13+ with Homebrew), run

```sh
./scripts/setup-tailscale-client
```

`just tailscale-client` runs the same installer. It opens an existing app
or installs Homebrew’s current standalone `tailscale-app` cask. Approve the
macOS VPN configuration and sign in to the server’s tailnet. No auth key
or server state is needed. This does not run a system switch. The Apple
Silicon Homebrew configuration also retains the cask on future rebuilds.

On the server, run `./scripts/media-tailscale serve status`. From the client,
open the listed HTTPS address with `/health` appended and expect `Healthy`.
Use the same address without the path in Jellyfin. For SSH, use the DNS
name without the scheme and verify the host key against the server console.
See the [server setup and recovery guide](hosts/media-01.md).

## Intel Mac updates

The Intel Mac uses exact revisions of Nixpkgs, nix-darwin and Home Manager
in the three `-intel` inputs in `flake.nix`. These are the revisions tested
on this Mac, not the 26.05 release branch. Routine flake updates leave these
revisions in place, including for the Intel development shell and formatter.
Apple Silicon follows the regular inputs.

To pick up fixes on Intel, review and update those revisions together,
run `nix flake lock`, then test with `just build` before switching.

On Intel, `just switch` leaves Homebrew packages and taps untouched.
`just update` and `just check-updates` skip Homebrew on Intel as well.
Use `just update-brew` only when you intend to upgrade Homebrew packages
separately. New Intel installs need to provision any desired Homebrew-only
apps manually. Apple Silicon still uses the declarative Brewfile.
