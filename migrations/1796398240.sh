echo "Replace GNOME keyring, Disks, and Papers with Omarchy's C++ apps"

# Add Omasecrets before removing gnome-keyring. Its startup prompt discovers
# configured Rosec vaults and reuses their existing primary vault and password.
omarchy-pkg-add omadoc omadisk omasecrets

user_mimeapps_lists=(
  "${XDG_CONFIG_HOME:-$HOME/.config}/hyprland-mimeapps.list"
  "${XDG_CONFIG_HOME:-$HOME/.config}/mimeapps.list"
  "${XDG_DATA_HOME:-$HOME/.local/share}/applications/mimeapps.list"
)
for user_mimeapps in "${user_mimeapps_lists[@]}"; do
  if [[ -f $user_mimeapps ]]; then
    sed --follow-symlinks -i \
      -e 's/org\.gnome\.Papers\.desktop/omadoc.desktop/g' \
      -e 's/org\.gnome\.Evince\.desktop/omadoc.desktop/g' \
      "$user_mimeapps"
  fi
done

omarchy-pkg-drop gnome-disk-utility papers gnome-keyring
