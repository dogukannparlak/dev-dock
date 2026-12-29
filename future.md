**English** · [Türkçe](tr/future.tr.md)

# DevDock — Feature Plan

Detailed feature specification for **DevDock**, a native macOS app (main window + menu bar) for managing local development projects, port rules, live open/closed status, and embedded terminal output without opening `Terminal.app`.

Every feature below is cross-referenced against [docs/similar-apps.md](docs/similar-apps.md) using three markers:
- **✓ In similar apps** — Same core capability exists in one or more apps in `similar-apps.md`.
- **◐ Partial overlap** — Similar apps cover part of the workflow, while DevDock extends or combines it.
- **★ DevDock focus** — Not directly covered in the same form by the listed apps.

> **Stage:** Idea & planning. No implementation code is written until Doğukan explicitly approves moving to implementation.

## Feature Overview & Similar-Apps Comparison

| Area | Feature | Purpose | Similar apps ([details](docs/similar-apps.md)) |
| --- | --- | --- | --- |
| **Rules** | Multi-service projects | Group `frontend`, `api`, `worker`, `docker`, etc. under one project | ✓ `localhost`, `process-compose`, `mprocs`, `Portlivo` |
| **Rules** | Default or custom port | Launch on default port or override per run (`PORT` / `{PORT}`) | ★ DevDock focus *(most peers only monitor already-running ports)* |
| **Rules** | Auto-detection on import | Suggest editable launch commands from project manifests | ◐ `localhost`, `PortRadar`, `PortGuard`, `PortKiller`, `Ports` |
| **Rules** | Env & `.env` support | Per-service env vars + masked read-only `.env` preview | ✓ `localhost` |
| **Status & Ports** | Live open/closed view | State, port, PID, CPU/RAM, uptime for both running & stopped services | ◐ `PortRadar`, `PortGuard`, `Ports`, `TidyPorts`, `Portlivo` |
| **Status & Ports** | Port conflict guard | Warn before launch, show blocker, free port or pick next free | ◐ `Portlivo`, `PortGuard` |
| **Status & Ports** | External process detection | Detect project ports started outside DevDock (`lsof` / `libproc`) | ✓ `PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` |
| **Status & Ports** | Clean shutdown | Terminate full process group (`SIGTERM` → `SIGKILL`) with no orphans | ✓ `Portman`, `PortRadar` |
| **Terminal** | Embedded console & logs | Live ANSI `stdout`/`stderr`, split view, search/filter, optional PTY | ✓ `localhost`, `mprocs`, `Portlivo`, `process-compose` |
| **Workflow** | Menu bar quick controls | See running projects and start/stop/open URL without main window | ◐ `PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` |
| **Workflow** | Group launch (Profile / Stack) | Start project services in order or stop all with one click | ✓ `process-compose`, `localhost`, `Ports` *(bulk kill)* |
| **Workflow** | Quick shortcuts & scanner | Open in Finder/IDE/browser; scan `~/Documents/Projects` for 1-click import | ◐ `Ports`, `Portman`, `PortKiller`, `Portlivo` |

---

## 1. Project & Service Rules

### Multi-service projects
- **Marker:** ✓ In similar apps (`localhost`, `process-compose`, `mprocs`, `Portlivo`)
- **What it solves:** Real projects rarely consist of a single command; running frontend, backend API, background worker, and Docker containers in separate terminal tabs is repetitive and error-prone.
- **How it works:**
  - A single project entry holds an ordered list of independent services (e.g., `frontend`, `api`, `worker`, `docker`, `db`).
  - Each service defines: display name, shell command, optional relative working directory (e.g., `web/`, `backend/`), startup order priority, and optional local URL template (`http://localhost:{PORT}`).
  - Services can be toggled individually or launched/stopped together as a project stack.
- **DevDock difference:** Keeps rules in a native macOS GUI + menu bar instead of YAML-only CLIs (`process-compose`, `mprocs`).

### Default or custom port
- **Marker:** ★ DevDock focus *(peers primarily monitor already-running ports or execute static commands)*
- **What it solves:** Avoiding manual flag editing (`--port 3001`, `PORT=8081`) when testing two projects that default to the same port.
- **How it works:**
  - Every service stores a **default port** (e.g., `3000`, `8000`, `5173`) and allows a **per-run custom port override** directly on the project card or launch popover.
  - Supports two injection mechanisms simultaneously:
    1. **Environment variable:** Injects `PORT=<port>` by default, or a custom variable name (`VITE_PORT`, `API_PORT`, `FLASK_RUN_PORT`).
    2. **Command placeholder:** Replaces `{PORT}` inside the command string (e.g., `uvicorn app:app --port {PORT}` or `npm run dev -- --port {PORT}`).
  - One-click actions revert back to the default port or promote the custom port to become the new default.

