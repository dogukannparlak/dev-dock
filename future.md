**English** · [Türkçe](tr/future.tr.md)

# DevDock — Feature Plan

Planned feature set for **DevDock**, a native macOS app (main window + menu bar) for managing local development projects, port rules, live status, and embedded terminal output without opening `Terminal.app`.

> **Stage:** Idea & planning. No further implementation until explicitly approved.

## 1. Project & Service Rules

- **Multi-service projects:** Define one or more services under a single project (e.g., `frontend`, `api`, `worker`, `docker`).
- **Default or custom port:** Launch any service on its default port or override it per run via `PORT` (or custom env var) and `{PORT}` command templating.
- **Auto-detection on import:** When a folder is added (or scanned from `~/Documents/Projects`), inspect `package.json`, `pyproject.toml`, `Package.swift`, and `docker-compose.yml` to suggest ready-to-edit run rules.
- **Environment & `.env` support:** Per-service environment variables and read-only `.env` preview.

## 2. Live Port & Process Status

- **Open/closed overview:** For the selected project, show each service's live state (running/stopped/starting/failed), bound port, PID, uptime, and CPU/RAM usage.
- **Port conflict detection:** Check whether the target port is already in use before launch, show which process holds it, and offer one-click **Free Port** or **Use Next Free Port**.
- **External process detection:** Use `lsof` to detect project ports started outside DevDock (e.g., from `Terminal.app` or an IDE) so the status view stays accurate.
- **Clean shutdown:** Track process groups so stopping a service cleanly terminates child processes (`SIGTERM` → `SIGKILL`) without leaving orphan servers.

## 3. Embedded Terminal & Log Tracking

- **Per-service live console:** Follow live `stdout`/`stderr` output inside the app without opening `Terminal.app`, with ANSI color rendering.
- **Split view:** Watch 2–3 services side by side (e.g., frontend + backend).
- **Search & filtering:** Live text search, `ERROR`/`WARN` filtering, clear/copy logs, and clickable `http://localhost:...` links.
- **Optional interactive PTY:** Support `forkpty`-backed interactive input (`Ctrl+C`, prompts, ad-hoc commands) when needed.

## 4. Workflow & Quality of Life

- **Menu bar quick controls:** See running services and start/stop/open URLs without opening the main window.
- **Stack / group actions:** Start or stop all services of a project with a single click.
- **Quick shortcuts:** Open project folder in Finder, preferred IDE/editor, or browser.
- **Native macOS design:** Swift 6, SwiftUI + AppKit, Liquid Glass on macOS 26+, system light/dark mode, flat colors (no gradients), EN + TR localization.
