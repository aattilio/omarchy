# Local Omarchy runtime

`local` is a private downstream branch for this machine and the default branch of the private `aattilio/omarchy` fork. This default is for cloning, updates, and the local ISO workflow. A session whose `OMARCHY_PATH` points directly to a checkout on `local` uses the private `local` channel; other source checkouts use `dev`. A package-backed install can keep `OMARCHY_PATH` at `/usr/share/omarchy` and set `OMARCHY_SOURCE_PATH` to the persistent checkout to use the private `local` channel.

`OMARCHY_SOURCE_PATH=/omarchy` names the persistent Git checkout used for private updates. `omarchy-channel-current` reports `local` when either configured checkout is on the `local` branch. `omarchy-channel-set local` verifies the configured private checkout without switching to a public package channel. Pull requests to Omacom use an upstream feature branch and target `quattro`; `local` is never a PR head sent upstream.

During `omarchy update`, `omarchy-update-dev` fetches and merges `upstream/quattro`, then fetches and merges `aattilio/local` when that remote is configured. The six-hour GitHub Actions job updates `aattilio/local` from Omacom and merges the account's open pull requests against `omacom/omarchy`. Both merges keep the local checkout's version for conflicts. The sync has no path for sending local commits upstream. `omarchy-update-available` checks the upstream mainline for incoming commits.

The update saves a copy of the local runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated local files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The private `local-release-iso.yml` workflow builds and tests the local ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally.
