echo "Keep a GTK file chooser fallback for browser uploads"

portal_config="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal/hyprland-portals.conf"

# Only Omarchy's own portal config: a user's portals.conf and their explicit
# choice of backends stay as they are.
if [[ ! -f $portal_config ]]; then
  echo "No Omarchy portal config, skipping..."
  exit 0
fi

choice=$(grep -m1 '^org\.freedesktop\.impl\.portal\.FileChooser=' "$portal_config" 2>/dev/null || true)
if [[ -z $choice ]]; then
  echo "No file chooser preference, skipping..."
  exit 0
fi
backends=${choice#*=}
case $backends in
  gtk* | *';gtk'*) echo "File chooser already has a GTK fallback, skipping..." ; exit 0 ;;
esac

# folio owns the dialog on desktops where it is installed; GTK is the backend
# browsers have always used for Open and Save. Keep the chosen order and add
# GTK last so an upload still opens a dialog where folio is unavailable.
sed --follow-symlinks -i "s|^org\.freedesktop\.impl\.portal\.FileChooser=.*|org.freedesktop.impl.portal.FileChooser=$backends;gtk|" "$portal_config"

if systemctl --user is-active --quiet xdg-desktop-portal.service 2>/dev/null; then
  if ! systemctl --user restart xdg-desktop-portal.service; then
    echo "Failed to restart xdg-desktop-portal" >&2
  fi
fi
