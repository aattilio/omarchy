#!/bin/bash

# VM-only: exercises the shared setup command and real composition for every
# shipped engine. Restore the profile, shortcut settings, and font preference.
set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

selection=$(omarchy-input-method status)
initial_method=$(jq -r .installed_method <<< "$selection")
initial_layout=$(jq -r .layout <<< "$selection")
group=$(fcitx5-remote -q)
initial_info=$(busctl --user --json=short call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 InputMethodGroupInfo s "$group")
jq -e --arg layout "$initial_layout" '.data[0] == $layout' <<< "$initial_info" >/dev/null ||
  fail "installed keyboard layout reaches Fcitx"
if [[ $initial_method != "none" ]]; then
  jq -e --arg method "$initial_method" '.data[1] | any(.[0] == $method)' <<< "$initial_info" >/dev/null ||
    fail "installer-selected engine is ready before live setup"
fi
pass "installer input selection reaches the first desktop session"

work=$(mktemp -d)
config_home=${XDG_CONFIG_HOME:-$HOME/.config}
data_home=${XDG_DATA_HOME:-$HOME/.local/share}
paths=("$config_home/fcitx5" "$config_home/fontconfig/conf.d/50-omarchy-input-method.conf" "$data_home/dbus-1/services/org.fcitx.Fcitx5.service")
python "$ROOT/test/acceptance.d/input-method-state.py" backup "$work/state" "${paths[@]}"

notification_monitor=""
browser_server=""
cleanup() {
  local status=$?
  if [[ -n $notification_monitor ]]; then
    kill "$notification_monitor" 2>/dev/null || true
    wait "$notification_monitor" 2>/dev/null || true
  fi
  if [[ -n $browser_server ]]; then
    kill "$browser_server" 2>/dev/null || true
    wait "$browser_server" 2>/dev/null || true
  fi
  close_windows '^org\.omarchy\.ime-test$'
  close_windows '^org\.omarchy\.ime-test-gtk$|^org\.qt-project\.qml6?$|^chrome-.*_entry.html-Default$'
  systemctl --user stop omarchy-fcitx5.service || status=1
  python "$ROOT/test/acceptance.d/input-method-state.py" restore "$work/state" || status=1
  busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null || status=1
  systemctl --user start omarchy-fcitx5.service || status=1
  if (( status == 0 )); then
    rm -rf "$work"
  else
    printf 'Input test snapshot retained at %s\n' "$work/state" >&2
  fi
  exit "$status"
}
trap cleanup EXIT

dbus-monitor --session "type='method_call',interface='org.freedesktop.Notifications',member='Notify'" \
  "type='signal',interface='org.freedesktop.DBus',member='NameOwnerChanged',arg0='org.fcitx.Fcitx5'" > "$ARTIFACTS/input-method-notifications.log" 2>&1 &
notification_monitor=$!
monitor_ready() {
  kill -0 "$notification_monitor" && grep -q 'member=NameAcquired' "$ARTIFACTS/input-method-notifications.log"
}
wait_until "notification monitor attaches" 10 monitor_ready
initial_owner=$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetNameOwner s org.fcitx.Fcitx5 | cut -d '"' -f 2)

cat > "$work/reader" <<'SH'
#!/bin/bash
IFS= read -r text
printf '%s' "$text" > "$1"
sleep 1
SH
chmod +x "$work/reader"

cat > "$work/entry.py" <<'PY'
import pathlib
import sys
import gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gtk

app = Gtk.Application(application_id="org.omarchy.ime-test-gtk")
def activate(app):
  window = Gtk.ApplicationWindow(application=app, title="GTK input test")
  window.set_default_size(600, 160)
  entry = Gtk.Entry()
  entry.connect("changed", lambda widget: pathlib.Path(sys.argv[1]).write_text(widget.get_text()))
  window.set_child(entry)
  window.present()
  entry.grab_focus()
app.connect("activate", activate)
app.run()
PY

cat > "$work/entry.qml" <<'QML'
import QtQuick
import QtQuick.Controls
ApplicationWindow {
  visible: true
  width: 600
  height: 160
  title: "Qt input test"
  TextField {
    anchors.fill: parent
    focus: true
    onTextChanged: console.log("OMARCHY_INPUT_TEXT=" + text)
  }
}
QML

