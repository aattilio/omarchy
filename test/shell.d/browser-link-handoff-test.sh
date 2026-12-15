#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
applications="$test_tmp/data/applications"
mkdir -p "$mock_bin" "$applications" "$test_tmp/config" "$test_tmp/system/applications" "$test_tmp/home"

export HOME="$test_tmp/home"
export XDG_CONFIG_HOME="$test_tmp/config"
export XDG_CONFIG_DIRS="$test_tmp/etc"
export XDG_DATA_HOME="$test_tmp/data"
export XDG_DATA_DIRS="$test_tmp/system"
export XDG_CURRENT_DESKTOP=Hyprland
export PATH="$mock_bin:$ROOT/bin:$PATH"
unset BROWSER

for command in chromium firefox omarchy-notification-send update-desktop-database; do
  printf '#!/bin/bash\n' >"$mock_bin/$command"
done
chmod +x "$mock_bin"/*

for browser in chromium firefox; do
  printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s %%U\nMimeType=x-scheme-handler/http;x-scheme-handler/https;text/html;\n' \
    "$browser" "$browser" >"$test_tmp/system/applications/$browser.desktop"
done

cp "$ROOT/applications/omarchy-browser.desktop" "$applications/"
cp "$ROOT/config/hyprland-mimeapps.list" "$XDG_CONFIG_HOME/"

grep -qxF "Exec=omarchy-launch-browser %U" "$applications/omarchy-browser.desktop" ||
  fail "the link entry opens links through omarchy-launch-browser"
pass "the link entry opens links through omarchy-launch-browser"

omarchy-default-browser firefox || fail "setting the default browser succeeds behind the link entry"
grep -qxF "x-scheme-handler/https=firefox.desktop" "$XDG_CONFIG_HOME/mimeapps.list" ||
  fail "setting the default browser records it in mimeapps.list" "$(cat "$XDG_CONFIG_HOME/mimeapps.list")"
[[ $(omarchy-cmd-default-browser) == "firefox.desktop" ]] ||
  fail "the default browser is the one behind the link entry" "actual: $(omarchy-cmd-default-browser)"
[[ $(omarchy-default-browser) == "firefox" ]] || fail "the default browser reads back by name"
pass "setting the default browser keeps the link entry in front of it"

[[ $(xdg-mime query default x-scheme-handler/https) == "omarchy-browser.desktop" ]] ||
  fail "xdg-open sends links to the link entry"
if command -v gio >/dev/null; then
  gio_default=$(gio mime x-scheme-handler/https)
  gio_default=${gio_default%%$'\n'*}
  [[ $gio_default == *"omarchy-browser.desktop"* ]] ||
    fail "the desktop portal sends links to the link entry" "$gio_default"
fi
pass "xdg-open and the desktop portal send links to the link entry"

omarchy-default-browser chromium || fail "changing the default browser succeeds behind the link entry"
[[ $(omarchy-cmd-default-browser) == "chromium.desktop" ]] || fail "a change of default browser takes effect"
pass "a change of default browser takes effect"

rm "$XDG_CONFIG_HOME/mimeapps.list"
[[ $(omarchy-cmd-default-browser) != "omarchy-browser.desktop" ]] ||
  fail "the link entry is never taken for the browser, which would launch itself"
pass "the link entry is never taken for the browser"

# An upload is a portal OpenFile call: the check must name the broken link.
portal_config="$XDG_CONFIG_HOME/xdg-desktop-portal/hyprland-portals.conf"
mkdir -p "${portal_config%/*}" "$XDG_DATA_HOME/xdg-desktop-portal/portals"
printf '[preferred]\ndefault=hyprland;gtk\norg.freedesktop.impl.portal.FileChooser=gtk;folio\n' >"$portal_config"
printf '[portal]\nDBusName=org.freedesktop.impl.portal.desktop.gtk\nInterfaces=org.freedesktop.impl.portal.FileChooser;\n' >"$XDG_DATA_HOME/xdg-desktop-portal/portals/gtk.portal"
printf '#!/bin/bash\nexit 0\n' >"$mock_bin/systemctl"
cat >"$mock_bin/busctl" <<'SH'
#!/bin/bash
printf '.OpenFile  method osssa{sv} -            -\n'
SH
printf '#!/bin/bash\nexit 0\n' >"$mock_bin/journalctl"
chmod +x "$mock_bin/systemctl" "$mock_bin/busctl" "$mock_bin/journalctl"

check_output=$(omarchy-upload-check)
[[ $check_output == *"ok - file chooser backends, in order: gtk folio"* ]] ||
  fail "the upload check reads the configured backends in order" "$check_output"
[[ $check_output == *"ok - gtk implements the FileChooser portal"* ]] ||
  fail "the upload check finds the backend's portal file" "$check_output"
[[ $check_output == *"ok - org.freedesktop.impl.portal.desktop.gtk exposes OpenFile on D-Bus"* ]] ||
  fail "the upload check verifies OpenFile on D-Bus" "$check_output"
pass "the upload check follows the whole file chooser chain"

mv "$XDG_DATA_HOME/xdg-desktop-portal/portals/gtk.portal" "$test_tmp/gtk.portal.saved"
check_output=$(omarchy-upload-check)
[[ $check_output == *"fail - none of the configured backends implements FileChooser"* ]] ||
  fail "a missing file chooser backend is named" "$check_output"
pass "a missing file chooser backend is named"
