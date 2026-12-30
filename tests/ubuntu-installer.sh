# Run the generated installer with a fake OS and package database inside the Nix sandbox.
set -euo pipefail
substitute "$installer/bin/ubuntu-packages" ./install.sh \
  --replace-fail 'source /etc/os-release' 'source ./os-release'

function dpkg-query() {
  if [[ "$2" == ghostty && ! -f apt-installed ]]; then return 1; fi
  echo 'Status: install ok installed'
}
function snap() {
  case "$2" in
    spotify|code) [[ -f "$2-installed" ]] ;;
    firefox) return 0 ;;
    *) return 1 ;;
  esac
}
function sudo() {
  echo "$*" >> actions
  case "$*" in
    'apt-get update') ;;
    'apt-get install --no-remove ghostty') touch apt-installed ;;
    'snap install spotify') touch spotify-installed ;;
    'snap install code --classic')
      if [[ -f fail-snap ]]; then return 42; fi
      touch code-installed ;;
    *) echo "Unexpected action: $*" >&2; return 1 ;;
  esac
}
export -f dpkg-query snap sudo

# Refuse unsupported releases before attempting any installations.
printf 'ID=ubuntu\nVERSION_CODENAME=noble\n' > os-release
if bash ./install.sh; then exit 1; fi
test ! -e actions

# A failed snap should fail the recipe. Retrying must skip the completed APT work.
printf 'ID=ubuntu\nVERSION_CODENAME=resolute\n' > os-release
touch fail-snap
status=0
bash ./install.sh || status=$?
test "$status" = 42
diff -u - actions <<'EXPECTED'
apt-get update
apt-get install --no-remove ghostty
snap install spotify
snap install code --classic
EXPECTED
unlink fail-snap
: > actions
bash ./install.sh
test "$(cat actions)" = 'snap install code --classic'
: > actions
bash ./install.sh
test ! -s actions

touch "$out"
