**English** · [Türkçe](tr/future.tr.md)

# DevDock — Feature Plan

Detailed feature specification for **DevDock**, a native macOS app (main window + menu bar) for managing local development projects, port rules, live open/closed status, and embedded terminal output without opening `Terminal.app`.

The comparison uses [the similar-apps research](docs/similar-apps.md) and three markers.

- **✓ In similar apps** — Same core capability exists in one or more apps in `similar-apps.md`.
- **◐ Partial overlap** — Similar apps cover part of the workflow, while DevDock extends or combines it.
- **★ DevDock focus** — A workflow whose exact form was not confirmed in the compared apps.

> **Stage:** MVP core is implemented; current focus is UX polish, missing interface flows and fixing review findings. See the [UX review](docs/ux-review.md) and [README](README.md) for current coverage.

## Feature Overview & Similar-Apps Comparison

| Area | Feature | Purpose | Similar apps ([details](docs/similar-apps.md)) |
| --- | --- | --- | --- |
| **Rules** | Multi-service projects | Run servers, workers and one-shot jobs under one project | ✓ `localhost`, `process-compose`, `dekit` |
| **Rules** | Default or custom port | Choose a port for a single run and pass it to the command | ◐ `localhost` (conflict-time override), `Portless` (automatic assignment) |
| **Rules** | Launch-rule suggestions | Suggest editable launch commands from a selected folder | ✓ `localhost`, `Portlivo` |
| **Rules** | Environment and `.env` | Resolve launch variables and preview values with masking | ◐ `localhost` (service variables, environment profiles and OS secret store) |
| **Status & Ports** | Service and listener state | Show configured services, readiness, actual listeners and external processes | ✓ `localhost` (service and listener state) · ◐ `PortRadar`, `PortGuard`, `Ports`, `TidyPorts` (listener metrics) |
| **Status & Ports** | Port conflict guard | Identify the holder and offer a different port or a confirmed stop | ✓ `localhost` · ◐ `Portlivo`, `PortGuard` |
| **Status & Ports** | External process detection | Discover local listeners and associate them with projects when possible | ✓ `localhost`, `PortRadar`, `PortGuard`, `PortTray`, `Portman`, `Portlivo`, `Ports`, `TidyPorts` |
| **Status & Ports** | Managed shutdown | Stop the launched service and its child processes | ✓ `localhost` (process tree) · ◐ `Portman`, `PortRadar` (signals to the listener) |
| **Terminal** | Embedded console and logs | Show live output, with search, split view and optional PTY | ✓ `localhost`, `process-compose` (logs) · ◐ `Portlivo` (tailing), `mprocs` (interactive panes) |
| **Workflow** | Menu bar controls | Monitor, start, stop and open configured services | ✓ `localhost`, `Portlivo` · ◐ `Ports`, `TidyPorts` (monitor and stop) |
| **Workflow** | Group launch and stop | Start an ordered stack and stop its managed services | ✓ `localhost`, `process-compose`, `dekit` · ◐ `Ports` (bulk stop only) |
| **Workflow** | Shortcuts and workspace scanner | Open project resources and preview bulk imports across configured roots | ◐ `Portlivo`, `Ports`, `Portman` (quick actions) · ★ multi-root bulk import in this comparison |

## MVP scope

The first release covers manually configured projects and reviewed suggestions for a selected folder, one ordered stack per project, service and listener status, port overrides, per-service environment resolution, and live per-service logs. The main window and menu bar share the same start/stop behavior. Multi-root import, split console and interactive PTY are also available. Named stacks remain a follow-on.

## 1. Project & Service Rules

