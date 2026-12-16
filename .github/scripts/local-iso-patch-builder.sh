#!/bin/bash

set -euo pipefail

builder_path=${1:?Usage: local-iso-patch-builder.sh <build-iso.sh>}

python3 - "$builder_path" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
contents = path.read_text()

# The runtime composes the x86 default set through omarchy-pkg-defaults: the
# base list plus the x86_64-only additions. The image ships only the base
# list, so the packages the debloat moved to x86_64-only (brave-origin-bin,
# zed, omazed) never reached an installed system and the acceptance suite
# lost its browser, editor and omazed. Merge the additions before the copy.
marker = "# local composes the x86 default set the way omarchy-pkg-defaults does\n"
anchor = (
    'mkdir -p "$build_cache_dir/airootfs/usr/share/omarchy-iso"\n'
    'cp "${base_pkg_lists[0]}" "$build_cache_dir/airootfs/usr/share/omarchy-iso/omarchy-base.packages"\n'
)
addition = (
    marker +
    'if [[ $OMARCHY_ARCH != aarch64 ]]; then\n'
    '  x86_only="$(dirname "${base_pkg_lists[0]}")/omarchy-x86_64-only.packages"\n'
    '  if [[ -f $x86_only ]]; then\n'
    '    # The source checkout can be a read-only mount; write the merged list\n'
    '    # beside it instead of appending to it.\n'
    '    x86_merged=$(mktemp /tmp/omarchy-x86-base.XXXXXX.packages)\n'
    '    cat "${base_pkg_lists[0]}" >"$x86_merged"\n'
    '    comm -13 \\\n'
    '      <(sort -u "${base_pkg_lists[0]}") \\\n'
    '      <(sort -u "$x86_only") \\\n'
    '      | grep -v "^[[:space:]]*#" | grep -v "^[[:space:]]*$" \\\n'
    '      >> "$x86_merged"\n'
    '    base_pkg_lists[0]=$x86_merged\n'
    '  fi\n'
    'fi\n'
)

if marker in contents:
    raise SystemExit(0)
if anchor not in contents:
    raise SystemExit("ISO builder shipped-list copy changed; update the x86 composition patch")
path.write_text(contents.replace(anchor, addition + anchor, 1))
PY
