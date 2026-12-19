#!/bin/bash

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

# --- Level 1: Git policy filter (.github/scripts/enforce-local-policy.sh) ---
repo="$scratch/repo"
mkdir -p "$repo/shell/plugins/dock" "$repo/bin" "$repo/default/hypr/apps" \
  "$repo/default/hypr/toggles" "$repo/default/uwsm/env.d" "$repo/install"
touch "$repo/shell/plugins/dock/DockWindow.qml" "$repo/bin/omarchy-dock" \
  "$repo/bin/omarchy-refresh-dock" "$repo/default/hypr/toggles/dock-glassy.lua"
printf 'o.window("foo", { float = true })\n' >"$repo/default/hypr/apps/foo.lua"
printf 'o.window("bar", { idle_inhibit = "always" })\n' >"$repo/default/hypr/windows.lua"
cat >"$repo/default/hypr/workspace-modes.lua" <<'LUA'
local function titlebars_installed()
  local file = io.open(TITLEBARS, "r")
  if not file then
    return false
  end
  file:close()
  return true
end
LUA
printf 'export OMARCHY_WORKSPACE_LAYOUTS="${OMARCHY_WORKSPACE_LAYOUTS:-dwindle,scrolling,floating}"\n' >"$repo/default/uwsm/env.d/10-omarchy"
printf 'git\ngnome-keyring\npapers\nomasecrets\nomarchy-hyprland-titlebars\nnew-upstream-app\n' >"$repo/install/omarchy-base.packages"

bash "$ROOT/.github/scripts/enforce-local-policy.sh" "$repo"

[[ ! -e $repo/shell/plugins/dock ]] || fail "dock plugin should be removed"
[[ ! -e $repo/bin/omarchy-dock ]] || fail "omarchy-dock should be removed"
[[ ! -e $repo/bin/omarchy-refresh-dock ]] || fail "omarchy-refresh-dock should be removed"
[[ ! -e $repo/default/hypr/toggles/dock-glassy.lua ]] || fail "dock toggle should be removed"
grep -q "float = false" "$repo/default/hypr/apps/foo.lua" || fail "app float rule should be neutralized"
grep -A2 '^local function titlebars_installed()' "$repo/default/hypr/workspace-modes.lua" | grep 'return false' >/dev/null || fail "compositor titlebars should stay disabled for every window"
grep -q 'o.window(".\*", { float = false })' "$repo/default/hypr/windows.lua" || fail "pure scrolling rule should be enforced"
grep -qx 'export OMARCHY_WORKSPACE_LAYOUTS="${OMARCHY_WORKSPACE_LAYOUTS:-scrolling}"' "$repo/default/uwsm/env.d/10-omarchy" || fail "OMARCHY_WORKSPACE_LAYOUTS should be pinned to scrolling"
! grep -qx "gnome-keyring" "$repo/install/omarchy-base.packages" || fail "gnome-keyring should be blocked"
! grep -qx "papers" "$repo/install/omarchy-base.packages" || fail "papers should be blocked"
! grep -qx "omarchy-hyprland-titlebars" "$repo/install/omarchy-base.packages" || fail "application titlebars should be blocked"
grep -qx "new-upstream-app" "$repo/install/omarchy-base.packages" || fail "new upstream app should be preserved"

# --- Level 2: Runtime OS enforcement (bin/omarchy-local-enforce) ---
export HOME="$scratch/home"
export XDG_STATE_HOME="$HOME/.local/state"
toggles="$XDG_STATE_HOME/omarchy/toggles/hypr"
layouts="$XDG_STATE_HOME/omarchy/workspace-layouts"
branding="$HOME/.config/omarchy/branding"
mkdir -p "$toggles" "$layouts" "$branding"

touch "$toggles/dock-glassy.lua" "$toggles/window-opaque.lua" \
  "$toggles/window-glassy.lua" "$toggles/bar-glassy.lua"
printf 'floating\n' >"$layouts/1"
printf 'dwindle\n' >"$layouts/default"
cp "$ROOT/logo.txt" "$branding/screensaver.txt"

stub_bin="$scratch/stub-bin"
mkdir -p "$stub_bin"
cat >"$stub_bin/omarchy-theme-set-glass" <<'STUB'
#!/bin/bash
exit 0
STUB
chmod +x "$stub_bin/omarchy-theme-set-glass"

PATH="$stub_bin:$ROOT/bin:$PATH" bash "$ROOT/bin/omarchy-local-enforce"

[[ ! -e $toggles/dock-glassy.lua ]] || fail "runtime dock toggle should be removed"
[[ ! -e $toggles/window-opaque.lua ]] || fail "window-opaque.lua should be removed"
[[ ! -e $toggles/window-glassy.lua ]] || fail "window-glassy.lua should be removed"
[[ ! -e $toggles/bar-glassy.lua ]] || fail "bar-glassy.lua should be removed"
[[ $(<"$layouts/1") == "scrolling" ]] || fail "floating workspace should reset to scrolling"
[[ $(<"$layouts/default") == "scrolling" ]] || fail "dwindle default should reset to scrolling"
[[ ! -s $branding/screensaver.txt ]] || fail "the default extended Omarchy logo should be removed from the screensaver"

pass "local two-level sync and runtime enforcement work"
