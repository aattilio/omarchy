#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/home/.config/alacritty" "$tmp/home/.config/ghostty" \
  "$tmp/home/.config/foot" "$tmp/home/.config/kitty" "$tmp/home/.config/omarchy" "$tmp/dots"

# Stub external commands for omarchy-font-set.
cat >"$tmp/bin/fc-list" <<'SH'
#!/bin/bash
printf '%s\n' 'B&H <Mono> "Pro" / 1'\''s'
SH
for cmd in pkill omarchy-restart-shell pgrep omarchy-hook omarchy-notification-send; do
  printf '#!/bin/bash\nexit 0\n' >"$tmp/bin/$cmd"
done
chmod +x "$tmp/bin/"*

printf 'family = "Old"\nsize = 9\n' >"$tmp/dots/alacritty.toml"
printf 'font-family = "Old"\nfont-size = 9\n' >"$tmp/dots/ghostty.conf"
printf 'font=Old:size=11\n' >"$tmp/dots/foot.ini"
printf '[font]\nbase-size = 12\n' >"$tmp/dots/shell.toml"
ln -s "$tmp/dots/alacritty.toml" "$tmp/home/.config/alacritty/alacritty.toml"
ln -s "$tmp/dots/ghostty.conf" "$tmp/home/.config/ghostty/config"
ln -s "$tmp/dots/foot.ini" "$tmp/home/.config/foot/foot.ini"
ln -s "$tmp/dots/shell.toml" "$tmp/home/.config/omarchy/shell.toml"

font_name='B&H <Mono> "Pro" / 1'\''s'
HOME="$tmp/home" PATH="$tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-font-set" "$font_name"

[[ -L "$tmp/home/.config/alacritty/alacritty.toml" && -L "$tmp/home/.config/ghostty/config" && -L "$tmp/home/.config/foot/foot.ini" ]] ||
  fail "omarchy-font-set preserves symlinked terminal configs"
grep -Fxq 'family = "B&H <Mono> \"Pro\" / 1'\''s"' "$tmp/dots/alacritty.toml" ||
  fail "omarchy-font-set escapes sed and quote chars in alacritty.toml" "$(<"$tmp/dots/alacritty.toml")"
grep -Fxq 'font-family = "B&H <Mono> \"Pro\" / 1'\''s"' "$tmp/dots/ghostty.conf" ||
  fail "omarchy-font-set escapes sed and quote chars in ghostty config" "$(<"$tmp/dots/ghostty.conf")"
grep -Fxq 'font=B&H <Mono> "Pro" / 1'\''s:size=11' "$tmp/dots/foot.ini" ||
  fail "omarchy-font-set escapes sed chars in foot.ini" "$(<"$tmp/dots/foot.ini")"
grep -Fq '<string>B&amp;H &lt;Mono&gt; &quot;Pro&quot; / 1&apos;s</string>' "$tmp/home/.config/fontconfig/fonts.conf" ||
  fail "omarchy-font-set XML-escapes fontconfig family names" "$(<"$tmp/home/.config/fontconfig/fonts.conf")"
pass "omarchy-font-set escapes special characters and preserves symlinked configs"

# qt6ct owns the Qt application font and never resolves the monospace alias, so
# a font set must reach ~/.config/qt6ct/qt6ct.conf too or Folio and the other
# Qt windows keep their own family.
mkdir -p "$tmp/home/.config/qt6ct"
printf '[General]\nfont="Old,11"\n\n[Appearance]\nstyle=Fusion\n' >"$tmp/home/.config/qt6ct/qt6ct.conf"
HOME="$tmp/home" PATH="$tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-font-set" "$font_name"
grep -Fxq 'font="B&H <Mono> \"Pro\" / 1'\''s,11"' "$tmp/home/.config/qt6ct/qt6ct.conf" ||
  fail "omarchy-font-set updates the qt6ct font and keeps its size" "$(cat "$tmp/home/.config/qt6ct/qt6ct.conf")"
grep -Fxq '[Appearance]' "$tmp/home/.config/qt6ct/qt6ct.conf" ||
  fail "omarchy-font-set keeps the rest of the qt6ct config"

