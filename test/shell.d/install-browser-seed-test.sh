#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

# Brave Origin opens two first-run windows over a fresh desktop (the Origin
# startup dialog and the Brave welcome page) that ignore Chromium's First Run
# sentinel and --no-first-run. The installer seeds the two prefs that gate
# them; the VM acceptance suite fails on any regression here.

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
home="$test_tmp/home"
mkdir -p "$mock_bin" "$home"

for command in omarchy-pkg-aur-add omarchy-theme-set-browser \
  omarchy-lifecycle-dispatch omarchy-install-chromium-copy-url \
  omarchy-install-chromium-ytdlp sudo; do
  printf '#!/bin/bash\nexit 0\n' >"$mock_bin/$command"
done
chmod +x "$mock_bin"/*

export HOME=$home
export PATH=$mock_bin:$PATH

"$OMARCHY_PATH/bin/omarchy-install-browser" brave-origin >/dev/null

profile_dir=$home/.config/BraveSoftware/Brave-Origin

[[ -e "$profile_dir/First Run" ]] ||
  fail "brave-origin install seeds the First Run sentinel"
jq -e '.brave.has_seen_brave_welcome_page == true' \
  "$profile_dir/Default/Preferences" >/dev/null ||
  fail "brave-origin install seeds the welcome-page pref"
jq -e '.brave.origin.free_tier_accepted == true' \
  "$profile_dir/Local State" >/dev/null ||
  fail "brave-origin install seeds the free-tier pref"

# The title-bar seeding ran first; both seeds merged into its Preferences.
jq -e '.browser.custom_chrome_frame == false' \
  "$profile_dir/Default/Preferences" >/dev/null ||
  fail "brave-origin seeding keeps the title-bar seed"

# A profile the browser already ran owns its state: nothing is rewritten.
printf '{"kept":true}\n' >"$profile_dir/Local State"
printf '{"brave":{"has_seen_brave_welcome_page":false}}\n' \
  >"$profile_dir/Default/Preferences"
"$OMARCHY_PATH/bin/omarchy-install-browser" brave-origin >/dev/null
grep -q '"kept":true' "$profile_dir/Local State" ||
  fail "seeding skips a profile the browser already owns"
grep -q '"has_seen_brave_welcome_page":false' \
  "$profile_dir/Default/Preferences" ||
  fail "seeding skips rewriting an owned Preferences"

pass "brave-origin install seeds the first-run prefs on a fresh profile only"
