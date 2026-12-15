#!/bin/bash

# The local channel's updates are source-driven: omarchy update merges
# upstream and aattilio/local into the persistent checkout, then rebuilds the
# runtime from it (docs/local-runtime.md). Without the checkout, a machine
# installed from the local ISO falls back to upstream's packaged runtime and
# silently loses every local change on the first upgrade. Seed the checkout
# and point /etc/omarchy.conf at it.

set -euo pipefail

source_repo="https://github.com/aattilio/os.git"
source_branch="local"
source_path="/omarchy"

# A dev-linked machine manages /etc/omarchy.conf itself (omarchy dev link);
# an already-configured machine gets nothing. Only a package-backed install
# with no source checkout yet is set up here.
if [[ -e $source_path/.git ]]; then
  exit 0
fi

if grep -q "^export OMARCHY_SOURCE_PATH=" /etc/omarchy.conf 2>/dev/null; then
  exit 0
fi

current_conf=$(cat /etc/omarchy.conf 2>/dev/null || true)
if [[ $current_conf == *"OMARCHY_PATH="* && $current_conf != *'/usr/share/omarchy'* ]]; then
  exit 0
fi

if [[ -z ${OMARCHY_INSTALL_USER:-} ]] || ! getent passwd "$OMARCHY_INSTALL_USER" >/dev/null; then
  echo "Error: no install user to own $source_path; the local source checkout is not set up." >&2
  exit 1
fi

clone_checkout() {
  git clone --quiet --filter=blob:none --single-branch --branch "$source_branch" \
    "$source_repo" "$source_path"
  git -C "$source_path" remote add upstream https://github.com/omacom/omarchy.git || true
  git -C "$source_path" fetch --quiet --filter=blob:none upstream || true
  chown -R "$OMARCHY_INSTALL_USER":"$OMARCHY_INSTALL_USER" "$source_path"
}

if ! clone_checkout; then
  rm -rf -- "$source_path"
  echo "Error: cloning the local source checkout failed; the install cannot continue, since updates would fall back to the upstream runtime." >&2
  exit 1
fi

{
  echo 'export OMARCHY_PATH="/usr/share/omarchy"'
  echo "export OMARCHY_SOURCE_PATH=\"$source_path\""
} >/etc/omarchy.conf