### Auto-detection on import
- **Marker:** ◐ Partial overlap (`localhost`, `PortRadar`, `PortGuard`, `PortKiller`, `Ports` detect stacks of running processes; DevDock also generates pre-launch rules from manifests)
- **What it solves:** Eliminating manual command typing when onboarding dozens of local repositories.
- **How it works:**
  - When a folder is added, DevDock inspects project manifests and proposes editable service rules:
    - `package.json` — Reads `scripts` (`dev`, `start`, `preview`, `serve`) and picks the package manager (`pnpm`, `bun`, `yarn`, `npm`) from lockfiles.
    - `pyproject.toml` / `requirements.txt` — Detects `uvicorn`, `fastapi`, `flask`, `django` (`manage.py`), `streamlit`, or local `.venv` entrypoints.
    - `Package.swift` — Finds executable targets and proposes `swift run <Target>`.
    - `docker-compose.yml` / `compose.yaml` — Suggests `docker compose up` and parses mapped host ports.
  - **Safety rule:** Suggestions are always previewed and editable before saving; DevDock never executes a command automatically on import.

### Environment variables & `.env` support
- **Marker:** ✓ In similar apps (`localhost`)
- **What it solves:** Checking which env values a service will receive without opening hidden `.env` files in an editor.
- **How it works:**
  - Supports custom per-service key-value overrides injected at process launch.
  - When `.env` or `.env.local` exists in the project/service directory, displays a **read-only preview** with values masked by default (`••••••`) and revealable per row on click.
  - **Privacy rule:** Env values and `.env` contents stay local and are never written to plain logs or unmasked exports.

---

## 2. Live Port & Process Status

### Live open/closed view
- **Marker:** ◐ Partial overlap (`PortRadar`, `PortGuard`, `Ports`, `TidyPorts`, `Portlivo` show live metrics for open ports; DevDock shows both **open and closed** configured services per project)
- **What it solves:** Answering "what is currently running and what is stopped for this project?" in a single glance.
- **How it works:**
  - Selecting a project lists every configured service with:
    - **State badge:** `Running`, `Starting`, `Stopped`, `Failed (exit code)`, or `External`.
    - **Port & URL:** Active bound port(s) with one-click copy or open in browser.
    - **Live metrics:** PID, uptime (e.g., `14m 32s`), CPU %, and RAM usage sampled while the view is visible.

### Port conflict guard
- **Marker:** ◐ Partial overlap (`Portlivo` has "Kill Holder & Retry", `PortGuard` helps find and stop conflicts; DevDock adds non-destructive **Use Next Free Port**)
- **What it solves:** Preventing cryptic `EADDRINUSE` crashes when another project or stale server already holds the target port.
- **How it works:**
  - Before starting a service with a configured port, DevDock checks if that TCP port is already in `LISTEN` state.
  - If occupied, launch pauses and shows the blocking process name, PID, and command path with three choices:
    1. **Free Port:** Sends `SIGTERM` (with confirmed `SIGKILL` fallback) to the blocker, then launches the service.
    2. **Use Next Free Port:** Finds the next free port (e.g., `3000` → `3001`), applies it as a one-time override, and launches without touching the existing process.
    3. **Cancel:** Aborts launch cleanly.

### External process detection
- **Marker:** ✓ In similar apps (`PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts`)
- **What it solves:** Keeping the dashboard truthful even when a server was started from `Terminal.app`, VS Code, or an AI coding agent.
- **How it works:**
  - Inspects listening TCP sockets (`lsof -iTCP -sTCP:LISTEN -nP`, with potential `libproc` optimization as in `PortTray`) and matches working directory / command line to registered projects.
  - Matched processes appear on the project card as **External (Running)**, allowing the user to view the port, open its URL, or stop it.

### Clean shutdown
- **Marker:** ✓ In similar apps (`Portman`, `PortRadar`)
- **What it solves:** Stopping `npm run dev` or `uvicorn --reload` often leaves child processes alive and still holding ports.
- **How it works:**
  - Every service launched by DevDock runs in its own process group (`setpgid`).
  - Stopping a service sends `SIGTERM` to the entire process group first for graceful cleanup.
  - If any group member stays alive after a short grace period (e.g., 3 seconds), DevDock escalates to `SIGKILL` so no orphan server remains bound to the port.

