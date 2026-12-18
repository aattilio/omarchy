# Omarchy Quality Sprints

This rolling plan turns the goal of a cleaner, lighter, safer, faster, more polished, and more reliable Omarchy into small changes that can be reviewed and measured. Each sprint should stay within one coherent change, preserve platform parity, and use the repository's existing tests and visual verification rules. Remove or defer an item when investigation shows it has no user impact.

## Sprint 1: Safe temporary resources

**Focus:** close avoidable races and cleanup leaks in runtime commands that create files, sockets, FIFOs, or directories.

**Applied:** `omarchy-show-logo --watch` now creates its resize FIFO inside a private `mktemp -d` directory instead of selecting an unused path with `mktemp -u`. Cleanup removes the FIFO and its private directory.

**Follow-up:** review other `mktemp -u` uses and temporary resources with elevated ownership or credentials; fix only cases with a demonstrable race or leak.

## Sprint 2: Security boundaries

**Focus:** trace untrusted input into privileged commands, service boundaries, local web endpoints, and persistent credentials. Confirm that enforcement happens at the point of use and that failure paths do not weaken protections.

**Exit evidence:** each finding is reproduced or ruled out against its actual enforcement point; fixes include a regression check when the behavior is logic rather than declarative configuration.

**Current review:** a repository-wide Standard security scan is running, but Daybreak access is not granted and protected results may not be displayable. The broader source audit remains open.

**Applied locally:** the temporary private-browser helper used for agent-account sign-ins now has mode `700`. Previously, `mktemp` created it as `600` and `chmod +x` changed that to `711`, exposing its embedded home and D-Bus session address for execution by other local users when `$XDG_RUNTIME_DIR` is unavailable. The focused account test reproduced mode `711` before the fix and passed its new mode assertion afterward. The full test later stopped in an unrelated `/proc` session check because it sees Codex processes from the active development session; an attempted PID-namespace run hit an existing PID-assumption in the test. This environment limitation remains recorded.

**Applied and proposed upstream:** `omarchy agent look page` no longer retries Chrome with `--no-sandbox` when sandboxed startup fails. A fake Chromium executable reproduced the previous two-attempt behavior, including the unsandboxed second launch. The focused regression test now covers both remote URLs and local HTML files and confirms one sandboxed launch attempt. A real Chrome/Chromium binary is not installed here, so successful browser rendering was not exercised.

**Applied locally and proposed upstream:** privileged group installers and the Docker posture check now derive the account from the effective UID with `id -un`, instead of trusting the caller-controlled `USER` environment variable. A spoofed-`USER` regression failed on the base commit and passes for Docker, input, NordVPN, and GameMode after the change.

## Sprint 3: Lean defaults

**Focus:** identify packages, services, startup hooks, and bundled assets that impose real download, disk, memory, or maintenance cost without serving a supported default experience. Check hardware and platform consumers before removal; preserve optional capabilities and upstream compatibility.

**Exit evidence:** every proposed removal has a dependency/consumer trace and a measurable footprint or maintenance benefit. No package is removed solely because it looks unused in one configuration.

**Applied:** removed the .NET 11 runtime from the default package set. On this x86 system it occupied 75.9 MiB and had no required package dependents; the only repository use case, optional Pinta, depends on .NET 10 and the updater installs that runtime when Pinta is present. Existing installations are left untouched because a user may have installed a .NET application outside Omarchy.

## Sprint 4: Runtime performance

**Focus:** use existing startup, idle-spawn, menu-guard, theme-switch, and panel budgets to find costly work. Prefer event-driven updates, fewer subprocesses, and cached work with clear invalidation.

**Exit evidence:** compare the affected path before and after on the same environment, keep the relevant performance guard meaningful, and ensure the idle shell remains quiet.

**Measured:** the bar startup budget skipped because this host is 12× slower than its reference machine. The idle-spawn guard passed after repeating its observation window around two UPower events, so the startup measurement provides no basis for an optimization yet.

## Sprint 5: Reliability across hardware

**Focus:** inspect hardware dispatch, boot/update recovery, package availability, and failure handling across x86 and supported ARM families. Fix shared behavior upstream where possible and keep model quirks narrowly gated.

**Exit evidence:** cover the failure mode and affected platform in focused tests or disposable-VM acceptance checks; avoid changing the active system as a verification shortcut.

## Sprint 6: Visual finish and accessibility

**Focus:** refine real interaction states, spacing, hierarchy, contrast, keyboard navigation, and reduced-motion behavior in the shell and menus.

**Exit evidence:** verify visual changes in a disposable VM, check relevant themes and screen sizes, and keep accessibility and motion guidance intact.

**Applied locally:** auto-hide now reveals after a 450 ms hover dwell, while a click still reveals it immediately. The regression fixture covers brief hover, sustained hover, and disabling auto-hide during a pending reveal. This remains local because upstream `quattro` does not include auto-hide.

## Sprint 7: Maintenance drag

**Focus:** remove obsolete paths, duplicated logic, stale documentation, and dead compatibility layers only after checking callers, migrations, package ownership, and downstream requirements.

**Exit evidence:** changes simplify a real maintenance path and pass focused checks without creating a second source of truth.

## Sprint 8: Reliable test fixtures

**Focus:** remove nondeterministic test setup that can fail because of scheduling or resource timing, while preserving the behavior each fixture is meant to exercise.

**Applied:** the clipboard sensitive-payload test now feeds its payload from a temporary file. The capture command intentionally exits without reading when the selection is marked sensitive, so `printf | capture.sh` could race that exit and produce a broken pipe under `pipefail`. The clipboard test passes on the base branch, while the full CI run hit that race once.

## Working cadence

Take one bounded item at a time. Record the observed problem, affected users or systems, evidence, change, and focused validation in the change review. Keep personal downstream preferences in `local`; route shared fixes through an upstream-based feature branch. Do not combine package pruning, system changes, or visual redesign with unrelated code cleanup.
