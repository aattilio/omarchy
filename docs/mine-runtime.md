# Mine Runtime and Updates

`mine` is a private downstream branch for this machine. `/etc/omarchy.conf` keeps `OMARCHY_PATH` set to `/usr/share/omarchy`, the package-owned runtime tree. The project checkout is never the runtime path, so removing a development directory cannot break the installed desktop.

`OMARCHY_SOURCE_PATH=/omarchy` names the persistent Git checkout used for private updates. `omarchy-channel-current` reports `mine` when that checkout is on the `mine` branch, and `omarchy-channel-set mine` verifies the configuration without switching to a public package channel. No pull request may use `mine` as its head or base.

During `omarchy update`, `omarchy-update-dev` fetches the configured upstream default branch and merges it into the mine source with `git merge -X ours`. Upstream changes that do not conflict flow into mine; conflicting hunks keep mine's version. `omarchy-update-available` checks that same source checkout for incoming upstream commits.

The update saves a copy of the mine runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated mine files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The private `mine-release-iso.yml` workflow builds and tests the mine ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally.
