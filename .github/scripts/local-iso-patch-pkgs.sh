#!/bin/bash

set -euo pipefail

packages_path=${1:?Usage: local-iso-patch-pkgs.sh <omarchy-pkgs-checkout>}

python3 - "$packages_path" <<'PY'
from pathlib import Path
import re
import sys

packages = Path(sys.argv[1])
pattern = re.compile(
    r'  install -Dm644 default/nautilus-python/extensions/localsend\.py \\\n'
    r'    "\$pkgdir/etc/skel/\.local/share/nautilus-python/extensions/localsend\.py"\n'
    r'  install -Dm644 default/nautilus-python/extensions/transcode\.py \\\n'
    r'    "\$pkgdir/etc/skel/\.local/share/nautilus-python/extensions/transcode\.py"\n'
)
replacement = (
    '  # local removes the GNOME Nautilus extensions; retain them only when the\n'
    '  # selected runtime checkout still ships the corresponding source files.\n'
    '  for integration in localsend.py transcode.py; do\n'
    '    source_path="default/nautilus-python/extensions/$integration"\n'
    '    if [[ -f $source_path ]]; then\n'
    '      install -Dm644 "$source_path" \\\n'
    '        "$pkgdir/etc/skel/.local/share/nautilus-python/extensions/$integration"\n'
    '    fi\n'
    '  done\n'
)

for name in ("omarchy-settings", "omarchy-settings-dev"):
    path = packages / "pkgbuilds" / name / "PKGBUILD"
    if not path.is_file():
        continue
    contents = path.read_text()
    contents, count = pattern.subn(replacement, contents)
    if count == 0:
        if "local removes the GNOME Nautilus extensions" not in contents:
            raise SystemExit(f"Could not find Nautilus extension installs in {path}")
    else:
        if count != 1:
            raise SystemExit(f"Expected one Nautilus extension block in {path}; found {count}")
        path.write_text(contents)

# Boot-time maintenance (daily timers with Persistent=true) catches up right
# after boot and each unit ran for tens of seconds against the desktop just
# starting. The source ships batch-priority drop-ins next to the plocate one;
# install them whenever the pinned checkout carries them.
marker = '  # local batches boot-time maintenance behind the desktop\n'
guarded_anchor = (
    '    install -Dm644 default/systemd/system/plocate-updatedb.service.d/10-omarchy.conf'
    ' "$pkgdir/usr/lib/systemd/system/plocate-updatedb.service.d/10-omarchy.conf"\n'
    '  fi\n'
)
plain_anchor = (
    '  install -Dm644 default/systemd/system/plocate-updatedb.service.d/10-omarchy.conf'
    ' "$pkgdir/usr/lib/systemd/system/plocate-updatedb.service.d/10-omarchy.conf"\n'
)
drops = [
    'system/archlinux-keyring-wkd-sync.service.d/10-omarchy.conf',
    'system/linux-modules-cleanup.service.d/10-omarchy.conf',
    'system/man-db.service.d/10-omarchy.conf',
    'system/plocate-updatedb.service.d/20-batch.conf',
    'system/systemd-tmpfiles-clean.service.d/10-omarchy.conf',
]
addition = marker
for drop in drops:
    addition += (
        f'  if [[ -f default/systemd/{drop} ]]; then\n'
        f'    install -Dm644 "default/systemd/{drop}" "$pkgdir/usr/lib/systemd/{drop}"\n'
        '  fi\n'
    )

for name in ("omarchy-settings", "omarchy-settings-dev"):
    path = packages / "pkgbuilds" / name / "PKGBUILD"
    if not path.is_file():
        continue
    contents = path.read_text()
    if marker in contents:
        continue
    if guarded_anchor in contents:
        contents = contents.replace(guarded_anchor, guarded_anchor + addition, 1)
    elif plain_anchor in contents:
        contents = contents.replace(plain_anchor, plain_anchor + addition, 1)
    else:
        raise SystemExit(f"Could not find the plocate install block in {path}")
    path.write_text(contents)

# The upstream runtime package still depends on GNOME Keyring, which conflicts
# with omasecrets because both own org.freedesktop.secrets.service.
dependency = "  'gnome-keyring'\n"
marker = "  # local replaces GNOME Keyring with omasecrets\n"
for name in ("omarchy", "omarchy-dev"):
    path = packages / "pkgbuilds" / name / "PKGBUILD"
    if not path.is_file():
        continue
    contents = path.read_text()
    if dependency in contents:
        contents = contents.replace(dependency, marker, 1)
        path.write_text(contents)
    elif marker not in contents:
        raise SystemExit(f"Could not find GNOME Keyring dependency in {path}")
PY
