# Omarchy C++ Apps Monorepo Design

## Intent

Replace GNOME applications and GNOME-specific desktop services in Omarchy with native Omarchy software, and consolidate Omarchy's first-party desktop applications into one C++ repository as requested. Use no KDE applications as replacements.

## Goals

- One source repository contains the existing Omarchy desktop apps and their new replacements, with a top-level CMake build and separately selectable app targets.
- Keep each app independently launchable and packageable; do not combine separate user jobs into one binary.
- Build new replacements in C++ and Qt 6 using Omarchy's live theme, language, and XDG portal conventions.
- Replace Papers with a first-party PDF reader, GNOME Disks with a first-party disk utility, and GNOME Keyring with a first-party C++ Secret Service and XDG Secret portal service.
- Remove GNOME-specific settings-schema usage from Omarchy's runtime theme and text-size integration while retaining GTK toolkit support for independent apps.
- Remove GNOME-specific desktop integrations beyond the three apps: GTK settings currently written with `gsettings`/dconf, Nautilus Python extensions, browser `gnome-libsecret` selection, GNOME PAM/keyring setup, GNOME portal routing, app identity/window rules, and the GNOME theme package. Keep GTK apps and GTK portal support where needed.
- Preserve existing app behavior, package names where practical, user data, and supported x86/aarch64 behavior.
- Do not introduce KDE applications, KDE desktop services, KWallet, or KDE portal backends.

## Non-goals

- Combining all app experiences into one interface or executable.
- Rewriting the Omarchy shell in C++ or removing Qt Quick/QML from app UI.
- Removing GTK as a toolkit or removing freedesktop portal protocols.
- Publishing, pushing, merging, deleting, or transferring existing GitHub repositories without a separate explicit request.
- Replacing third-party applications that are not GNOME applications.

## Constraints

- The monorepo inventory must include every Omarchy-owned desktop app, including Omacut, Monologue, Hype, Signed, Folio, Plain, Omawrite, Omacalc, Omasnap, Omaview, Fantasi, Flowtunes, and Gliff. Confirm ownership and dependencies for each before import; third-party apps such as Obsidian, LibreOffice, Pinta, and LocalSend remain external.
- Twelve of the thirteen inventoried projects currently use C++/CMake; Gliff has 60 Rust source files and must be rewritten in C++ rather than imported unchanged. Preserve current UI technology where it fits, including Qt Quick/QML, and standardize build orchestration without needlessly rewriting the other working applications.
- Each existing application's license remains attached to its code. New dependencies must be license-compatible with that app's license.
- Package delivery stays split by app. The Omarchy package recipes must build one selected app from the shared source revision rather than install every app for each package.
- The existing Omarchy package-recipe repository is outside this checkout and is a required integration point before a clean install can consume the new app packages.
- Current app recipes each download a versioned archive from that app's own GitHub repository and invoke that app's build. The package repository will need a shared monorepo source revision plus per-app build/install selection; this repository change alone cannot make clean installs use the monorepo.
- The secrets service handles credentials and must be designed with explicit trust boundaries, encrypted storage, unlock behavior, D-Bus ownership, and portal access rules before implementation.
- Disk operations must use user-session authorization through polkit and must never run the app itself as root.
- Replace Nautilus-only file actions with Folio integrations or remove them if Folio already covers the behavior; keep historical GNOME references only where immutable migrations must recognize old state.
- Keep historical migrations immutable; add forward migrations for installed systems.

## Approaches

1. A true C++ monorepo with `apps/<name>/` subprojects, a top-level CMake orchestrator, and separately built and packaged targets. Import existing app histories as subtrees, then consolidate only components already shared across apps. This is the selected approach because it puts all app source in one repository while preserving independent apps and packages.
2. One large Omarchy desktop application containing the file manager, editor, calculator, media tools, PDF reader, disk manager, and secrets UI. This conflicts with the existing small-app design and would force unrelated workflows into one executable.
3. Keep app source repositories separate and create an umbrella repository using Git submodules or package references. This does not satisfy the request to put all app source in one repository.

## App Scope

The monorepo will contain every Omarchy-owned desktop app in C++, converting Gliff from Rust, plus three new first-party components: `omadoc` for PDF viewing and supported interactive PDF forms; `omadisk` for disk inspection, SMART health, partitioning, and formatting; and `omasecrets` for the Secret Service and XDG Secret portal. Signed remains the app for adding signatures and filling non-interactive PDFs. Existing default MIME and package behavior will move to the new apps only after their replacements are integrated.

