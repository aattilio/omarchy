#!/bin/bash

set -euo pipefail

base_url="https://github.com/aattilio/os/releases/latest/download"
output=${1:-omarchy-local.iso}

if [[ -e $output ]]; then
  printf 'Output already exists: %s\nChoose another output path as the first argument.\n' "$output" >&2
  exit 1
fi

work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

curl -fL --retry 3 --retry-all-errors "$base_url/omarchy-local.iso.parts" -o "$work_dir/parts"
curl -fL --retry 3 --retry-all-errors "$base_url/omarchy-local.iso.sha256" -o "$work_dir/sha256"

while IFS= read -r part; do
  [[ $part =~ ^omarchy-local\.iso\.part-[0-9]{2}$ ]] || {
    printf 'Invalid ISO part name in release manifest: %s\n' "$part" >&2
    exit 1
  }
  curl -fL --retry 3 --retry-all-errors "$base_url/$part" -o "$work_dir/$part"
done <"$work_dir/parts"

[[ -s $work_dir/parts ]] || {
  echo "The release has no ISO parts." >&2
  exit 1
}

while IFS= read -r part; do
  cat "$work_dir/$part" >>"$work_dir/omarchy-local.iso"
done <"$work_dir/parts"

(cd "$work_dir" && sha256sum --check sha256)
mv "$work_dir/omarchy-local.iso" "$output"
printf 'Assembled and verified ISO: %s\n' "$output"
