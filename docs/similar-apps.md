**English** · [Türkçe](../tr/similar-apps.tr.md)

# Similar Local Dev-Server & Port-Manager Apps & Research

A reference list of open-source repositories and commercial/indie macOS apps that manage local development servers, monitor listening ports, or orchestrate project processes, cross-referenced against [future.md](../future.md).

Overlap markers used below:
- **✓ In `future.md`** — Already planned in `future.md`.
- **◐ Partial overlap** — Partially covered in `future.md` (DevDock extends or combines it).
- **○ Not in `future.md`** — Not currently planned in `future.md` (candidate or out-of-scope).

## Open-source repositories

| Project | Source | Notable features | `future.md` overlap | Architecture notes |
| --- | --- | --- | --- | --- |
| **localhost** | https://github.com/marcellosso/localhost (`getlocalhost.app`) | Multi-project desktop process manager: runs native commands (`npm run dev`, `uv run`, `cargo run`, Docker Compose), detects active ports, merges unified live logs in one window, manages `.env` profiles/secrets. | ✓ Multi-service, external/active ports, embedded logs, `.env`, stack launch · ◐ Auto-detection | Cross-platform open-source (MIT) desktop app with a dedicated main window instead of terminal tabs or `tmux`. |
| **PortRadar** | https://github.com/joeystdio/PortRadar | Active listening TCP ports in menu bar with live counter badge, smart framework/stack tagging (Next.js, Vite, Node.js, Bun, FastAPI, Python, Docker, PostgreSQL, Redis), live RAM/CPU/PID badges, 1-click `SIGTERM`/`SIGKILL`, pinned port watchlist (`:3000`, `:5173`), global shortcut (`⌃⌘P`), Homebrew cask. | ✓ External ports, clean shutdown · ◐ Menu bar, live metrics, stack detection · ○ Watchlist, `⌃⌘P` palette, Homebrew cask | Native Swift / SwiftUI macOS menu bar app (MIT). |
| **PortGuard** | https://github.com/okutaybozkurt/PortGuard | Menu bar utility + full dashboard window for developer stacks (Node, Python, Docker, Go, Flutter), live per-process RAM/CPU usage, Spotlight-style quick search palette (`⌥⌘P`) to find and safely stop port conflicts. | ✓ External ports · ◐ Menu bar + dashboard, live metrics, port conflict stop, stack detection · ○ `⌥⌘P` search palette | Native Swift 5.9+ / SwiftUI macOS app (MIT). |
| **PortTray** | https://github.com/Koushith/porttray | Low-overhead menu bar port monitor and killer; pauses scanning when popover is closed or screen is locked, caches working directory and command line per PID. | ✓ External ports · ◐ Menu bar · ○ Direct `libproc` scan, sleep-aware polling | Native Swift macOS menu bar app reading the kernel socket table directly via `libproc` rather than spawning `lsof`. |
| **PortKiller** | https://github.com/gupsammy/PortKiller | Detects dev server ports, integrates with Docker containers and Homebrew services (PostgreSQL, Redis, MySQL), maps processes to Git projects, sends desktop notifications when new listeners start. | ✓ External ports · ◐ Menu bar, Git project mapping · ○ Docker/Homebrew view, desktop notifications | Lightweight Rust-based macOS menu bar app. |
| **Portman** | https://github.com/meliharik/portman | Real-time TCP port scanning, search/filter, graceful `SIGTERM` → `SIGKILL` termination, context menus to copy PIDs and commands. | ✓ External ports, clean shutdown (`SIGTERM` → `SIGKILL`) · ◐ Menu bar, copy shortcuts | Native SwiftUI macOS menu bar app. |
| **process-compose** | https://github.com/F1bonacc1/process-compose | Non-containerized multi-process orchestrator with dependency ordering, readiness/liveness health checks, restart policies, log caching, file-watch triggers, REST API, and MCP server. | ✓ Multi-service, ordered stack launch, log buffer · ○ Readiness probes, restart policy, file-watch, REST API, MCP | Go CLI/TUI daemon configured via YAML; strong reference for DevDock’s stack ordering and health checks. |
| **mprocs** | https://github.com/pvolok/mprocs | Runs multiple commands in parallel with separate interactive PTY panes via `mprocs.yaml` (succeeded by `pvolok/dekit`). | ✓ Multi-service, split interactive PTY console | Terminal-based TUI multiplexer; strong reference for DevDock’s split-pane interactive PTY logs. |

## Commercial / indie macOS apps

