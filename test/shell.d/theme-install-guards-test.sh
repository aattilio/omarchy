#!/bin/bash

set -euo pipefail

# omarchy-theme-install feeds a pasted URL to git and a name derived from it to
# rm, and omarchy-theme-remove feeds its argument to rm. Both are exercised here
# with git and the themes directory stubbed, so a guard that stopped working
# shows up as a clone or a removal that should never have been reached.

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
mkdir -p "$mock_bin"

cat >"$mock_bin/git" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$OMARCHY_TEST_GIT_CALLS"
[[ ${OMARCHY_TEST_GIT_FAIL:-0} != 1 ]] || exit 1
if [[ $1 == "clone" ]]; then
  mkdir -p "${*: -1}"
  printf 'replacement\n' >"${*: -1}/replacement.toml"
fi
exit 0
SH

cat >"$mock_bin/gum" <<'SH'
#!/bin/bash
exit 1
SH

for command in omarchy-theme-set omarchy-notification-send omarchy-menu-select; do
  printf '#!/bin/bash\nprintf "%%s\\n" "$*" >>"$OMARCHY_TEST_THEME_CALLS"\n[[ ${OMARCHY_TEST_THEME_FAIL:-0} != 1 ]] || exit 1\nexit 0\n' >"$mock_bin/$command"
done

