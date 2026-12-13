# Omarchy C++ Apps Monorepo Implementation Plan

> **For agentic workers:** Execute one task at a time and keep the full objective in view: all Omarchy-owned desktop apps in one C++ repository, all GNOME apps and Omarchy's GNOME-specific integrations replaced, and packageable independent apps without KDE components.

**Goal:** Build one local C++ monorepo for Omarchy's desktop apps and use it to replace GNOME applications and Omarchy's GNOME-specific desktop integrations.

**Architecture:** Keep each user-facing app independent under `apps/<name>/`. A root CMake selector configures one app at a time so existing Arch packages remain separate. Import the C++ projects with their Git histories, rewrite Gliff in C++, and add native Omarchy replacements for PDF viewing, disk management, and Secret Service/Secret portal behavior.

**Tech Stack:** C++17/20, CMake, Qt 6 / Qt Quick, D-Bus, freedesktop portals, existing upstream libraries after license and platform review.

**Spec:** `docs/superpowers/specs/2026-12-04-omarchy-cpp-apps-monorepo-design.md`

## Global Constraints

- All Omarchy-owned desktop app implementations are C++; Qt Quick/QML is allowed for UI.
- Keep each app independently launchable, buildable, installable, and packageable.
- Include Omacut, Monologue, Hype, Signed, Folio, Plain, Omawrite, Omacalc, Omasnap, Omaview, Fantasi, Flowtunes, and Gliff.
- Keep GTK toolkit support and freedesktop portal protocols; introduce no KDE application, KDE service, or KDE portal backend.
- Preserve existing app attribution, license terms, user data, and x86/aarch64 support.
- Never run disk management as root; use user-session polkit authorization.
- Keep historical migrations immutable and add forward migrations for installed systems.
- Do not publish, push, merge, delete, or transfer upstream repositories as part of local implementation.

## Review Focus

- Git history and license attribution survive importing each app into its subdirectory.
- Each existing app still configures with its original dependencies when selected alone from the root build.
- The package recipes select exactly one app from a pinned common monorepo source revision.
- The PDF reader preserves the form support Papers currently provides while Signed retains signing and annotation.
- Disk actions use polkit and expose device errors without elevating the UI process.
- Secret Service compatibility does not leak secrets or leave browser clients without unlock behavior.
- GNOME removal keeps GTK apps usable and handles existing user MIME, browser, PAM, settings, and extension state.

## Tasks

### Task 1: Create the monorepo and import existing C++ apps

**Files:** Create a new local repository at `~/Work/omarchy-apps/`; create `README.md`, root `CMakeLists.txt`, and `apps/<name>/` source trees. Modify each imported app's build script and CMake paths only where necessary for subdirectory builds. No changes to the Omarchy checkout or external package repository are part of this task.

- [x] Initialize the monorepo and record the selected app list, license rules, and local-only status in `README.md`.
- [x] Import each existing C++ app with Git subtree so the upstream commit history remains reachable under `apps/<name>/`.
- [x] Add a root `OMARCHY_APP` CMake selector that requires one valid app name and adds only that app's CMake project.
- [x] Replace app-level assumptions on `CMAKE_SOURCE_DIR` with the app source directory where nesting requires it.
- [x] Keep each app's `bin/build` as a thin entry point to the selected root build, preserving existing app developer workflows.
- [x] Review the diff and Git history to confirm all imported app code and licensing files are present and each import has its upstream commit as an ancestor. Folio configured and built; ten app targets configured; Signed and Flowtunes were blocked by missing local packages `poppler-qt6` and `Qt6ShaderTools` respectively.

### Task 2: Convert all app build and package recipes to the shared source revision

**Files:** Root build configuration and per-app install rules in the monorepo; app `PKGBUILD` files in the separate `omarchy-pkgs` repository; Omarchy package defaults and package documentation in this checkout.

