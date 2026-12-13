# Map Fn+F5 on the Samsung Galaxy Book4 NP750XGK to the standard touchpad toggle key.
if omarchy-hw-x86 && omarchy-hw-match "NP750XGK"; then
  hwdb_file=/etc/udev/hwdb.d/90-omarchy-samsung-np750xgk.hwdb
  install -Dm644 "$OMARCHY_PATH/default/udev/90-omarchy-samsung-np750xgk.hwdb" "$hwdb_file"
  systemd-hwdb update
fi
