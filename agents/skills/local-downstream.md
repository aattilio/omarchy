# Local downstream branch (aattilio/os `local`)

Read this before working on the private `local` downstream of Omarchy: upgrades,
runtime rebuilds, and the pure-scrolling desktop policy. See
[`docs/local-runtime.md`](../../docs/local-runtime.md) for the reference.

## The one base branch

All upgrades and runtime builds are based exclusively on the `local` branch of
`aattilio/os` (the downstream fork). No other branch, checkout, or private line
may be the base of an upgrade.

- The persistent source checkout is `/omarchy` (`OMARCHY_SOURCE_PATH`). It must
  track `aattilio/os:local` exactly. If it has diverged (local-only commits),
  preserve them on a backup branch and `git reset --hard` to `aattilio/local`;
  never let a private line accumulate next to the published one. Clean merges
  keep local deletions, so a diverged checkout drifts away from the published
  branch instead of following it.
- Working checkouts (for example `~/Projects/omarchy`) commit on `local` and
  push to `aattilio/os`; `/omarchy` receives them through the update flow's
  merge (`omarchy-update-dev`, incoming wins for `aattilio/local`).

## Package version and channel

- `omarchy-update-dev-install` builds `omarchy-settings-dev` and `omarchy-dev`
  from `$OMARCHY_SOURCE_PATH` with `pkgver=dev.<branch>.<sha>` (for example
  `dev.local.50d1328bc5-2`), so the installed runtime always shows which branch
  it was built from. A dirty checkout is marked `.dirty`.
- The channel is `dev`: `omarchy-channel-current` reports `dev` whenever
  `OMARCHY_SOURCE_PATH` is set. Keep `/etc/omarchy.conf` exporting both
  `OMARCHY_PATH=/usr/share/omarchy` and `OMARCHY_SOURCE_PATH=/omarchy`;
  `omarchy-dev-link` and `omarchy-dev-unlink` rewrite that file and preserve the
  source line.
- Upgrades always rebuild both packages from the latest commit of the branch. A
  system `pacman -Syu` outside `omarchy update` replaces `omarchy-settings-dev`
  with the repo build and desyncs `default/` (the menu) from `shell/` and
  `bin/`, which breaks menu entries.

## Pure-scrolling desktop policy

- No floating windows: the workspace layout is scrolling only
  (`OMARCHY_WORKSPACE_LAYOUTS=scrolling`). The dwindle and floating menu entries
  are hidden by their guards, and setting another default layout is refused.
- No dock, no glass: `.github/scripts/enforce-local-policy.sh` (run by CI and by
  `omarchy-update-dev`) removes dock files and neutralizes `float = true` rules;
  `bin/omarchy-local-enforce` (run at the end of `omarchy update`) clears dock
  and glass toggles and rewrites saved floating or dwindle layouts to scrolling.
- No floating terminal: `omarchy-launch-floating-terminal-with-presentation` is
  removed from the local branch; use `omarchy-launch-presentation-terminal`.

## Verification

- Graphical and VM verification runs in the dedicated CI VM, never on the live
  desktop: `test/ci-vm <image_dir> <sources_dir> <out_dir>` boots a throwaway
  copy of an omarchy-iso image, copies the checkouts in, and runs `./test/all`
  inside the desktop session as the logged-in user. `image_dir` holds a
  `base.qcow2` with `vmlinuz`, `initrd` and `cmdline` beside it plus its
  unpacked files; `sources_dir` holds `omarchy/` (what is tested) and
  `omarchy-pkgs/`.
