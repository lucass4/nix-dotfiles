# Exercise the built generation without activating it or touching the user's home.
set -euo pipefail
export HOME="$TMPDIR/home"
export XDG_CONFIG_HOME="$generation/home-files/.config"
export PATH="$generation/home-path/bin:$PATH"
mkdir -p "$HOME"

test -x "$generation/home-path/bin/wl-copy"
test -x "$generation/home-path/bin/notify-send"
test -x "$generation/home-path/bin/agy"
test ! -e "$generation/home-path/bin/gemini"
grep -F 'copy-pipe-and-cancel "wl-copy"' "$XDG_CONFIG_HOME/tmux/tmux.conf"
if grep -q 'macos-option-as-alt' "$XDG_CONFIG_HOME/ghostty/config"; then
  echo "Unexpected macOS Ghostty setting on Ubuntu" >&2
  exit 1
fi

hx --health > health
grep -F 'System clipboard provider: wayland' health
hx --health terraform > terraform-health
for feature in Highlight Textobject Indent; do
  grep -E "^$feature queries: .*✓" terraform-health
done

# Extract only the notification functions so no interactive startup hooks run.
rc="$generation/home-files/.zshrc"
zsh -n "$rc"
sed -n '/^__terminal_notify()/,/^}/p; /^function notify()/,/^}/p' "$rc" > notify.zsh
cat >> notify.zsh <<'ZSH'
function notify-send() { print -r -- "$@" }
true
notify done
false
notify failed
ZSH
zsh -f notify.zsh > notifications
grep -Fx 'Terminal ✓ done' notifications
grep -Fx 'Terminal ✗ failed (exit 1)' notifications

touch "$out"