printf '[Appearance]\nstyle=Fusion\n' >"$tmp/home/.config/qt6ct/qt6ct.conf"
HOME="$tmp/home" PATH="$tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-font-set" "$font_name"
grep -A1 -Fxq '[General]' "$tmp/home/.config/qt6ct/qt6ct.conf" || fail "omarchy-font-set creates a General section for qt6ct"
grep -Fxq 'font="B&H <Mono> \"Pro\" / 1'\''s,10"' "$tmp/home/.config/qt6ct/qt6ct.conf" ||
  fail "omarchy-font-set adds the qt6ct font with the default size" "$(cat "$tmp/home/.config/qt6ct/qt6ct.conf")"
pass "omarchy-font-set keeps the qt6ct font on the system family"

# Headless, as install sets a language's font, it writes the configs and signals,
# restarts and notifies nothing.
mkdir -p "$tmp/headless-bin" "$tmp/headless-home/.config/ghostty" "$tmp/headless-home/.config/kitty"
printf '#!/bin/bash\necho "Maple Mono NF CN"\n' >"$tmp/headless-bin/fc-list"
for cmd in pkill omarchy-restart-shell omarchy-hook omarchy-notification-send; do
  printf '#!/bin/bash\necho "%s $*" >>"%s"\n' "$cmd" "$tmp/headless-session.log" >"$tmp/headless-bin/$cmd"
done
chmod +x "$tmp/headless-bin/"*
printf 'font-family = "Old"\n' >"$tmp/headless-home/.config/ghostty/config"
printf 'font_family Old\n' >"$tmp/headless-home/.config/kitty/kitty.conf"
HOME="$tmp/headless-home" OMARCHY_FONT_HEADLESS=1 PATH="$tmp/headless-bin:$tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-font-set" "Maple Mono NF CN"
grep -Fxq 'font-family = "Maple Mono NF CN"' "$tmp/headless-home/.config/ghostty/config" &&
  grep -Fxq 'font_family Maple Mono NF CN' "$tmp/headless-home/.config/kitty/kitty.conf" &&
  grep -Fq '<string>Maple Mono NF CN</string>' "$tmp/headless-home/.config/fontconfig/fonts.conf" ||
  fail "a headless font set writes the terminal configs and the monospace default"
[[ ! -e $tmp/headless-session.log ]] || fail "a headless font set signals no session" "$(<"$tmp/headless-session.log")"
pass "omarchy-font-set headless writes the font and touches no session"

# The picker lists dual-width fonts (spacing 90), as Maple Mono NF CN reports,
# beside single-width ones, each once.
mkdir -p "$tmp/list-bin"
cat >"$tmp/list-bin/fc-list" <<'SH'
#!/bin/bash
[[ $2 == "-f" && $3 == '%{family[0]}\n' ]] || exit 1
case $1 in
:spacing=100) printf '%s\n' "JetBrainsMono Nerd Font" "Noto Color Emoji" "Omarchy" ;;
:spacing=90) printf '%s\n' "Maple Mono NF CN" "Maple Mono NF CN" ;;
esac
SH
chmod +x "$tmp/list-bin/fc-list"
[[ $(PATH="$tmp/list-bin:$PATH" "$ROOT/bin/omarchy-font-list") == $'JetBrainsMono Nerd Font\nMaple Mono NF CN' ]] ||
  fail "the font list offers single and dual width monospace fonts once each" "$(PATH="$tmp/list-bin:$PATH" "$ROOT/bin/omarchy-font-list")"
pass "the font list offers single and dual width monospace fonts once each"

# Treat foot as not running and provide a stable GTK fallback font for
# omarchy-display-text-size (after omarchy-font-set's pgrep=0 stub above).
printf '#!/bin/bash\nprintf "Noto Sans\\n"\n' >"$tmp/bin/fc-match"
printf '#!/bin/bash\nexit 1\n' >"$tmp/bin/pgrep"
chmod +x "$tmp/bin/fc-match" "$tmp/bin/pgrep"

HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" XDG_RUNTIME_DIR="$tmp" PATH="$tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-display-text-size" 16 >/dev/null
[[ -L "$tmp/home/.config/omarchy/shell.toml" && -L "$tmp/home/.config/alacritty/alacritty.toml" && -L "$tmp/home/.config/ghostty/config" && -L "$tmp/home/.config/foot/foot.ini" ]] ||
  fail "omarchy-display-text-size preserves symlinked configs"
