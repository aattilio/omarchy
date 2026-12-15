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
