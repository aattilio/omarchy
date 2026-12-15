#!/bin/bash

# Local acceptance-test compatibility for the ISO builder.
#
# The debloated default terminal is kitty (foot is not installed), while the
# upstream omarchy-iso smoke tests hard-code foot as the terminal class: they
# launch it, count its windows, and clean it up by class. A kitty window left
# behind by a failed foot expectation then poisons every later acceptance test
# ("terminal starts with no pre-existing window", the bar tuck, panel fade).
# Rewrite the foot expectations to kitty after the omarchy-iso checkout; foot
# stays correct upstream, where foot is the default terminal.

set -euo pipefail

iso_path=${1:?Usage: local-iso-patch-isotest.sh <omarchy-iso-checkout>}
test_bin="$iso_path/bin/omarchy-iso-test"
[[ -f $test_bin ]] || { echo "omarchy-iso-test not found under $iso_path" >&2; exit 1; }

python3 - "$test_bin" <<'PY'
from pathlib import Path
import re
import sys

test_bin = Path(sys.argv[1])
text = test_bin.read_text()
original = text

# Every hyprctl class check on the smoke-test terminal, whatever the shell
# quoting around it: 'class == "foot"' unescaped inside single quotes,
# "class == \"foot\"" in double quotes, and the doubly-escaped forms.
text = re.sub(r'(class == \\*)"foot(\\*")', r'\1"kitty\2', text)

# The universal-clipboard probe launches foot by name; kitty takes the same
# role with an explicit class.
text = text.replace('setsid -f foot --app-id=foot', 'setsid -f kitty --class=kitty')

# The GUI half of the universal-clipboard probe launches google-chrome-stable,
# which the debloat does not ship; Brave Origin is the local browser and its
# StartupWMClass (brave-origin) matches the probe's class test after the swap.
text = text.replace('google-chrome-stable', 'brave-origin')
text = text.replace('(?i)google-chrome', '(?i)brave-origin')

if text == original:
    print('local-iso-patch-isotest: nothing to patch (already patched?)')
else:
    test_bin.write_text(text)
    left = len(re.findall(r'foot|google-chrome', text))
    print(f'local-iso-patch-isotest: rewrote the smoke-test terminal and browser to kitty and Brave Origin ({left} upstream references left)')
    if left:
        sys.exit(1)
PY