| App | Source / Reference | Notable features | `future.md` overlap |
| --- | --- | --- | --- |
| **Portlivo** | https://portlivo.com | Native SwiftUI menu bar manager (macOS 14+): groups servers by project folder & Git branch, tracks AI coding agent sessions, “Kill Holder & Retry” conflict flow, live log tailing, health checks, command palette, companion CLI, and MCP server. | ✓ Multi-service grouping, external ports, live logs · ◐ Conflict guard, menu bar, project shortcuts · ○ Git branch tag, AI sessions, health checks, palette, CLI, MCP |
| **Ports** | https://ports-app.com | Free native macOS menu bar app with zero-config discovery of localhost dev servers, project/uptime/CPU/RAM info, keyboard navigation, open-terminal action, and 1-click / bulk Kill All. | ✓ External ports, bulk stop (`Kill All`) · ◐ Live metrics, menu bar, shortcuts |
| **TidyPorts** | https://tidyports.app | Streamlined native macOS menu bar utility listing active dev servers, ports, project associations, and launch commands with a local, privacy-focused design. | ✓ External ports · ◐ Open/closed view, menu bar |
| **LocalCan** | https://www.localcan.com | Native macOS app providing `.local` mDNS domains, built-in reverse proxy (ports 80/443 with WebSocket support), automatic trusted local HTTPS certificates, and public tunnels with traffic inspection. | ○ Not in `future.md` (`.local` mDNS, HTTPS reverse proxy, public tunnels) |
| **ServBay** | https://www.servbay.com | All-in-one multi-language local environment manager (PHP, Node.js, Python, Go, Rust, databases, Redis) with a GUI services/ports diagnostics panel and Raycast integration. | ○ Not in `future.md` (multi-language runtime/DB manager, Raycast) |
| **Laravel Herd** | https://herd.laravel.com | Zero-config native macOS local dev environment with automatic `.test` HTTPS routing and GUI port/service management (MySQL, PostgreSQL, Redis via Herd Pro). | ○ Not in `future.md` (`.test` HTTPS routing, DB/Redis services) |

## Candidate features for `DevDock`

*(Focusing on ideas not yet committed to [future.md](../future.md) or upgrades to existing planned items.)*

### High fit (lightweight, daily value)
1. **◐ Direct `libproc` port scanning + sleep-aware polling** *(from `PortTray` — upgrades `future.md` external port detection)* — Read listening TCP sockets via macOS `libproc` (with `lsof` fallback) and pause background polling when the popover/window is closed or the screen is locked to minimize CPU and battery usage.
2. **○ Global quick-search palette (`⌃⌘P` / `⌥⌘P`)** *(from `PortRadar`, `PortGuard`, `Portlivo`)* — Spotlight-style overlay to search projects or ports, launch/stop a service, or kill a blocking process from any app.
3. **◐ Smart framework & Git-branch tagging** *(from `PortRadar`, `PortKiller`, `Portlivo` — extends `future.md` auto-detection)* — Auto-tag running services by detected stack (Next.js, Vite, FastAPI, Docker, Postgres, Redis) and display the active Git branch on each project card.
4. **○ Pinned port watchlist** *(from `PortRadar`)* — Pin frequently used ports (`:3000`, `:5173`, `:8000`) at the top of the menu bar popover for instant open/closed checks and one-click freeing.
5. **◐ Readiness health checks & restart policies** *(from `process-compose`, `Portlivo` — upgrades `future.md` ordered group launch)* — Support optional HTTP/TCP readiness probes for ordered stack startup (replacing fixed sleep delays) and configurable auto-restart on crash.

### Optional / later phase
6. **○ Docker containers & Homebrew services view** *(from `PortKiller`, `ServBay`)* — Show local Homebrew services (PostgreSQL, Redis, MySQL) and running Docker containers alongside project services in the live port view.
7. **○ Companion CLI + Homebrew Cask distribution** *(from `PortRadar`, `Portlivo`)* — Offer `brew install --cask devdock` and a lightweight CLI (`devdock status`, `devdock start <project>`, `devdock free <port>`) for scripts and terminal workflows.
8. **○ Optional MCP server for AI coding agents** *(from `Portlivo`, `process-compose`)* — Expose read-only port/service status and recent logs over MCP so AI agents can inspect running dev servers without guessing ports.
9. **○ Local `.local` domains & HTTPS reverse proxy** *(from `LocalCan`, `Laravel Herd`)* — Optional reverse proxy mapping `localhost:<port>` to human-readable `https://<project>.local` URLs.
10. **○ Desktop notifications on crash or port conflict** *(from `PortKiller`)* — Notify when a managed service exits unexpectedly or an external process claims a watched port.
