# Apply the native package lists during just switch.
{ lib
, fetchurl
, writeText
, writeShellApplication
, apt ? [ ]
, snaps ? [ ]
, classicSnaps ? [ ]
}:
let
  tailscaleKey = fetchurl {
    url = "https://pkgs.tailscale.com/stable/ubuntu/resolute.noarmor.gpg";
    hash = "sha256-PgPazyImmMYLji+ZC4CcobPhBN4Sd2eGQoTmwijx+zk=";
  };
  keyPath = "/etc/apt/keyrings/dotfiles-tailscale.gpg";
  tailscaleRepo = writeText "tailscale.list" ''
    deb [signed-by=${keyPath}] https://pkgs.tailscale.com/stable/ubuntu resolute main
  '';
in
writeShellApplication {
  name = "ubuntu-packages";
  text = ''
    # shellcheck source=/dev/null
    source /etc/os-release
    if [[ "$ID" != ubuntu || "$VERSION_CODENAME" != resolute ]]; then
      echo "Requires Ubuntu 26.04 (resolute)." >&2
      exit 1
    fi

    # Keep the same loop syntax for empty, single-item and longer lists.
    apt_packages=(${lib.escapeShellArgs apt})
    snaps=(${lib.escapeShellArgs snaps})
    classic_snaps=(${lib.escapeShellArgs classicSnaps})

    missing=()
    for package in "''${apt_packages[@]}"; do
      if ! dpkg-query -s "$package" 2>/dev/null | grep -E '^Status: [^ ]+ ok installed$' >/dev/null; then
        missing+=("$package")
      fi
    done
    if (( ''${#missing[@]} )); then
      if [[ " ''${missing[*]} " == *" tailscale "* ]] && ! apt-cache show tailscale >/dev/null 2>&1; then
        sudo install -Dm644 ${tailscaleKey} ${keyPath}
        sudo install -Dm644 ${tailscaleRepo} /etc/apt/sources.list.d/dotfiles-tailscale.list
      fi
      sudo apt-get update
      sudo apt-get install --no-remove "''${missing[@]}"
    fi

    install_snap() {
      if ! snap list "$1" >/dev/null 2>&1; then
        sudo snap install "$@"
      fi
    }
    for package in "''${snaps[@]}"; do install_snap "$package"; done
    for package in "''${classic_snaps[@]}"; do install_snap "$package" --classic; done
  '';
}