chmod +x "$mock_bin"/*

git_calls="$test_tmp/git-calls"
theme_calls="$test_tmp/theme-calls"

install_theme() {
  : >"$git_calls"
  : >"$theme_calls"

  HOME="$test_tmp/home" PATH="${2-$mock_bin:$ROOT/bin:$PATH}" \
    OMARCHY_TEST_GIT_CALLS="$git_calls" OMARCHY_TEST_THEME_CALLS="$theme_calls" \
    OMARCHY_TEST_GIT_FAIL="${OMARCHY_TEST_GIT_FAIL:-0}" \
    OMARCHY_TEST_THEME_FAIL="${OMARCHY_TEST_THEME_FAIL:-0}" \
    bash "$ROOT/bin/omarchy-theme-install" "$1" >"$test_tmp/out" 2>&1 || return $?
}

mkdir -p "$test_tmp/home/.config/omarchy/themes"

# A URL git would read as an option or as a remote helper to run.
for url in "-x" "--upload-pack=touch /tmp/pwned" "ext::sh -c id" "fd::0,1"; do
  if install_theme "$url"; then
    fail "omarchy-theme-install refuses the URL '$url'"
  fi

  [[ ! -s $git_calls ]] || fail "omarchy-theme-install refuses '$url' before running git" "$(cat "$git_calls")"
done

pass "a URL that names a git option or a transport helper never reaches git"

# git resolves git-remote-<scheme> for any scheme it does not implement itself,
# so the `://` spelling of a helper has to be refused as well as the `::` one.
for url in "ext://sh -c id" "fd://17" "gcrypt://example.com/x"; do
  if install_theme "$url"; then
    fail "omarchy-theme-install refuses the URL '$url'"
  fi

  [[ ! -s $git_calls ]] || fail "omarchy-theme-install refuses '$url' before running git" "$(cat "$git_calls")"
done

pass "a URL naming a transport git does not implement never reaches git"

# The checker is a separate command, so its absence has to refuse the URL rather
# than wave it through to git. Installed machines carry the packaged checker in
# /usr/bin, so absence is simulated by shadowing it with a stub that reports
# command-not-found instead of thinning the PATH.
missing_checker_bin="$test_tmp/missing-checker-bin"
mkdir -p "$missing_checker_bin"
printf '#!/bin/bash\nexit 127\n' >"$missing_checker_bin/omarchy-git-url-check"
chmod +x "$missing_checker_bin/omarchy-git-url-check"

if install_theme "https://github.com/example/omarchy-cool-theme.git" "$missing_checker_bin:$mock_bin:$ROOT/bin:$PATH"; then
  fail "omarchy-theme-install refuses a URL it cannot check"
fi

[[ ! -s $git_calls ]] ||
  fail "omarchy-theme-install refuses an unchecked URL before running git" "$(cat "$git_calls")"

pass "a missing url checker refuses the URL instead of cloning it"

# A URL whose derived name would escape the themes directory.
for url in "https://example.com/..git" "https://example.com/.git"; do
  if install_theme "$url"; then
    fail "omarchy-theme-install refuses the derived name from '$url'"
  fi

  [[ ! -s $git_calls ]] || fail "omarchy-theme-install refuses '$url' before running git" "$(cat "$git_calls")"
done

pass "a URL whose name would climb out of the themes directory never reaches git"

# The derived name outlives the clone: it is the theme's directory name, and
# Appearance > Unlock builds a command line out of the name the picker returned. A
# repo whose name carries shell syntax would hand that picker its own command,
# so the name is refused here rather than quoted at each place it lands.
for url in \
  "https://example.com/omarchy-a';id;'b-theme.git" \
  'https://example.com/a$(id).git' \
  'https://example.com/a`id`.git' \
  "https://example.com/a b.git" \
  "https://example.com/-a.git"; do
  if install_theme "$url"; then
    fail "omarchy-theme-install refuses the derived name from '$url'"
  fi

  [[ ! -s $git_calls ]] || fail "omarchy-theme-install refuses '$url' before running git" "$(cat "$git_calls")"
done

pass "a URL whose name would be shell syntax never reaches git"

# And the check is an allowlist, so the punctuation a real theme name uses has
# to keep working.
install_theme "https://github.com/example/omarchy-tokyo_night.2-theme.git" ||
  fail "omarchy-theme-install accepts the punctuation a theme name uses"
grep -Fq "/themes/.tokyo_night.2." "$git_calls" ||
  fail "omarchy-theme-install derives a name carrying an underscore and a dot" "$(cat "$git_calls")"

pass "a theme name may still hold an underscore, a dot, and a dash"

# A plus is neither path-climb nor shell syntax, and a leading underscore is
# neither the `..` climb nor the dash that reads as an option, so the allowlist
# keeps both rather than stranding a repo that names itself with them.
install_theme "https://github.com/example/omarchy-c++-theme.git" ||
  fail "omarchy-theme-install accepts a name holding a plus"
grep -Fq "/themes/.c++." "$git_calls" ||
  fail "omarchy-theme-install derives a name carrying a plus" "$(cat "$git_calls")"

install_theme "https://github.com/example/_private.git" ||
  fail "omarchy-theme-install accepts a name starting with an underscore"
grep -Fq "/themes/._private." "$git_calls" ||
  fail "omarchy-theme-install derives a name starting with an underscore" "$(cat "$git_calls")"

pass "a plus and a leading underscore are still usable theme names"

# git reads a colon before any slash as the scp-style separator, so the path
# after it does not have to hold one. Without that reading, the whole URL becomes
# the theme name and the allowlist above refuses a repo that clones fine.
install_theme "git@example.com:omarchy-blue-theme.git" ||
  fail "omarchy-theme-install accepts a home-relative scp-style URL"
grep -Fq "/themes/.blue." "$git_calls" ||
  fail "omarchy-theme-install names the theme after the repo, not the whole URL" "$(cat "$git_calls")"

# A colon that is part of a local path, not an scp separator, keeps its prefix.
install_theme "/srv/git:mirrors/omarchy-blue-theme.git" ||
  fail "omarchy-theme-install accepts a local path holding a colon"
grep -Fq "/themes/.blue." "$git_calls" ||
  fail "omarchy-theme-install reads a colon after a slash as part of the path" "$(cat "$git_calls")"

pass "an scp-style URL with no slash after the colon still names the theme"

# The allowlist is a bracket range, and a range follows the locale's collation
# rather than ASCII: under en_US.UTF-8 an unpinned `[a-z]` takes in `é`, so the
# same URL would install on one desktop and be refused on the next.
if locale -a 2>/dev/null | grep -qix 'en_US.utf-\?8'; then
  for locale_name in C en_US.UTF-8; do
    if LC_ALL=$locale_name install_theme "https://github.com/example/omarchy-café-theme.git"; then
      fail "omarchy-theme-install refuses a non-ASCII theme name under LC_ALL=$locale_name" "$(cat "$git_calls")"
    fi

    [[ ! -s $git_calls ]] ||
      fail "omarchy-theme-install refuses a non-ASCII name before running git" "$(cat "$git_calls")"
  done

  pass "the accepted set does not move with the desktop's locale"
else
  skip "no en_US.UTF-8 locale; skipping the locale-pinning check"
fi

# basename reads a leading dash as an option once the scp-style prefix is gone.
install_theme "host:-s/foo.git" || fail "omarchy-theme-install accepts a normal scp-style URL"
grep -Fq -- "-- host:-s/foo.git" "$git_calls" || fail "omarchy-theme-install passes the URL after --" "$(cat "$git_calls")"
grep -Fq "/themes/.foo." "$git_calls" || fail "omarchy-theme-install derives 'foo', not '.git'" "$(cat "$git_calls")"

pass "a dash inside the path does not become a basename option"

# And the ordinary case still works.
install_theme "https://github.com/example/omarchy-cool-theme.git" || fail "omarchy-theme-install clones a normal URL"
grep -Fq "/themes/.cool." "$git_calls" || fail "omarchy-theme-install derives the theme name" "$(cat "$git_calls")"
grep -Fxq "cool" "$theme_calls" || fail "omarchy-theme-install applies the theme it installed" "$(cat "$theme_calls")"

pass "an ordinary theme URL still clones and applies"

# A failed replacement clone must not delete an installed theme or its local
# edits before a usable replacement has been fetched.
existing_theme="$test_tmp/home/.config/omarchy/themes/cool"
rm -rf -- "$existing_theme"
mkdir -p "$existing_theme"
printf 'user customization\n' >"$existing_theme/user.toml"
if OMARCHY_TEST_GIT_FAIL=1 install_theme "https://github.com/example/omarchy-cool-theme.git"; then
  fail "omarchy-theme-install reports a failed replacement clone"
fi
[[ -f $existing_theme/user.toml ]] || fail "a failed replacement clone preserves the installed theme and user edits"
[[ -z $(find "$test_tmp/home/.config/omarchy/themes" -maxdepth 1 -type d \( -name '.cool.*' -o -name '.cool.backup.*' \) -print -quit) ]] ||
  fail "a failed replacement clone leaves no staging or backup directories"
pass "a failed replacement clone preserves the installed theme and user edits"

if OMARCHY_TEST_THEME_FAIL=1 install_theme "https://github.com/example/omarchy-cool-theme.git"; then
  fail "omarchy-theme-install reports a failed theme application"
fi
[[ -f $existing_theme/user.toml ]] || fail "a failed theme application restores the previous theme and user edits"
[[ ! -e $test_tmp/home/.config/omarchy/themes/cool/replacement.toml ]] ||
  fail "a failed theme application removes the incomplete replacement"
[[ -z $(find "$test_tmp/home/.config/omarchy/themes" -maxdepth 1 -type d \( -name '.cool.*' -o -name '.cool.backup.*' \) -print -quit) ]] ||
  fail "a failed theme application leaves no staging or backup directories"
pass "a failed theme application restores the previous theme and user edits"

# omarchy-theme-remove joins its argument into the path it deletes.
remove_theme() {
  : >"$theme_calls"

  HOME="$test_tmp/home" OMARCHY_PATH="$ROOT" PATH="$mock_bin:$PATH" OMARCHY_TEST_THEME_CALLS="$theme_calls" \
    bash "$ROOT/bin/omarchy-theme-remove" "$@" >"$test_tmp/out" 2>&1 || return $?
}

canary="$test_tmp/home/.config/omarchy/canary"
printf 'still here\n' >"$canary"

for name in ".." "." "../../evil" ".git"; do
  if remove_theme "$name"; then
    fail "omarchy-theme-remove refuses the theme name '$name'"
  fi

  [[ -f $canary ]] || fail "omarchy-theme-remove refuses '$name' before removing anything"
done

pass "a theme name cannot climb out of the themes directory on the way to rm"

# The name omarchy-theme-list shows finds the folder, and the exact folder name the menu passes still does.
mkdir -p "$test_tmp/home/.config/omarchy/themes/my-theme" "$test_tmp/home/.config/omarchy/themes/Walk Handmade Theme"
remove_theme "My Theme" || fail "omarchy-theme-remove removes my-theme by its listed name" "$(cat "$test_tmp/out")"
remove_theme "Walk Handmade Theme" || fail "omarchy-theme-remove removes a folder by its exact name" "$(cat "$test_tmp/out")"
[[ ! -e $test_tmp/home/.config/omarchy/themes/my-theme && ! -e "$test_tmp/home/.config/omarchy/themes/Walk Handmade Theme" ]] ||
  fail "omarchy-theme-remove deletes the folders it named"

cat >"$mock_bin/omarchy-menu-images" <<'EOF'
#!/bin/bash
find "${@: -1}" -maxdepth 1 \( -type l -o -type f \) -printf '%f\n'
EOF
chmod +x "$mock_bin/omarchy-menu-images"

preview_names() {
  HOME="$test_tmp/home" XDG_CACHE_HOME="$test_tmp/cache" OMARCHY_PATH="$ROOT" PATH="$mock_bin:$ROOT/bin:$PATH" \
    bash "$ROOT/bin/omarchy-theme-switcher" --print-rows
}

preview_names | grep -Eq '^tokyo-night\.' || fail "a bundled theme initially appears in the picker"
remove_theme "Tokyo Night" || fail "a bundled theme can be hidden" "$(cat "$test_tmp/out")"
if HOME="$test_tmp/home" OMARCHY_PATH="$ROOT" bash "$ROOT/bin/omarchy-theme-list" | grep -Fxq "Tokyo Night"; then
  fail "a hidden bundled theme is still listed"
fi
if preview_names | grep -Eq '^tokyo-night\.'; then
  fail "the picker still shows a cached preview for the hidden theme"
fi
[[ -d $ROOT/themes/tokyo-night ]] || fail "hiding a theme must preserve the packaged files"
mkdir -p "$test_tmp/home/.local/state/omarchy/current"
printf 'tokyo-night\n' >"$test_tmp/home/.local/state/omarchy/current/theme.name"
remove_theme --restore "Tokyo Night" || fail "a bundled theme can be restored"
HOME="$test_tmp/home" OMARCHY_PATH="$ROOT" bash "$ROOT/bin/omarchy-theme-list" | grep -Fxq "Tokyo Night" ||
  fail "a restored bundled theme is missing from the list"
preview_names | grep -Eq '^tokyo-night\.' || fail "a restored bundled theme is missing from the picker"
pass "a bundled theme can be hidden and restored without changing its files"

printf 'tokyo-night\n' >"$test_tmp/home/.local/state/omarchy/current/theme.name"
personal_theme_folders=$(HOME="$test_tmp/home" OMARCHY_PATH="$ROOT" bash "$ROOT/bin/omarchy-theme-list" --folders)
grep -Fxq tokyo-night <<<"$personal_theme_folders" || fail "the local picker keeps the active theme"
grep -Fxq starship <<<"$personal_theme_folders" || fail "the local picker keeps Starship available after switching themes"
grep -Fxq retro-82 <<<"$personal_theme_folders" || fail "the local picker keeps Retro 82"
grep -Fxq everforest <<<"$personal_theme_folders" || fail "the local picker keeps Everforest"
! grep -Fxq gruvbox <<<"$personal_theme_folders" || fail "the local picker hides other bundled themes"
printf 'everforest\n' >"$test_tmp/home/.local/state/omarchy/current/theme.name"
personal_theme_folders=$(HOME="$test_tmp/home" OMARCHY_PATH="$ROOT" bash "$ROOT/bin/omarchy-theme-list" --folders)
grep -Fxq starship <<<"$personal_theme_folders" || fail "Starship remains selectable when Everforest is active"
pass "the local picker keeps Starship, Retro 82, and Everforest selectable"

# The image-based theme picker still needs a removable row when an otherwise
# valid theme has no preview or background image. A theme with a colors.toml
# gets its palette rendered as the preview instead; only a theme without one
# falls back to the neutral artwork.
switcher_root="$test_tmp/switcher-omarchy"
switcher_home="$test_tmp/switcher-home"
switcher_cache="$test_tmp/switcher-cache"
mkdir -p "$switcher_root/themes" "$switcher_root/default/omarchy" \
  "$switcher_home/.config/omarchy/themes/colors-only" "$switcher_home/.config/omarchy/themes/artwork-only/backgrounds"
ln -s "$ROOT/default/omarchy/theme-preview.png" "$switcher_root/default/omarchy/theme-preview.png"
printf 'accent = "#88c0a0"\nbackground = "#101418"\nforeground = "#eceff4"\nred = "#bf616a"\nyellow = "#ebcb8b"\ngreen = "#a3be8c"\ncyan = "#88c0d0"\nblue = "#81a1c1"\nmagenta = "#b48ead"\n' >"$switcher_home/.config/omarchy/themes/colors-only/colors.toml"
cp "$ROOT/default/omarchy/theme-preview.png" "$switcher_home/.config/omarchy/themes/artwork-only/preview.png"
theme_rows=$(HOME="$switcher_home" OMARCHY_PATH="$switcher_root" XDG_CACHE_HOME="$switcher_cache" PATH="$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-theme-switcher" --print-rows) || fail "theme switcher lists an image-free user theme"
rendered_row="$switcher_cache/omarchy/theme-selector/previews/colors-only.png"
grep -Fq "$rendered_row" <<<"$theme_rows" || fail "image-free user theme appears in the removal picker" "$theme_rows"
[[ -f $rendered_row && ! -L $rendered_row && $(identify -format '%wx%h' "$rendered_row") == "480x270" ]] ||
  fail "a colors-only theme previews its rendered palette" "$(ls -la "$rendered_row" 2>&1)"
[[ $(readlink -f "$switcher_cache/omarchy/theme-selector/previews/artwork-only.png") == "$switcher_home/.config/omarchy/themes/artwork-only/preview.png" ]] ||
  fail "a theme without colors.toml still previews its shipped artwork"

pass "an image-free user theme remains visible in the removal picker"

# A blank theme-list row after all themes are hidden must not become a
# nameless card backed by the generic fallback preview.
empty_theme_cache="$test_tmp/empty-theme-cache"
empty_theme_home="$test_tmp/empty-theme-home"
empty_theme_omarchy="$test_tmp/empty-theme-omarchy"
empty_theme_bin="$test_tmp/empty-theme-bin"
mkdir -p "$empty_theme_home/.config/omarchy/themes" "$empty_theme_omarchy/themes" \
  "$empty_theme_omarchy/default/omarchy" "$empty_theme_bin"
ln -s "$ROOT/default/omarchy/theme-preview.png" "$empty_theme_omarchy/default/omarchy/theme-preview.png"
printf '#!/bin/bash\nprintf "\\n"\n' >"$empty_theme_bin/omarchy-theme-list"
cat >"$empty_theme_bin/omarchy-menu-images" <<'SH'
#!/bin/bash
for argument in "$@"; do
  preview_dir="$argument"
done
find "$preview_dir" -maxdepth 1 -type l -printf '%f\n'
SH
chmod +x "$empty_theme_bin/omarchy-theme-list" "$empty_theme_bin/omarchy-menu-images"
empty_theme_rows=$(HOME="$empty_theme_home" OMARCHY_PATH="$empty_theme_omarchy" PATH="$empty_theme_bin:$ROOT/bin:$PATH" \
  XDG_CACHE_HOME="$empty_theme_cache" "$ROOT/bin/omarchy-theme-switcher" --print-rows)
[[ -z $empty_theme_rows && ! -L $empty_theme_cache/omarchy/theme-selector/previews/.png ]] ||
  fail "the theme selector skips blank theme names" "rows=$empty_theme_rows"
pass "the theme selector skips blank theme names"
