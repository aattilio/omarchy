#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/base-test.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/bin" "$tmpdir/home"

program="$tmpdir/bin/fake-app"
program_started="$tmpdir/program-started"
desktop_capture="$tmpdir/desktop-capture"
cat >"$program" <<EOF
#!/bin/bash
touch "$program_started"
EOF
cat >"$tmpdir/bin/hyprctl" <<EOF
#!/bin/bash
touch "$desktop_capture"
EOF
cat >"$tmpdir/bin/grim" <<EOF
#!/bin/bash
touch "$desktop_capture"
EOF
chmod +x "$program" "$tmpdir/bin/hyprctl" "$tmpdir/bin/grim"

run_look_app() {
  local status

  set +e
  look_output=$(HOME="$tmpdir/home" OMARCHY_PATH="$ROOT" PATH="$tmpdir/bin:/usr/bin:/bin" \
    "$ROOT/bin/omarchy-agent-look-app" "$@" 2>&1)
  status=$?
  set -e
  return "$status"
}

existing_output="$tmpdir/keep.txt"
printf 'keep this file\n' >"$existing_output"
if run_look_app --out "$existing_output" -- "$program"; then
  fail "look app refuses to overwrite an existing output file" "$look_output"
fi
[[ $(<"$existing_output") == "keep this file" ]] || fail "look app preserves an existing output file"
[[ ! -e $program_started ]] || fail "look app does not run the program when output already exists"
pass "look app refuses to overwrite an existing output file"

if run_look_app -- "$program"; then
  fail "look app refuses live capture without explicit opt-in" "$look_output"
fi
[[ $look_output == *"Refusing live desktop capture"* ]] || fail "look app explains the live-capture guard" "$look_output"
[[ ! -e $program_started ]] || fail "look app does not run a non-offscreen program without opt-in"
[[ ! -e $desktop_capture ]] || fail "look app does not inspect the desktop without opt-in"
pass "look app refuses live capture without explicit opt-in"
