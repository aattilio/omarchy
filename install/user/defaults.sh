#!/bin/bash

# Local defaults follow the maintainer's machine: Zed edits, kitty runs the
# terminal, Brave Origin browses. Terminal and browser resolve from the
# installed desktop entries and mimeapps.list, but the editor default is
# stored state, and upstream's fallback is Plain — which local does not ship.
# Seed Zed when it is installed; omarchy-launch-editor falls back to nvim
# where Zed is not (aarch64 has no build upstream).

set -euo pipefail

if omarchy-cmd-present zeditor; then
  defaults_dir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/defaults"
  mkdir -p "$defaults_dir"
  [[ -e $defaults_dir/editor ]] || printf 'zeditor\n' >"$defaults_dir/editor"
fi

# Brave Origin browses. Nothing in the install writes the user's mimeapps.list:
# without this seed the packaged fallback (still google-chrome) wins, on
# machines that do not even carry Chrome. --install keeps the browser command
# non-interactive and lays down the bundled extensions' flags with it. Skipped
# where Brave Origin has no build (aarch64).
if omarchy-cmd-present brave-origin; then
  omarchy-default-browser --install brave-origin >/dev/null 2>&1 || true
fi

# omazed keeps Zed on the system theme. Its hooks must exist before the first
# theme change is missed, so the setup runs here, once: theme.sh has already
# selected the theme, and omazed set syncs Zed to it on this first run.
if omarchy-cmd-present omazed && [[ ! -e ~/.local/share/omazed/initialized ]]; then
  omazed setup || true
fi