grep -Fxq 'base-size = 16' "$tmp/dots/shell.toml" ||
  fail "omarchy-display-text-size writes through symlinked shell.toml" "$(<"$tmp/dots/shell.toml")"
grep -Fxq 'size = 12' "$tmp/dots/alacritty.toml" ||
  fail "omarchy-display-text-size writes through symlinked alacritty.toml" "$(<"$tmp/dots/alacritty.toml")"
grep -Fxq 'font-size = 12' "$tmp/dots/ghostty.conf" ||
  fail "omarchy-display-text-size writes through symlinked ghostty config" "$(<"$tmp/dots/ghostty.conf")"
grep -Fxq 'font=B&H <Mono> "Pro" / 1'\''s:size=12' "$tmp/dots/foot.ini" ||
  fail "omarchy-display-text-size writes through symlinked foot.ini" "$(<"$tmp/dots/foot.ini")"
grep -Fxq 'gtk-font-name=Noto Sans 15' "$tmp/home/.config/gtk-3.0/settings.ini" ||
  fail "omarchy-display-text-size scales GTK text from its baseline"
HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/.config" XDG_RUNTIME_DIR="$tmp" PATH="$tmp/bin:$ROOT/bin:$PATH" "$ROOT/bin/omarchy-display-text-size" reset >/dev/null
[[ -L "$tmp/home/.config/omarchy/shell.toml" ]] ||
  fail "omarchy-display-text-size reset preserves symlinked shell.toml"
! grep -q 'base-size' "$tmp/dots/shell.toml" ||
  fail "omarchy-display-text-size reset clears base-size in symlinked shell.toml" "$(<"$tmp/dots/shell.toml")"
grep -Fxq 'gtk-font-name=Noto Sans 11' "$tmp/home/.config/gtk-3.0/settings.ini" ||
  fail "omarchy-display-text-size reset restores the original GTK font"
pass "omarchy-display-text-size preserves symlinked shell and terminal configs"

# Clipboard helpers fail cleanly on missing --history-index value instead of looping.
for helper in omarchy-clipboard-open omarchy-clipboard-paste-text; do
  if timeout 2s "$ROOT/bin/$helper" --history-index >/dev/null 2>&1; then
    fail "$helper rejects --history-index without a value"
  else
    status=$?
    (( status != 124 )) || fail "$helper hangs when --history-index has no value"
  fi
done
pass "clipboard helpers fail cleanly when --history-index lacks a value"

cat >"$tmp/bin/wl-copy" <<SH
#!/bin/bash
cat >"$tmp/wl-copy-out"
SH
cat >"$tmp/bin/wtype" <<SH
#!/bin/bash
printf '%s\n' "\$*" >"$tmp/wtype-out"
SH
chmod +x "$tmp/bin/wl-copy" "$tmp/bin/wtype"

HOME="$tmp/home" PATH="$tmp/bin:$PATH" "$ROOT/bin/omarchy-clipboard-paste-text" "-leading-dash"
[[ $(<"$tmp/wtype-out") == "-- -leading-dash" ]] ||
  fail "omarchy-clipboard-paste-text separates leading-dash text from wtype options" "$(<"$tmp/wtype-out")"
pass "omarchy-clipboard-paste-text passes -- before typed text"

# omarchy-transcode percent-encodes file:// clipboard URIs for paths with spaces and special chars.
cat >"$tmp/bin/file" <<'SH'
#!/bin/bash
echo "image/png"
SH
cat >"$tmp/bin/magick" <<'SH'
#!/bin/bash
printf 'out' >"${@: -1}"
SH
chmod +x "$tmp/bin/file" "$tmp/bin/magick"

mkdir -p "$tmp/pics"
printf 'in' >"$tmp/pics/My Photo 100% #1.png"
HOME="$tmp/home" PATH="$tmp/bin:$ROOT/bin:$PATH" \
  "$ROOT/bin/omarchy-transcode" "$tmp/pics/My Photo 100% #1.png" jpg low >/dev/null
[[ $(<"$tmp/wl-copy-out") == "file://$tmp/pics/My%20Photo%20100%25%20%231-low.jpg" ]] ||
  fail "omarchy-transcode percent-encodes special characters in clipboard file URIs" "$(<"$tmp/wl-copy-out")"
pass "omarchy-transcode percent-encodes clipboard file URIs"
