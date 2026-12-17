echo "Make the systemd-boot menu visible and readable"

if ! omarchy-boot-backend 2>/dev/null | grep -qx 'systemd-boot'; then
  exit 0
fi

script=$(cat <<'BASH'
set -euo pipefail
file=$1
[[ -f $file ]] || exit 0
grep -Fq 'omarchy-boot-switch' "$file" || exit 0
[[ $(grep -cx 'timeout 0' "$file") == 1 ]] || exit 0
[[ $(grep -cx 'console-mode keep' "$file") == 1 ]] || exit 0
sed -i -e 's/^timeout 0$/timeout 3/' -e 's/^console-mode keep$/console-mode 0/' "$file"
BASH
)
esp=$(bootctl --print-esp-path)
loader_conf=$esp/loader/loader.conf
cmd=(/usr/bin/bash -c "$script" omarchy "$loader_conf")
omarchy-shell -q omarchy.polkit expect "${cmd[@]}" \
  "Omarchy needs to update the systemd-boot menu settings"
pkexec "${cmd[@]}"
