# Local Omarchy runtime

`local` is a personal downstream branch for this machine and the default branch of `aattilio/os`. The repository tracks Omacom's public `quattro` branch as `upstream/quattro`; `local` carries the personal desktop changes. The `local` channel names this branch while using Omarchy's edge package repository for updates. Other source branches continue to use the `dev` channel. A package-backed install can keep `OMARCHY_PATH` at `/usr/share/omarchy` and set `OMARCHY_SOURCE_PATH` to the persistent checkout on `local` to load those changes through the local runtime.

## The one base branch

All upgrades and runtime builds are based exclusively on the `local` branch of `aattilio/os`. No other branch, checkout, or private line may be the base of an upgrade.

- The persistent source checkout is `/omarchy` (`OMARCHY_SOURCE_PATH`). It must track `aattilio/os:local` exactly. If it has diverged (local-only commits), preserve them on a backup branch and `git reset --hard` to `aattilio/local`; never let a private line accumulate next to the published one. Clean merges keep local deletions, so a diverged checkout drifts away from the published branch instead of following it.
- Working checkouts commit on `local` and push to `aattilio/os`; `/omarchy` receives them through the update flow's merge (`omarchy-update-dev`, incoming wins for `aattilio/local`).
- Working checkouts must not be the build source: the runtime is always rebuilt from `/omarchy`.

## Package version and channel

- `omarchy-update-dev-install` builds `omarchy-settings-dev` and `omarchy-dev` from `$OMARCHY_SOURCE_PATH` with `pkgver=dev.<branch>.<sha>` (for example `dev.local.50d1328bc5-2`), so the installed runtime always shows which branch it was built from. A dirty checkout is marked `.dirty`.
- The channel is `dev`: `omarchy-channel-current` reports `dev` whenever `OMARCHY_SOURCE_PATH` is set. Keep `/etc/omarchy.conf` exporting both `OMARCHY_PATH=/usr/share/omarchy` and `OMARCHY_SOURCE_PATH=/omarchy`; `omarchy-dev-link` and `omarchy-dev-unlink` rewrite that file and preserve the source line.
- Upgrades always rebuild both packages from the latest commit of the branch. A system `pacman -Syu` outside `omarchy update` replaces `omarchy-settings-dev` with the repo build and desyncs `default/` (the menu) from `shell/` and `bin/`, which breaks menu entries: rows point at commands that no longer exist or at submenus with no actions.

`OMARCHY_SOURCE_PATH=/omarchy` names the persistent Git checkout used for downstream updates. `omarchy-channel-current` reports `dev` for it. The `local` channel uses edge package mirrors while retaining the downstream identity in the runtime. Pull requests to Omacom use an upstream feature branch and target `quattro`; `local` is never a PR head sent upstream.

During `omarchy update`, `omarchy-update-dev` fetches and merges `upstream/quattro`, then fetches and merges `aattilio/local` when that remote is configured. The six-hour GitHub Actions job updates `aattilio/os:local` from Omacom and merges the account's open pull requests against `omacom/omarchy`. Both merges keep the local checkout's version for conflicts. The sync has no path for sending local commits upstream. `omarchy-update-available` checks the upstream mainline for incoming commits.

The update saves a copy of the local runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated local files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The downstream `local-release-iso.yml` workflow builds and tests the local ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally. A successful run publishes the tested ISO as numbered `.part-00`, `.part-01`, … files in a GitHub Release, alongside the part list, SHA-256 checksum, and assembly scripts. Each part is kept below GitHub's per-asset size limit. The scripts fetch the latest release, assemble `omarchy-local.iso` in the current directory, and verify its checksum before keeping the file; they do not write to a USB drive.

On Linux, run:

```bash
curl -fsSL https://github.com/aattilio/os/releases/latest/download/assemble-local-iso.sh | bash
```

On Windows PowerShell, run:

```powershell
iex (iwr -UseBasicParsing https://github.com/aattilio/os/releases/latest/download/assemble-local-iso.ps1).Content
```

Both commands download the release parts and leave the verified `omarchy-local.iso` in the current directory. The scripts refuse to overwrite an existing ISO with that name.

## Agent permission boundaries

`omarchy-agent` launches harnesses in their regular permission mode by default; `--ask-for-approval` remains accepted as a compatibility no-op. A task is passed directly only when the harness keeps its interactive approval flow, otherwise the launcher leaves it on the clipboard and opens the interactive session. Game Vibes Studio keeps Antigravity in sandboxed accept-edits mode, Claude limited to file tools, and Codex inside its workspace-write sandbox. Voice Codex sessions use read-only or workspace-write sandboxing; voice Claude sessions use accept-edits mode and file tools only. These boundaries prevent those unattended child processes from inheriting unrestricted shell and filesystem access.

## Personal desktop choices

The private runtime defaults `OMARCHY_WORKSPACE_LAYOUTS` to `scrolling`, so saved dwindle or floating workspace settings are ignored. The layout engine remains configurable: a user who intentionally wants additional layouts can set a comma-separated list such as `dwindle,scrolling,floating` in a later `~/.config/uwsm/env.d` file. The workspace bar uses numeric workspace labels. Everforest is part of the maintained theme set; optional themes remain user-removable through the hidden-themes preference, which hides menu entries without deleting upstream theme data. Keep only the themes and icon sets actually used on this machine installed or exposed in its menus.

The local desktop is pure-scrolling and debloated, enforced in two places: `.github/scripts/enforce-local-policy.sh` (run by CI and by `omarchy-update-dev` after merges) removes dock files and neutralizes `float = true` rules and blocked packages, and `bin/omarchy-local-enforce` (run at the end of `omarchy update`) clears dock and glass toggles and rewrites saved floating or dwindle layouts to scrolling. There is no floating terminal launcher: `omarchy-launch-floating-terminal-with-presentation` is removed from the local branch; use `omarchy-launch-presentation-terminal`.

On the Samsung Galaxy Book4 NP750XGK-KG2IT, `Fn+F5` is mapped through hwdb to the standard touchpad toggle. The in-kernel `samsung-galaxybook` driver handles `Fn+F11` and cycles `/sys/firmware/acpi/platform_profile`; a live test emitted platform-profile change events and left `powerprofilesctl` reporting the selected profile. `Fn+F12` is Samsung's firmware Fn Lock toggle, so its effect is checked by using the top-row hotkeys without holding Fn, not by expecting a Hyprland keybinding. The driver exposes the keyboard backlight through the standard LED class when the model supports it.

Brave Origin uses native Wayland, keeps normal GPU compositing, and disables the Vulkan backend without forcing Chromium's experimental Linux VA-API decode and encode features. A prior Brave `SIGBUS` on `Chrome_IOThread` occurred with `AcceleratedVideoDecodeLinuxGL`, `AcceleratedVideoDecodeLinuxZeroCopyGL`, and `AcceleratedVideoEncoder` enabled. Those overrides are absent from the current launch configuration; since that configuration was updated, no newer Brave core dump is recorded and the running GPU process reports zero recent crashes. This is the machine's tested stability configuration, not a guarantee against future browser or driver regressions.

Never take, record, or OCR screenshots of the active desktop without the user's current, specific authorization. For visual acceptance, use a disposable VM with synthetic content and keep its captures local; CI artifacts must not include screenshots or screen recordings.
