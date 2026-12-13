# Local Omarchy runtime

`local` is a personal downstream branch for this machine and the default branch of `aattilio/os`. The repository tracks Omacom's public `quattro` branch as `upstream/quattro`; `local` carries the personal desktop changes. A session whose `OMARCHY_PATH` points directly to a checkout on `local` uses the downstream `local` channel; other source checkouts use `dev`. A package-backed install can keep `OMARCHY_PATH` at `/usr/share/omarchy` and set `OMARCHY_SOURCE_PATH` to the persistent checkout to use the downstream `local` channel.

`OMARCHY_SOURCE_PATH=/omarchy` names the persistent Git checkout used for downstream updates. `omarchy-channel-current` reports `local` when either configured checkout is on the `local` branch. `omarchy-channel-set local` verifies the configured checkout without switching to the packaged `dev` channel. Pull requests to Omacom use an upstream feature branch and target `quattro`; `local` is never a PR head sent upstream.

During `omarchy update`, `omarchy-update-dev` fetches and merges `upstream/quattro`, then fetches and merges `aattilio/local` when that remote is configured. The six-hour GitHub Actions job updates `aattilio/os:local` from Omacom and merges the account's open pull requests against `omacom/omarchy`. Both merges keep the local checkout's version for conflicts. The sync has no path for sending local commits upstream. `omarchy-update-available` checks the upstream mainline for incoming commits.

The update saves a copy of the local runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated local files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The downstream `local-release-iso.yml` workflow builds and tests the local ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally.

## Personal desktop choices

The private runtime keeps the scrolling Hyprland layout as its only selectable layout. The workspace bar uses numeric workspace labels. Everforest is part of the maintained theme set; optional themes remain user-removable through the hidden-themes preference, which hides menu entries without deleting upstream theme data. Keep only the themes and icon sets actually used on this machine installed or exposed in its menus.

Never take, record, or OCR screenshots of the active desktop without the user's current, specific authorization. For visual acceptance, use a disposable VM with synthetic content and keep its captures local; CI artifacts must not include screenshots or screen recordings.