- [x] Make root configuration, build, and install select exactly one app and install only that app's files. All app subdirectories now define their install payload; builds of Hype, Monologue, Omacalc, Omacut, Omawrite, Plain, and Omasecrets were installed into temporary roots. Fantasi, Flowtunes, Omadoc, and Signed could not be configured locally because Vulkan headers are missing.
- [ ] Change every first-party app recipe to fetch one pinned monorepo source archive and select its package target.
- [ ] Keep app runtime dependencies, optional dependencies, checks, license files, desktop entries, and architecture declarations app-specific.
- [ ] Update Omarchy's package lists only after package recipes point to the shared source.

### Task 3: Rewrite Gliff in C++

**Files:** `apps/gliff/`, its CMake target, desktop files, documentation, and the `gliff` package recipe.

- [ ] Port Gliff's remotely accessible session behavior and current user workflow to C++ with Qt 6 UI and existing protocols. The C++ monorepo now builds a `gliff-server --stdio` process with protocol handshake, Hyprland output mirroring by focused or selected monitor, optional headless output creation and resize, virtual keyboard/pointer input, ext-image-copy capture with the remote cursor composited into frames, and CPU H.264 streaming over a nonblocking stdin/stdout transport. The server accepts `--low-bandwidth` for single-stream 4:2:0 at reduced bitrate and `--full-chroma` to require dual-stream 4:2:0. The library also has AVC444/BT.709 conversions, version negotiation, typed session controls, SSH process setup, Hyprland IPC for instance discovery, monitor control, options, DPMS, and scale-aware modes. The Qt client now has an SSH-backed protocol connection, OpenH264 frame decoding, a Qt Quick remote-display window, remote keyboard/pointer forwarding, headless resize, Wayland XKB layout tracking, a locally persisted list of recent SSH destinations, desktop launcher/icon installation, and `--server-bin`, `--low-bandwidth`, and `--full-chroma` client options. `gliff-probe`, clipboard transfer, hardware encoding/decoding, and non-stdio server modes remain.
- [ ] Preserve the distinct upstream MIT attribution.
- [ ] Remove the Rust toolchain from its build and package dependencies.

### Task 4: Add the native PDF reader

**Files:** `apps/omadoc/`, its package recipe, Omarchy MIME/window rules, docs, and forward migration.

- [x] Select Poppler Qt6 after confirming its GPL-compatible licensing, x86/aarch64 package availability, and AcroForm API support. Omadoc builds against the Arch Poppler Qt6 package; the local machine was not modified to install it.
- [x] Implement PDF reading, page navigation, text search, and AcroForm text/choice/button fields; save edited forms to a new copy. Omadoc builds and its rendered document view was visually checked.
- [x] Leave signatures and non-interactive PDF annotation to Signed; Omadoc's README and UI describe this boundary.
- [ ] Switch defaults and migrate existing Papers associations after the app is ready.

### Task 5: Add the native disk utility

**Files:** `apps/omadisk/`, its package recipe, Omarchy launcher/window rules, docs, and forward migration.

- [x] Implement disk inspection, SMART health, partition creation, formatting, and mount/unmount through UDisks D-Bus. The app builds and its drive/partition view was visually checked with live device data; a separate demo mode supplies safe, fictional README data.
- [x] Keep Omadisk unprivileged and let UDisks authorize device operations through polkit; protect system drives and require confirmation for destructive changes.
- [ ] Replace GNOME Disks only after the documented workflows are available.
- [ ] Add the Omadisk package recipe and runtime dependencies to omarchy-pkgs, then install it and migrate the default package, launcher, window rules, and existing installations.

### Task 6: Add the native secrets service

**Files:** `apps/omasecrets/`, its service/portal definitions, package recipe, browser configuration, SDDM integration, user setup, and forward migration.