cat > "$work/omarchy-ime-entry.html" <<'HTML'
<!doctype html><meta charset="utf-8"><title>Browser input test</title>
<h1>Browser input test</h1>
<input autofocus style="font-size:32px;width:90%" aria-label="Input test" oninput="fetch('/text',{method:'POST',body:this.value})">
<script>window.addEventListener('load', () => document.querySelector('input').focus())</script>
HTML

cat > "$work/browser-fixture.py" <<'PY'
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import sys

page = Path(sys.argv[1])
result = Path(sys.argv[2])

class Handler(BaseHTTPRequestHandler):
  def do_GET(self):
    sys.stderr.write(f"GET {self.path}\n")
    sys.stderr.flush()
    if self.path != "/entry.html":
      self.send_error(404)
      return
    content = page.read_bytes()
    self.send_response(200)
    self.send_header("Content-Type", "text/html; charset=utf-8")
    self.send_header("Content-Length", str(len(content)))
    self.end_headers()
    self.wfile.write(content)

  def do_POST(self):
    if self.path != "/text":
      self.send_error(404)
      return
    content = self.rfile.read(int(self.headers.get("Content-Length", "0")))
    result.write_bytes(content)
    sys.stderr.write(f"POST {self.path} {len(content)} bytes\n")
    sys.stderr.flush()
    self.send_response(204)
    self.end_headers()

  def log_message(self, *_args):
    pass

ThreadingHTTPServer(("127.0.0.1", 8765), Handler).serve_forever()
PY

# wtype sends each symbol through a keymap it makes up, so its keys have no
# real position. An engine kept on QWERTY positions under another Latin layout
# (Hangul under UK) has Fcitx read each key's position through the US keymap,
# which turns wtype's "gksrmf" into Escape and digits; a physical keyboard is
# unaffected. Have the engine read wtype's symbols; cleanup restores the saved
# profile.
read_symbols() {
  local group info args
  group=$(fcitx5-remote -q)
  info=$(busctl --user --json=short call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 InputMethodGroupInfo s "$group")
  jq -e --arg method "$method" '.data[1] | any(.[0] == $method and .[1] != "")' <<< "$info" >/dev/null || return 0
  mapfile -t args < <(jq -r --arg method "$method" '.data[0], (.data[1] | length), (.data[1][] | .[0], if .[0] == $method then "" else .[1] end)' <<< "$info")
  busctl --user call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 SetInputMethodGroupInfo 'ssa(ss)' "$group" "${args[@]}"
}

compose() {
  read_symbols
  fcitx5-remote -s "$method"
  fcitx5-remote -c
  # Use the controller for composition; wtype cannot prove global shortcuts.
  fcitx5-remote -o
  case "$method" in
    mozc) wtype "nihongo"; wtype -k space ;;
    hangul) wtype "gksrmf" ;;
    pinyin) wtype "nihao"; wtype -k space ;;
    chewing) wtype "su3cl3" ;;
    cangjie5) wtype "a"; wtype -k space ;;
  esac
  sleep 1
}

verify_text() {
  case "$method" in
    mozc) grep -Fxq "日本語" "$work/result" || fail "$1 commits Japanese" "observed: $(cat "$work/result")" ;;
    hangul) grep -Fxq "한글" "$work/result" || fail "$1 commits Korean" "observed: $(cat "$work/result")" ;;
    *) python -c 'import pathlib,sys; assert any("\u4e00" <= c <= "\u9fff" for c in pathlib.Path(sys.argv[1]).read_text())' "$work/result" || fail "$1 commits Han characters" "observed: $(cat "$work/result")" ;;
  esac
  pass "$1 commits composed text"
}

gtk_committed_text() {
  case "$method" in
    mozc) grep -Fxq "日本語" "$1" ;;
    hangul) grep -Fxq "한글" "$1" ;;
    *) python -c 'import pathlib,sys; assert any("\u4e00" <= c <= "\u9fff" for c in pathlib.Path(sys.argv[1]).read_text())' "$1" ;;
  esac
}

qt_committed_text() {
  local marker="$1" line value
  line=$(journalctl --user -b --no-pager -o cat | grep -F -- "$marker" | tail -n 1) || return 1
  [[ -n $line ]] || return 1
  value=${line#*"$marker"}
  case "$method" in
    mozc) [[ $value == "日本語" ]] || return 1 ;;
    hangul) [[ $value == "한글" ]] || return 1 ;;
    *) python -c 'import sys; raise SystemExit(0 if any("\u4e00" <= char <= "\u9fff" for char in sys.argv[1]) else 1)' "$value" || return 1 ;;
  esac
  printf '%s' "$value" >"$work/result"
}

