echo "Making the Qt apps follow the system font"

# omarchy font set writes the monospace alias to fontconfig, and the shell and
# terminals read it from there, but Qt apps under qt6ct never resolve that
# alias: qt6ct owns the Qt application font, and with none configured Qt falls
# back to its own default family. That is how Folio and the other Qt windows
# drifted from JetBrains while everything else followed. omarchy-font-set now
# keeps qt6ct in step; this migration catches installs whose font was set
# before that fix existed.

conf="$HOME/.config/qt6ct/qt6ct.conf"

if grep -q '^font=' "$conf" 2>/dev/null; then
  echo "qt6ct already declares a font"
  exit 0
fi

mkdir -p "$(dirname "$conf")"
if [[ ! -f $conf ]]; then
  printf '[General]\n' >"$conf"
fi

font="$("$OMARCHY_PATH/bin/omarchy-font-current" 2>/dev/null || true)"
if [[ -z $font ]]; then
  font="JetBrainsMono Nerd Font"
fi

size="$(sed -n 's/^font="[^,]*,\([0-9][0-9]*\).*/\1/p' "$conf" | head -1)"
[[ -n $size ]] || size=10

if grep -qx '\[General\]' "$conf"; then
  QT6CT_ENTRY="font=\"$font,$size\"" \
    awk '!inserted && $0 == "[General]" { print; print ENVIRON["QT6CT_ENTRY"]; inserted = 1; next } { print }' \
    "$conf" >"$conf.new" && mv "$conf.new" "$conf"
else
  printf '\n[General]\nfont="%s,%s"\n' "$font" "$size" >>"$conf"
fi

# Running Qt apps, including the Folio portal backend, read the font at
# startup. The portal restarts transparently, so the next file dialog already
# opens with the family the rest of the desktop uses.
if systemctl --user is-active --quiet xdg-desktop-portal.service; then
  systemctl --user restart xdg-desktop-portal.service
fi