- [x] Define trust boundaries, a prompted vault unlock lifecycle, D-Bus ownership, and Secret portal authorization before implementation. The design is in `apps/omasecrets/DESIGN.md`; password prompting was selected instead of PAM handoff or a session-only vault.
- [ ] Implement the Secret Service and XDG Secret portal behavior required by browser and desktop clients, then verify interoperability. The monorepo now contains a compiled libsodium Argon2id/XChaCha20-Poly1305 vault cipher, move-only zeroing secret buffers, owner-only atomic ciphertext storage, a lock/unlock session that retains only the derived key while unlocked, an encrypted collection/item model, caller-scoped `OpenSession`/`Close`, collection creation/deletion/properties, `SearchItems`, `ReadAlias`, `SetAlias`, `CreateItem` with same-attribute replacement, item secret reads/updates/deletion and properties, `GetSecrets`, plus a separate Qt Quick login unlock window using private `Status`/`Initialize`/`Unlock`/`Lock` calls. The daemon rate-limits failed unlocks and locks on system suspend while retaining only non-secret object metadata. Locked object requests now create Secret Service prompt objects that complete on unlock or authenticated cancellation from the unlock window. A separately registered Secret portal backend accepts requests only from the active `org.freedesktop.portal.Desktop` owner and stores stable random per-app secrets encrypted in the vault. Migration and explicit decisions for legacy keyring workflows remain.
- [ ] Migrate existing keyring and browser secrets without plaintext exposure and document recovery behavior.
- [ ] Adopt existing Rosec vaults from every configured provider before Omasecrets initialization. Never create an empty vault when a legacy vault exists. The C++ importer now opens configured local providers, preserves them as collections, recognizes Rosec collection tables and provider option paths, rejects malformed/unsupported providers and includes that contain provider data instead of silently omitting them, verifies the full import before mutation, writes an encrypted backup, reuses the primary Rosec file path, and remembers that path across restarts; secondary vaults remain untouched. The current config has three local providers (v3, v3, v2) using PBKDF2-SHA256 with 200,000 rounds and wrapper version 1, three collection mappings, and one included prompt-only config. Build succeeds, but import behavior, real-vault compatibility, restoration, and Secret Service interoperability still need verification.

### Task 7: Remove remaining GNOME-specific desktop integrations

**Files:** Omarchy GTK theme/text-size setup, `nautilus-python` extensions, browser flags, portal routing, package lists, MIME defaults, app IDs/window rules, first-run setup, and forward migrations.

- [x] Move LocalSend and transcode context actions into Folio or remove them if Folio already provides equivalent behavior. Folio bundles its LocalSend plugin; the transcode plugin was added in the app monorepo. The package and command wiring still needs to land with the app package update.
- [x] Replace GNOME settings-schema/dconf use with GTK-supported configuration that does not require GNOME services. Runtime callers now write `settings.ini`; historical migrations retain their old reads only to identify legacy state.
- [x] Replace the GNOME Polkit authentication agent with Quickshell's native `PolkitAgent`; the remaining `polkit-gnome` reference in the Quattro upgrade is cleanup of the retired package, not an active runtime dependency.
- [x] Replace KDE Frameworks-based `qtengine` with `qt6ct`, retain the generated Omarchy Qt palette and portal dialogs, and migrate installed systems away from the KDE-dependent plugin.
- [ ] Replace optional `gcr-ssh-agent` setup with OpenSSH plus a first-party Qt Quick askpass helper. The helper is now in the C++ monorepo; service, environment, menu, and package wiring depend on publishing/installing its package.
- [ ] Remove GNOME-only default packages and runtime references while retaining GTK, GTK portal support, and generic freedesktop portals.
- [x] Remove `gnome-themes-extra` from the default package set and retired-package cleanup. Omarchy selects the Adwaita icon theme supplied by GTK's `adwaita-icon-theme`; the extra package only supplied the legacy HighContrast icon set and Adwaita index aliases. The secret service, disk utility, PDF reader, and SSH agent still await complete packaging before their GNOME counterparts can be removed.
- [ ] Preserve old GNOME references only where immutable migrations must identify and migrate prior state.

### Task 8: Completion audit

- [ ] Inspect the full monorepo and confirm every named app is C++ and built from the same root.
- [ ] Inspect all app recipes and confirm each uses the shared revision and selects one app.
- [ ] Search runtime and install paths for remaining GNOME dependencies; classify immutable migration references separately.
- [ ] Confirm no KDE dependency was introduced.
- [ ] Verify builds and app behavior on x86 and aarch64 using the project's focused build and visual acceptance workflows.