browser_fixture_ready() {
  python - <<'PY'
from urllib.request import urlopen

with urlopen("http://127.0.0.1:8765/entry.html", timeout=1) as response:
  return_code = response.status
raise SystemExit(0 if return_code == 200 else 1)
PY
}

installed=()
for method in mozc hangul pinyin chewing cangjie5; do
  omarchy-setup-input "$method" > "$ARTIFACTS/setup-input-$method.log" 2>&1 ||
    fail "$method setup completes" "$(cat "$ARTIFACTS/setup-input-$method.log")"
  group=$(fcitx5-remote -q)
  info=$(busctl --user --json=short call org.fcitx.Fcitx5 /controller org.fcitx.Fcitx.Controller1 InputMethodGroupInfo s "$group")
  installed+=("$method")
  for retained in "${installed[@]}"; do
    jq -e --arg method "$retained" '.data[1] | any(.[0] == $method)' <<< "$info" >/dev/null || fail "$retained is still registered"
  done

  if [[ -z $browser_server ]]; then
    python "$work/browser-fixture.py" "$work/omarchy-ime-entry.html" "$work/result" >"$work/browser-fixture.log" 2>&1 &
    browser_server=$!
    wait_until "browser input fixture starts" 10 browser_fixture_ready
  fi
  owner_pid=$(busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus GetConnectionUnixProcessID s org.fcitx.Fcitx5 | awk '{print $2}')
  unit_pid=$(systemctl --user show omarchy-fcitx5.service --property MainPID --value)
  [[ $owner_pid == "$unit_pid" ]] || fail "Fcitx bus owner is the supervised process"

  launch_app "foot --app-id=org.omarchy.ime-test $work/reader $work/result"
  wait_until "$method test terminal opens" 15 window_present '^org\.omarchy\.ime-test$'
  [[ $(fcitx5-remote) == "1" ]] || fail "$method setup starts in Latin mode"
  compose
  screenshot "success-input-$method-composition"
  wtype -k Return
  sleep 0.3
  wtype -k Return
  wait_until "$method commits text" 15 test -s "$work/result"
  verify_text "$method terminal"
  fcitx5-remote -c
  close_windows '^org\.omarchy\.ime-test$'
  rm -f "$work/result"

  for toolkit in gtk qt browser; do
    qt_marker="OMARCHY_INPUT_${method}_$(date +%s%N)="
    sed "s/OMARCHY_INPUT_TEXT=/$qt_marker/" "$work/entry.qml" >"$work/entry-$method.qml"
    case "$toolkit" in
      gtk) command="python $work/entry.py $work/result"; class='^org\.omarchy\.ime-test-gtk$' ;;
      qt) command="qml6 $work/entry-$method.qml"; class='^org\.qt-project\.qml6?$' ;;
      browser) command="google-chrome-stable --user-data-dir=$work/chrome --no-first-run --no-proxy-server --app=http://127.0.0.1:8765/entry.html"; class='^chrome-.*_entry.html-Default$' ;;
    esac
    launch_app "omarchy-launch-app -- $command"
    wait_until "$method $toolkit opens" 30 window_present "$class"
    rm -f "$work/result"
    sleep 1
    compose
    screenshot "success-input-$method-$toolkit-composition"
    wtype -k Return
    fcitx5-remote -c
    case "$toolkit" in
      gtk) wait_until "$method GTK records composed text" 10 gtk_committed_text "$work/result" ;;
      qt) wait_until "$method Qt records composed text" 10 qt_committed_text "$qt_marker" ;;
      browser) wait_until "$method browser records composed text" 10 gtk_committed_text "$work/result" ;;
    esac
    verify_text "$method $toolkit"
    screenshot "success-input-$method-$toolkit-committed"
    close_windows "$class"
    wait_until "$toolkit closes" 15 window_absent "$class"
  done
done

# Stop and drain the monitor before reading a complete final call.
kill -0 "$notification_monitor" 2>/dev/null || fail "notification monitor stays attached"
kill "$notification_monitor" 2>/dev/null || true
wait "$notification_monitor" 2>/dev/null || true
notification_monitor=""
if ! python "$ROOT/test/acceptance.d/input-method-notifications.py" "$ARTIFACTS/input-method-notifications.log" "$initial_owner"; then
  fail "input setup and composition produce no additional notifications" "$(cat "$ARTIFACTS/input-method-notifications.log")"
fi
pass "all four input engines remain quiet during setup and composition"
