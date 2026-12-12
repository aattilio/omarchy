# Local Omarchy runtime

`local` is a private downstream branch for this machine. `/etc/omarchy.conf` keeps `OMARCHY_PATH` set to `/usr/share/omarchy`, the package-owned runtime tree. The project checkout is never the runtime path, so removing a development directory cannot break the installed desktop.

`OMARCHY_SOURCE_PATH=/omarchy` names the persistent Git checkout used for private updates. `omarchy-channel-current` reports `local` when that checkout is on the `local` branch, and `omarchy-channel-set local` verifies the configuration without switching to a public package channel. No pull request may use `local` as its head or base.

During `omarchy update`, `omarchy-update-dev` fetches the configured upstream default branch and merges it into the local source with `git merge -X ours`. Upstream changes that do not conflict flow into local; conflicting hunks keep local's version. The six-hour GitHub Actions sync also fetches open pull requests authored by the account against `omacom/omarchy` and merges them into local. The sync has no path for sending local commits upstream. `omarchy-update-available` checks that same source checkout for incoming upstream commits.

The update saves a copy of the local runtime installer before system packages are upgraded. After the package transaction, the installer builds `omarchy-dev` from `/omarchy` using the current `omarchy-pkgs` recipe and requests authorization through `pkexec`. This restores the updated local files under `/usr/share/omarchy` before migrations and the shell restart. If the build or package installation fails, the update stops before migrations; fix the reported error and run the update again.

The private `local-release-iso.yml` workflow builds and tests the local ISO in GitHub Actions. Its daily schedule runs at midnight in Europe/Rome. Do not build the release ISO locally.