---

## 3. Embedded Terminal & Log Tracking

- **Marker:** ✓ In similar apps (`localhost`, `mprocs`, `Portlivo`, `process-compose`)
- **What it solves:** Following server output, build errors, and request logs without juggling `Terminal.app` windows.
- **How it works:**
  - **Per-service live console:** Streams `stdout`/`stderr` inside DevDock with ANSI color rendering and optional timestamps.
  - **Split view:** Pin 2–3 services side by side (e.g., `frontend` + `api`) to watch correlated requests in real time.
  - **Search, filter & links:** Live text search, `ERROR`/`WARN` filter chips, auto-scroll lock, clear/copy log buffer, and clickable `http://localhost:...` links.
  - **Optional interactive PTY:** Supports `forkpty`-backed interactive sessions when a process requires keyboard input (`Ctrl+C`, `y/n` prompts, interactive CLIs).

---

## 4. Workflow & Quality of Life

### Menu bar quick controls
- **Marker:** ◐ Partial overlap (`PortRadar`, `PortGuard`, `PortTray`, `PortKiller`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` — most focus on monitoring/killing; DevDock also launches configured projects/stacks)
- **What it solves:** Everyday start/stop/open actions without switching spaces or keeping the main dashboard window open.
- **How it works:**
  - Menu bar icon displays a live count of running services.
  - Clicking opens a compact popover with running and favorite projects, offering one-click **Start**, **Stop**, **Restart**, **Open in Browser**, and **Show Main Window**.

### Group launch (Profile / Stack)
- **Marker:** ✓ In similar apps (`process-compose`, `localhost`, `Ports` for bulk kill)
- **What it solves:** Launching multi-tier projects (e.g., DB → API → Frontend) in the right sequence without clicking three separate buttons.
- **How it works:**
  - Every project offers one-click **Start All** and **Stop All**.
  - Supports named profiles/stacks (e.g., `Full Stack`, `API Only`, `Frontend + Mock`) with ordered startup and an optional wait condition (delay or "wait until previous service's port listens").

### Quick shortcuts & project scanner
- **Marker:** ◐ Partial overlap (`Ports` open-terminal, `Portman` copy actions, `PortKiller`/`Portlivo` Git project mapping; automated `~/Documents/Projects` bulk scanner is DevDock-specific)
- **What it solves:** Moving quickly between running servers, code, and folders across 30+ local repositories.
- **How it works:**
  - One-click actions on every project card: **Open in Finder**, **Open in IDE / Editor** (configurable), **Open in Browser** (`http://localhost:<effectivePort>`), and **Copy URL / Path**.
  - **Workspace scanner:** Scans `~/Documents/Projects` (and user-added root folders), lists untracked repositories with auto-detected rule previews, and supports **one-click import**.

### Native macOS design
- Swift 6, SwiftUI + AppKit, Liquid Glass on macOS 26+, system light/dark appearance, flat colors (no gradients), and full English + Turkish localization.

---

## Not Yet in `future.md` (Candidates from `similar-apps.md`)

These ideas appear in [docs/similar-apps.md](docs/similar-apps.md) and are **not yet committed** to `future.md` — listed here for future triage:

| Priority | Candidate feature | Reference apps |
| --- | --- | --- |
| High fit | Direct `libproc` port scanning + sleep-aware polling | `PortTray` |
| High fit | Global quick-search palette (`⌃⌘P` / `⌥⌘P`) | `PortRadar`, `PortGuard`, `Portlivo` |
| High fit | Smart framework & active Git-branch tagging | `PortRadar`, `PortKiller`, `Portlivo` |
| High fit | Pinned port watchlist (`:3000`, `:5173`, `:8000`) | `PortRadar` |
| High fit | HTTP/TCP readiness health checks & auto-restart policies | `process-compose`, `Portlivo` |
| Optional | Docker containers & Homebrew services view | `PortKiller`, `ServBay` |
| Optional | Companion CLI + Homebrew Cask distribution | `PortRadar`, `Portlivo` |
| Optional | Read-only MCP server for AI coding agents | `Portlivo`, `process-compose` |
| Optional | Local `.local` domains & HTTPS reverse proxy | `LocalCan`, `Laravel Herd` |
| Optional | Desktop notifications on crash or port conflict | `PortKiller` |