Manual [manifest import and export](README.md#project-manifest) use a scoped preview and explicit save. Managed manifests may live in an application-owned directory with an explicit link to the registered project root.

### Multi-service projects

- [x] A project has an ordered list of services. Each service has a display name, command and working directory, defaulting to the project root. A service can be a long-running **server or worker**, or a **one-shot job** such as a migration.
- [x] A long-running service may have one configured TCP port. A worker can run without a port. One-shot jobs have no port requirement. Browser actions require a valid URL.
- [x] A service can configure an optional browser URL template; portless entries explicitly show that no port is configured.
- [x] Allow one in-flight run per service. Repeated Start requests reuse its current status. Restart waits for its prior run to stop and reuses the current run's selected port unless a new value is chosen.

### Default or custom port

- [x] Accept integer ports from `1` through `65535`. Resolve the current run's requested port from its override first, then the service default. Saving an override as the new default requires an explicit action.
- [x] A service opts into passing the effective port through `PORT` or a configured environment key, through the numeric `{PORT}` command placeholder, or through both. A service with a fixed command can monitor its configured port. Override and next-free actions require at least one configured way to pass the port.
- [x] A missing port leaves the inheritance rules for environment variables intact and creates no port injection. A command with an unresolved `{PORT}` or an invalid port fails validation before launch.
- [x] Requested and observed listener values are shown separately. An unexpected listener remains visible for diagnosis and does not satisfy the configured TCP readiness check.
- [x] A browser URL template containing `{PORT}` resolves against the listener verified for the current run.

### Auto-detection on import
- **Comparison:** ✓ `localhost` and `Portlivo` suggest commands from a folder. `PortGuard` scans configured ports and conflicts. Runtime stack detection is a separate capability.
- **What it solves:** Eliminating manual command typing when onboarding dozens of local repositories.
- **How it works:**
  - [x] When a folder is added, DevDock inspects project manifests and proposes editable service rules:
    - [x] `package.json` — Reads `scripts` (`dev`, `start`, `preview`, `serve`) and picks the package manager (`pnpm`, `bun`, `yarn`, `npm`) from lockfiles.
    - [x] `pyproject.toml` / `requirements.txt` — Detects `uvicorn`, `fastapi`, `flask`, `django` (`manage.py`), `streamlit`, or local `.venv` entrypoints.
    - [x] `Package.swift` — Finds executable targets and proposes `swift run <Target>`.
    - [x] `docker-compose.yml` / `compose.yaml` — Suggests `docker compose up` and parses mapped host ports.
  - [x] **Safety rule:** Suggestions are always previewed and editable before saving; DevDock never executes a command automatically on import.

### Environment variables & `.env` support

- [x] Loading files through DevDock is opt-in per service. When enabled, read `.env` and `.env.local` from the project root and the service working directory at each launch. Read each distinct file once. Missing files are skipped and unreadable or malformed files block the launch with the file and line where available.
- [x] Later sources win in this order: inherited launch environment → project `.env` → project `.env.local` → service `.env` → service `.env.local` → explicit service variables → the effective port under the configured injection key, if enabled. Apply this final environment to the service command. Frameworks may independently load or override values inside the child process.
- [x] Accept blank lines, comments and single-line `NAME=value` assignments with optional matching quotes. Treat values as data. Shell execution, variable expansion and multiline values are excluded from DevDock's loader. Later assignments in a file win, including an explicitly empty value.
- [x] Show a read-only preview with the winning source and values masked by default. Per-row reveal is temporary. DevDock keeps loaded values in memory, leaves source files intact and excludes those values from saved project rules and diagnostic metadata. Explicit service values saved in project settings are for nonsecret configuration. Store secrets in local env files.
- [x] DevDock masks exact occurrences of nonempty values loaded from env files in the visible and copied output, including across output chunks. A child can transform a secret before printing it, so the live log buffer remains in memory and the MVP provides no automatic log export. Errors report keys, file paths and line numbers without echoing value text.

---

## 2. Live Port & Process Status

### Service and listener state

- [x] Show `Stopped`, `Starting`, `Running`, `Stopping`, `Completed`, `Failed` or `Blocked` for managed services. A held port alone does not make a configured service Running.
- [x] Display external listeners separately with an `External` label.
- [x] A worker becomes Running when spawned. A port-bound service stays Starting until its own process group owns the expected TCP listener. A one-shot job stays Running until exit, then becomes Completed on exit 0 or Failed on a nonzero exit, showing the exit code.
- [x] Show the exit signal in the UI when available.
- [x] Use TCP listener data from `lsof` for the MVP. Show the verified address and port, keeping configured values distinguishable from observed values.
- [x] Show PID, uptime and available CPU and memory for live processes; display an unknown status for measurements that cannot be inspected.
- [x] **✓ Adaptive port scanning** *(PortTray, PortGuard)*: Measure `lsof` and `libproc` before choosing a scanner; refresh on open, reduce scanning while only the badge is visible, and suspend on lock or sleep.
- [x] **✓ Framework, worktree and launch attribution** *(PortRadar, Portlivo, TidyPorts)*: Show the detected stack, checkout and originating terminal or editor when identifiable; keep simultaneous worktrees of one repo distinct.

### Port conflict guard

- [x] Check the requested TCP port before spawning, across IPv4 and IPv6. Treat any listener on that port as a potential conflict in the MVP. Serialize DevDock launches that request the same port. Check again immediately before spawn and verify the expected listener after launch. If another process takes the port in the meantime, report the conflict and avoid treating its listener as readiness.
- [x] Show the blocking address, PID and process identity where available. Offer Cancel, a manually chosen port, or the next candidate among the following 100 ports, stopping at `65535`. The latter two apply to this run only and require a configured injection mechanism. If the scan has no result or port ownership cannot be verified, surface that state without silently switching ports.
- [x] Require an explicit confirmation to stop an eligible holder. Recheck ownership and identity using the PID, start time and current listener before sending a signal. Restart the check if the holder changed. For a DevDock-owned holder, use its managed stop flow. For a confirmed same-user external process with known identity, send `SIGTERM` to that PID. Offer separately confirmed `SIGKILL` only after another identity check. Other users' processes, system services, and identified container or service-manager listeners have disabled stop actions in the MVP.
- [x] After a confirmed stop, launch only when a fresh check finds the port available. Report remaining or replacement listeners. If a selected stack service has downstream services and its own port changes, pause before starting it. Continue only after an explicit confirmation that the downstream configuration matches, or cancel and edit the rules. The MVP leaves dependent URLs and environment values as configured.

### External process detection

- [x] Match working directory and command information to a project when there is enough evidence. List ambiguous or unmatched listeners without assigning them to a service. Display their known addresses and ports.
- [x] External port ownership is separate from DevDock's run ownership. Start prompts on a conflict, and managed Restart and Stop All apply only to DevDock runs. An eligible external listener can be stopped through the confirmed action above.

### Managed shutdown

- [x] Track a separate process group for each DevDock run. Stop sends `SIGTERM` to that group, allows a three-second grace period, then sends `SIGKILL` if the verified group remains and confirms that the group stopped. Descendants that leave the group are outside the managed stop action.
- [x] Report any surviving or unverified listener separately after the process group stops.
- [x] Stop All previews the group's active managed services and stops them in reverse startup order. Quit with active runs offers cancellation or stopping the runs before quitting. On relaunch, previously visible processes are treated as external unless current ownership can be verified.

## 3. Embedded Terminal & Log Tracking

- **Comparison:** ✓ `localhost` and `process-compose` provide live logs. `Portlivo` tails logs and `mprocs` provides interactive panes.
- **What it solves:** Following server output, build errors, and request logs without juggling `Terminal.app` windows.
- **How it works:**
  - [x] **MVP per-service live console (core):** Streams `stdout`/`stderr` inside DevDock on a bounded in-memory buffer with copy and clear actions.
  - [x] **Live console formatting:** ANSI color rendering and optional timestamps.
  - [x] **Split view:** Pin 2–3 services side by side (e.g., `frontend` + `api`) to watch correlated requests in real time.
  - [x] **Search, filter & links:** Live text search, `ERROR`/`WARN` filters, auto-scroll lock and clickable `http://localhost:...` links.
  - [x] **Optional interactive PTY:** Supports `forkpty`-backed interactive sessions when a process requires keyboard input (`Ctrl+C`, `y/n` prompts, interactive CLIs).

---

## 4. Workflow & Quality of Life

### Menu bar quick controls
- **Comparison:** ✓ `localhost` and `Portlivo` launch configured projects from the menu bar. Port monitors such as `Ports` provide viewing, opening and stopping actions.
- **What it solves:** Everyday start/stop/open actions without switching spaces or keeping the main dashboard window open.
- **How it works:**
  - [x] Menu bar icon displays a live count of running services.
  - [x] Menu bar offers one-click **Start**, **Stop**, and **Show Main Window** for configured projects.
  - [x] Clicking opens a compact popover with running and favorite projects, also offering one-click **Restart** and **Open in Browser**.
  - [x] **✓ Pinned port watchlist** *(PortRadar)*: Pin frequently used ports (`:3000`, `:5173`, `:8000`) at the top of the menu bar popover for instant open/closed checks and one-click freeing.

### Group launch (Profile / Stack)

- [x] Start All follows the project's configured order. Each step waits for process spawn for a portless long-running service, the expected TCP listener for a port-bound service, or exit 0 for a one-shot job. A service already managed and ready is reused. For a service already starting, wait for its existing run. A one-shot job runs again for a new stack start.
- [x] Use a per-service startup timeout (30 seconds by default) for readiness or completion. A failed, occupied or timed-out step blocks subsequent starts. An eligible conflict action can resume the blocked attempt. On timeout, stop only that attempt's managed run. Show the failing dependency and leave earlier successful services running for inspection or Stop All.
- [x] Cancel stops the pending sequence before starting further services. Stop All also cancels a pending start and stops every active managed run in that project, including a run still starting. Named profiles and automatic recovery are planned follow-ons.
- [x] **✓ HTTP and log readiness** *(process-compose, dekit)*: Extend the MVP's TCP readiness, startup timeout and successful-exit checks with optional HTTP or log conditions.

### Quick shortcuts & project scanner
- **Comparison:** ◐ `Portlivo` provides editor actions, `Ports` opens the owning terminal and `Portman` copies process details. Multi-root bulk import is a separate planned workflow.
- **What it solves:** Moving quickly between running servers, code, and folders across 30+ local repositories.
- **How it works:**
  - [x] One-click **Open in Browser** (`http://localhost:<effectivePort>`) on active port-bound service cards.
  - [x] One-click actions on every project card: **Open in Finder**, **Open in IDE / Editor** (configurable), and **Copy URL / Path**.
  - [x] **Workspace scanner:** Scans `~/Documents/Projects` (and user-added root folders), lists untracked repositories with auto-detected rule previews, and supports **one-click import**.
  - [x] **✓ Global access and searchable actions** *(PortRadar, PortGuard, Portlivo, Ports)*: Open the port list with a configurable global shortcut and add project/service actions to a searchable command palette.

### Native macOS design
- [x] Swift 6, SwiftUI + AppKit, Liquid Glass on macOS 26+, system light/dark appearance, flat colors (no gradients), and full English + Turkish localization.

---

## 5. User Experience & Interface Polish

See [docs/ux-review.md](docs/ux-review.md) for the full code-backed audit and prioritized bug list.

- [x] **Port search:** Live search and filtering in the Ports sheet (`PortListView`) and command palette by port number, process name or project.
- [x] **Automatic nearest free port (opt-in):** When the default port is occupied, optionally pick the nearest free port by incrementing (`+1`) or querying the port monitor while preserving safe confirmation for stack dependencies.
- [x] **Web UI launcher (service & project):** One-click open-in-browser action when a running service or project exposes an HTTP/web UI, avoiding misleading browser links on non-HTTP TCP ports (databases, caches, etc.).
- [x] **Open-in-browser in Ports view:** Direct open-in-browser action for managed, external and pinned listeners in `PortListView` when a web/HTTP interface is available.
- [x] **Panel deletion & reordering:** Confirmed project deletion (checking active runs), service rule deletion, and service startup reordering directly in the main workspace.
- [x] **Settings tab / window (`Settings`):** Consolidate scattered preferences (default editor, global port shortcut, workspace scan roots, port conflict behavior, app updates) into a native macOS Settings window (`⌘,`).
- [x] **Full-row Output toggle:** Make the entire `Output` header bar in `ServiceCard` clickable to expand/collapse logs rather than only the small disclosure chevron.
- [x] **Scan Workspace improvements:** Persistent scan session preserved across window closes, manual **Scan / Clear**, adding roots or single project folders directly, project search and **Only with suggestions** filter, collapsible rows, stack badges (`Manifest`/`Node`/`Python`/`Swift`/`Docker`), script previews, and **+ Add Service** before import.
- [x] **Smart project discovery:** Automatic port inference for `package.json` (Vite/Next/Astro/`--port`/`-p`/`PORT=`), direct `devdock.json` manifest precedence, and subfolder scanning (`frontend/`, `backend/`, `api/`, `web/`, `server/`).

---

## Follow-on candidates from the comparison

| Candidate | Reference apps |
| --- | --- |
| Recent exits and bounded restart policies | `process-compose`, `dekit`, `Portlivo` |
| Port and process notifications | Both `PortKiller` projects, `Portlivo`, `process-compose` |
| Docker/Homebrew service controls | `PortKiller` (gupsammy), `Portlivo` |
| CLI, Homebrew cask and read-only MCP | `localhost`, `PortRadar`, `Portlivo`, `process-compose` |
| Named local HTTPS URLs | `LocalCan`, `Laravel Herd`, `Portless` |
