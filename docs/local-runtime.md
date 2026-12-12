# Local Omarchy runtime

`local` is a private downstream branch for this machine. When `OMARCHY_PATH` points at the `/omarchy` checkout, Omarchy reports `local` while that checkout is on the `local` Git branch; other source checkouts report `dev`. A package-backed install can set `OMARCHY_SOURCE_PATH` to the persistent checkout while keeping `OMARCHY_PATH` at `/usr/share/omarchy`.

`OMARCHY_SOURCE_PATH=/omarchy` optionally names the persistent Git checkout used for private updates. If it is unset and `OMARCHY_PATH` points at a source checkout, channel detection uses that checkout. `omarchy-channel-current` reports `local` when the selected checkout is on the `local` branch, and `omarchy-channel-set local` verifies the configuration without switching to a public package channel. No pull request may use `local` as its head or base.

During `omarchy update`, `omarchy-update-dev` fetches and merges `upstream/quattro`, then fetches and merges `aattilio/local` when that remote is configured. The six-hour GitHub Actions job updates `aattilio/local` from Omacom and merges the account's open pull requests against `omacom/omarchy`. Both merges keep the local checkout's version for conflicts. The sync has no path for sending local commits upstream. `omarchy-update-available` checks the upstream mainline for incoming commits.

The update saves a copy of the local runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated local files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The private `local-release-iso.yml` workflow builds and tests the local ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally.