The initial implementation order is repository and app inventory, establish the C++ monorepo and import the existing C++ apps, rewrite Gliff in C++, build the PDF reader and disk utility, build the secrets service, integrate shared packaging, then remove GNOME defaults and add upgrade migrations. This order keeps each app independently reviewable; the secrets service receives its own threat model and security review before implementation.

## GNOME Removal Map

- Replace the default PDF MIME handler and Papers window IDs with `omadoc`; replace GNOME Disks IDs and package with `omadisk`.
- Replace `gnome-keyring`, its initialized keyring files, SDDM PAM edits, browser `gnome-libsecret` flags, and Secret portal routing with `omasecrets`; migrate saved browser and application secrets without exposing plaintext.
- Replace `omarchy-theme-set-gnome`, first-run `gsettings` calls, and GTK text scaling through `org.gnome.desktop.interface` with GTK-supported configuration that does not require GNOME schemas or dconf.
- Move the LocalSend and transcode context actions from Nautilus Python extensions into Folio, then stop installing those extensions.
- Remove GNOME-only package entries and GNOME window matching. Keep GTK, the GTK portal backend, generic freedesktop portals, and historical GNOME identifiers inside immutable migrations where they are needed to recognize old installations.
- Add forward migration behavior for existing MIME associations, browser password-store flags, PAM entries, keyring state, first-run marker state, and copied Nautilus extensions.

## Decisions Left to the Builder

- Use Poppler Qt6 for Omadoc: its API renders pages, exposes AcroForm fields and their normalized page rectangles, and supports saving changed documents. XFA is unsupported upstream, so the app will report XFA forms as unsupported. The Qt6 binding is GPL-2-or-later; Omadoc will carry a matching license while the other apps keep their existing licenses. The `poppler-qt6` split package is available on x86_64 Arch and aarch64 Arch Linux ARM. Sources: [Poppler Qt6 API](https://poppler.freedesktop.org/api/qt6/), [Poppler form field API](https://poppler.freedesktop.org/api/qt6/classPoppler_1_1FormField.html), [Poppler license in the Qt6 header](https://poppler.freedesktop.org/api/qt6/poppler-qt6_8h_source.html), [Arch Linux package](https://archlinux.org/packages/extra/x86_64/poppler/), [Arch Linux ARM package](https://archlinuxarm.org/packages/aarch64/poppler).
- Build Omadisk as a Qt D-Bus client of UDisks 2. UDisks exposes partitioning, formatting, filesystem mounting, and ATA/NVMe SMART over its system-bus API; UDisks performs the polkit authorization while Omadisk remains an unprivileged user process. Omadisk protects system drives and asks before destructive operations. Sources: [UDisks Block API](https://storaged.org/udisks/docs/gdbus-org.freedesktop.UDisks2.Block.html), [PartitionTable API](https://storaged.org/udisks/docs/gdbus-org.freedesktop.UDisks2.PartitionTable.html), [Filesystem API](https://storaged.org/udisks/docs/gdbus-org.freedesktop.UDisks2.Filesystem.html), [ATA SMART API](https://storaged.org/udisks/docs/gdbus-org.freedesktop.UDisks2.Drive.Ata.html), [NVMe SMART API](https://storaged.org/udisks/docs/gdbus-org.freedesktop.UDisks2.NVMe.Controller.html), and [UDisks authorization actions](https://storaged.org/udisks/docs/udisks-polkit-actions.html).
- Use a root CMake project that can build a single app target and install only that app's files. Do not extract shared libraries until the imported apps build in place.
- Preserve app-level licenses, authorship, and Git history during local consolidation.
- Keep the Secret Service compatible with current browser and portal clients, but require a deliberate unlock/storage model rather than silently retaining the passwordless GNOME Keyring design.

## Acceptance

- All Omarchy-owned desktop app source and the three replacements reside in one local C++ monorepo; no source is left only in submodules.
- Each app remains a separately selectable build and package target.
- No GNOME desktop app, GNOME-specific runtime service, GNOME settings schema, Nautilus extension, or GNOME-only browser/keyring backend is required by Omarchy's default runtime after migration; GTK apps remain usable.
- The PDF reader opens PDFs by default, navigates and searches documents, and fills the interactive forms supported by the current default viewer; Signed continues to own signatures and non-interactive PDF annotation.
- The disk utility provides the documented disk inspection, SMART, partition, and format workflows without running as root.
- The C++ secrets service provides the required Secret Service and Secret portal interfaces, stores secrets encrypted at rest, and documents the unlock and legacy-data migration behavior.
- No KDE application, KDE service, or KDE portal backend is introduced.
- Package recipes can build each app independently from the monorepo, and clean installs and upgrades converge on the same GNOME-free defaults.
