# Local Omarchy runtime

`local` is a personal downstream branch for this machine and the default branch of `aattilio/os`. The repository tracks Omacom's public `quattro` branch as `upstream/quattro`; `local` carries the personal desktop changes. A source checkout uses the `dev` channel regardless of its branch name. A package-backed install can keep `OMARCHY_PATH` at `/usr/share/omarchy` and set `OMARCHY_SOURCE_PATH` to the persistent checkout on `local` to load those changes through the dev runtime.

`OMARCHY_SOURCE_PATH=/omarchy` names the persistent Git checkout used for downstream updates. `omarchy-channel-current` reports `dev` for source-backed sessions and installations. The name `local` belongs to the Git branch, not a package channel. Pull requests to Omacom use an upstream feature branch and target `quattro`; `local` is never a PR head sent upstream.

During `omarchy update`, `omarchy-update-dev` fetches and merges `upstream/quattro`, then fetches and merges `aattilio/local` when that remote is configured. The six-hour GitHub Actions job updates `aattilio/os:local` from Omacom and merges the account's open pull requests against `omacom/omarchy`. Both merges keep the local checkout's version for conflicts. The sync has no path for sending local commits upstream. `omarchy-update-available` checks the upstream mainline for incoming commits.

The update saves a copy of the local runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated local files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The downstream `local-release-iso.yml` workflow builds and tests the local ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally.

## Agent permission boundaries

`omarchy-agent` launches harnesses in their regular permission mode by default; `--ask-for-approval` remains accepted as a compatibility no-op. A task is passed directly only when the harness keeps its interactive approval flow, otherwise the launcher leaves it on the clipboard and opens the interactive session. Game Vibes Studio keeps Antigravity in sandboxed accept-edits mode, Claude limited to file tools, and Codex inside its workspace-write sandbox. Voice Codex sessions use read-only or workspace-write sandboxing; voice Claude sessions use accept-edits mode and file tools only. These boundaries prevent those unattended child processes from inheriting unrestricted shell and filesystem access.

## Personal desktop choices

The private runtime keeps the scrolling Hyprland layout as its only selectable layout. The workspace bar uses numeric workspace labels. Everforest is part of the maintained theme set; optional themes remain user-removable through the hidden-themes preference, which hides menu entries without deleting upstream theme data. Keep only the themes and icon sets actually used on this machine installed or exposed in its menus.

On the Samsung Galaxy Book4 NP750XGK-KG2IT, `Fn+F5` is mapped through hwdb to the standard touchpad toggle. The in-kernel `samsung-galaxybook` driver handles `Fn+F11` and cycles `/sys/firmware/acpi/platform_profile`; a live test emitted platform-profile change events and left `powerprofilesctl` reporting the selected profile. `Fn+F12` is Samsung's firmware Fn Lock toggle, so its effect is checked by using the top-row hotkeys without holding Fn, not by expecting a Hyprland keybinding. The driver exposes the keyboard backlight through the standard LED class when the model supports it.

Brave Origin uses native Wayland, keeps normal GPU compositing, and disables the Vulkan backend without forcing Chromium's experimental Linux VA-API decode and encode features. A prior Brave `SIGBUS` on `Chrome_IOThread` occurred with `AcceleratedVideoDecodeLinuxGL`, `AcceleratedVideoDecodeLinuxZeroCopyGL`, and `AcceleratedVideoEncoder` enabled. Those overrides are absent from the current launch configuration; since that configuration was updated, no newer Brave core dump is recorded and the running GPU process reports zero recent crashes. This is the machine's tested stability configuration, not a guarantee against future browser or driver regressions.

Never take, record, or OCR screenshots of the active desktop without the user's current, specific authorization. For visual acceptance, use a disposable VM with synthetic content and keep its captures local; CI artifacts must not include screenshots or screen recordings.
