**English** · [Türkçe](tr/future.tr.md)

# DevDock — Feature Plan

Detailed feature specification for **DevDock**, a native macOS app (main window + menu bar) for managing local development projects, port rules, live open/closed status, and embedded terminal output without opening `Terminal.app`.

> **Stage:** Idea & planning. No implementation code is written until Doğukan explicitly approves moving to implementation.

## Feature Overview

| Area | Feature | Purpose |
| --- | --- | --- |
| **Rules** | Multi-service projects | Group `frontend`, `api`, `worker`, `docker`, etc. under one project |
| **Rules** | Default or custom port | Launch on default port or override per run (`PORT` / `{PORT}`) |
| **Rules** | Auto-detection on import | Suggest commands from `package.json`, `pyproject.toml`, `Package.swift`, `docker-compose.yml` |
| **Rules** | Env & `.env` support | Per-service env vars + safe `.env` preview |
| **Status & Ports** | Live open/closed view | State, port, PID, CPU/RAM, uptime per service |
| **Status & Ports** | Port conflict guard | Warn before launch, show blocker process, free port or pick next free |
| **Status & Ports** | External process detection | Detect project ports started outside DevDock via `lsof` |
| **Status & Ports** | Clean shutdown | Terminate full process group (`SIGTERM` → `SIGKILL`) with no orphans |
| **Terminal** | Embedded console & logs | Live colored `stdout`/`stderr`, split view, search/filter, optional PTY |
| **Workflow** | Menu bar quick controls | See running projects and start/stop/open URL without opening main window |
| **Workflow** | Group launch (Profile / Stack) | Start all project services in order or stop all with one click |
| **Workflow** | Quick shortcuts & scanner | Open in Finder/IDE/browser; scan `~/Documents/Projects` for 1-click import |

---

## 1. Project & Service Rules

### Multi-service projects
- A single project entry can contain multiple independent services (e.g., `frontend`, `api`, `worker`, `docker`, `db`).
- Each service defines its own display name, run command, optional relative working directory (e.g., `web/`, `backend/`), startup order priority, and optional health/open URL (`http://localhost:{PORT}`).
- Services can be started or stopped individually or as part of a project stack.

### Default or custom port
- Every service can declare a **default port** (e.g., `3000`, `8000`, `5173`) and an optional **per-run custom port override** directly from the project card or launch popover.
- Port injection supports two mechanisms simultaneously:
  1. **Environment variable:** Sets `PORT=<port>` by default (or a custom variable name such as `VITE_PORT`, `API_PORT`).
  2. **Command placeholder:** Replaces `{PORT}` inside the command string (e.g., `uvicorn app:app --port {PORT}` or `npm run dev -- --port {PORT}`).
- Quick toggle lets the user revert to the default port or save the custom port as the new default.

### Auto-detection on import
- When a project folder is added (or imported from the workspace scanner), DevDock inspects known project files and proposes editable service rules:
  - `package.json` — Reads `scripts` (`dev`, `start`, `preview`, `serve`) and detects package manager (`pnpm`, `bun`, `yarn`, `npm`) from lockfiles.
  - `pyproject.toml` / `requirements.txt` — Detects `uvicorn`, `fastapi`, `flask`, `django` (`manage.py`), `streamlit`, or local `.venv` Python entrypoints.
  - `Package.swift` — Detects executable targets and suggests `swift run <Target>`.
  - `docker-compose.yml` / `compose.yaml` — Suggests `docker compose up` and parses exposed host ports.
- Auto-detected rules are always shown as editable suggestions before saving; nothing runs automatically on import.

### Environment variables & `.env` support
- Services support custom key-value environment variables injected at launch time.
- If the project or service directory contains `.env` / `.env.local`, DevDock provides a **read-only preview** with secret values masked by default (revealable per row with one click).
- Env values and `.env` contents stay local and are never logged or exported unmasked.

---

## 2. Live Port & Process Status

### Live open/closed view
- Selecting a project shows a clear status row for each defined service:
  - **State badge:** `Running`, `Starting`, `Stopped`, `Failed (exit code)`, or `External`.
  - **Port & URL:** Active bound port(s) with one-click copy or open in browser.
  - **Process metrics:** PID, uptime (e.g., `14m 32s`), live CPU %, and memory (RAM) usage sampled periodically while visible.

### Port conflict guard
- Before launching a service with a configured port, DevDock checks whether that TCP port is already in `LISTEN` state.
- If the port is occupied, launch pauses and displays a conflict prompt showing the blocking process name, PID, and command path, with three actions:
  1. **Free Port:** Sends `SIGTERM` (and `SIGKILL` fallback if confirmed) to the blocking process, then starts the service.
  2. **Use Next Free Port:** Finds the next available port (e.g., `3000` → `3001`), applies it as a one-time override, and starts the service.
  3. **Cancel:** Leaves the existing process untouched.

### External process detection
- Uses `lsof -iTCP -sTCP:LISTEN -nP` (plus process working directory / command inspection) to detect servers started outside DevDock (e.g., from `Terminal.app`, VS Code, or Antigravity).
- Matching services appear as **External (Running)** on the project card so the user sees what is already open, which port it occupies, and can still open its URL or stop it cleanly.

### Clean shutdown
- Services launched by DevDock run in their own process group (`setpgid`).
- Stopping a service sends `SIGTERM` to the entire process group first so child processes (Node/Vite workers, Python reloaders, `npm` subshells) exit cleanly.
- If processes do not exit within a short grace period (e.g., 3 seconds), DevDock escalates to `SIGKILL` on the remaining group members so no orphan processes stay bound to ports.

---

## 3. Embedded Terminal & Log Tracking

- **Per-service live console:** Captures live `stdout`/`stderr` inside the app without opening `Terminal.app`, preserving ANSI colors and timestamps.
- **Split view:** Pin 2–3 running services side by side (e.g., `frontend` + `api`) to follow correlated requests in real time.
- **Search, filter & links:** Live text search, `ERROR`/`WARN` filter chips, auto-scroll toggle, clear/copy log buffer, and clickable `http://localhost:...` links.
- **Optional interactive PTY:** Support `forkpty`-backed interactive sessions when a service needs stdin (`Ctrl+C`, confirmation prompts, interactive CLIs).

---

## 4. Workflow & Quality of Life

### Menu bar quick controls
- Persistent menu bar icon shows the count of currently running services/projects.
- Clicking the menu bar icon opens a compact popover listing running and favorite projects with one-click **Start**, **Stop**, **Restart**, **Open in Browser**, and **Show Main Window** actions — without needing to keep the main window open.

### Group launch (Profile / Stack)
- Each project supports one-click **Start All** and **Stop All** actions.
- Services can be grouped into named profiles/stacks (e.g., `Full Stack`, `API Only`, `Frontend + Mock`) with ordered startup (optional delay or "wait until port listens" before starting the next service).

### Quick shortcuts & project scanner
- One-click actions on every project card:
  - **Open in Finder**
  - **Open in IDE / Editor** (configurable default editor)
  - **Open in Browser** (`http://localhost:<effectivePort>`)
  - **Copy Local URL / Path**
- **Workspace scanner:** Scans `~/Documents/Projects` (and user-added root folders), lists untracked projects with auto-detected rule previews, and supports **one-click import** into DevDock.

### Native macOS design
- Built with Swift 6, SwiftUI + AppKit, Liquid Glass on macOS 26+, system light/dark appearance, flat colors (no gradients), and full English + Turkish localization.
