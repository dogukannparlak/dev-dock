# Changelog

All notable changes to DevDock will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed
- Service cards show the configured port after a temporary run stops. Port numbers and PIDs display without digit grouping.

### Changed
- Revised the bilingual feature plan with verified competitor overlap and MVP rules for service lifecycle, TCP port ownership and environment resolution.
- Rechecked the bilingual competitor comparison against primary sources, corrected overlap ratings, and added Portless, productdevbook’s PortKiller, and additional candidate features.
- Added `future.md` overlap markers (`✓`, `◐`, `○`) to every app table row and candidate feature in `docs/similar-apps.md` and `tr/similar-apps.tr.md`.
- Cross-referenced every planned feature in `future.md` and `tr/future.tr.md` against `docs/similar-apps.md` / `tr/similar-apps.tr.md` with overlap markers (`✓`, `◐`, `★`), expanded "what it solves / how it works" explanations, and added a summary table of remaining candidate features.

### Added
- Local macOS installer that packages the release executable, localization bundle and a custom app icon.
- Editable folder suggestions and bulk imports from multiple workspace roots.
- External and managed listener inventory, adaptive scans, process diagnostics and confirmed port actions.
- Browser templates, HTTP and output readiness checks, project shortcuts, favorites and a searchable action palette.
- Menu bar running count and pinned ports, split searchable ANSI logs and optional interactive PTY sessions.
- Editable managed manifests in a per-project application directory, with previews bound to the registered project root.
- Versioned project manifest import with explicit review and an export preview that excludes local environment data.
- First MVP slice with modular service supervision, TCP conflict handling, opt-in dotenv resolution, masked output, and a shared workspace/menu bar runtime.
- Bilingual competitor research and similar apps reference (`docs/similar-apps.md`, `tr/similar-apps.tr.md`) with candidate features for DevDock.
- Detailed feature specifications in `future.md` and `tr/future.tr.md` (multi-service rules, port override/conflict guard, external `lsof` detection, process-group clean shutdown, menu bar controls, profiles/stacks, shortcuts & project scanner).
- Standardized bilingual agent instructions (`AGENTS.md`, `tr/AGENTS.tr.md`) and `CLAUDE.md` pointer via `agents-md` skill.
- Bilingual feature plan (`future.md`, `tr/future.tr.md`) and planning-only guard in `AGENTS.md`.
- Initial Swift 6 macOS Swift Package scaffold (`DevDockCore`, `DevDock`, `DevDockCoreTests`).
- Core models (`ProjectDefinition`, `ServiceRule`, `ServiceRuntimeState`) with default/override port resolution and safe JSON decoding.
- Bilingual `README` and `docs/ARCHITECTURE` documentation.
