**English** · [Türkçe](../tr/similar-apps.tr.md)

# Similar Local Dev-Server & Port-Manager Apps & Research

A reference list of open-source repositories and commercial/indie macOS apps that manage local development servers, monitor listening ports, or orchestrate project processes, cross-referenced against [future.md](../future.md).

Product docs, release notes and repository READMEs were checked on December 29, 2026. The apps were not installed or runtime-tested.

- **✓** Direct overlap with a planned workflow.
- **◐** Partial overlap or a different implementation.
- **○** Capability outside the functional plan.
## Open-source repositories

| Project | Source | Notable features | `future.md` overlap | Architecture notes |
| --- | --- | --- | --- | --- |
| **localhost** | [Repository](https://github.com/marcellosso/localhost) · [Port behavior](https://www.getlocalhost.app/guides/port-already-in-use) | Start/stop stacks with dependencies, one-shot jobs and merged logs. Suggests editable commands from Node, Compose, Python and Cargo. Checks conflicts before launch and can pass the next free port as `PORT` for one run, with dependency and ownership restrictions. Environment profiles, OS secret store, command palette, CLI, MCP and remote projects via SSH. | ✓ Multi-service stacks, external ports, merged logs, port conflict guard, manifest-based suggestions · ◐ Per-run port selection and env handling · ○ Secret store, CLI/MCP, SSH | Native SwiftUI window and menu bar on macOS, Tauri on Windows/Linux and a shared Rust core (MIT). |
| **PortRadar** | [Repository](https://github.com/joeystdio/PortRadar) | Listening TCP ports, live count, framework tags, CPU/RAM/PID, pinned watchlist with open/copy/stop actions, `SIGTERM` and `SIGKILL`, global `⌃⌘P` shortcut to open the app, Homebrew cask. | ✓ External ports · ◐ Menu bar, metrics and stop signals · ○ Watchlist, global shortcut, cask | Native Swift macOS menu bar app (MIT). |
| **PortGuard** | [Repository](https://github.com/okutaybozkurt/PortGuard) | Menu bar and dashboard, global search palette, process paths and PID/PPID, manifest-based port and conflict scanner, confirmed stop-and-restart with process recheck, batch stop, established TCP connections, 14-day metric history and resource-threshold rules. | ✓ External ports · ◐ Metrics, conflicts, project scanning and batch stop · ○ Global palette, connection view, history and rules | SwiftUI (MIT). Combines `lsof`, `netstat` and `ps`. Displays other users’ listeners with restricted actions. |
| **PortTray** | [Repository](https://github.com/Koushith/porttray) | Listening TCP, established TCP and UDP tabs, project grouping, uptime, free-port lookup, network bind indicators and inline stop confirmation. Full scans pause when the popover closes, with a slower badge refresh. Scanning stops when the screen locks or sleeps. | ✓ External ports · ◐ Menu bar, `libproc` and port-state checks · ○ UDP/connection views and adaptive polling | Swift/AppKit and SwiftUI. Reads sockets via `libproc` and caches process metadata. |
| **PortKiller (gupsammy)** | [Repository](https://github.com/gupsammy/PortKiller) | Watches configurable development port ranges, maps processes to Git projects, detects and stops Docker containers and Homebrew services, and reports new listeners. Escalates from `SIGTERM` to `SIGKILL` when needed. | ✓ External ports · ◐ Menu bar and stop signals · ○ Docker/Homebrew controls, range filters and new-listener alerts | Rust macOS menu bar app (MIT). |
| **Portman** | [Repository](https://github.com/meliharik/portman) | Listening TCP ports, search by port or command, copy port/PID/command, `SIGTERM` with `SIGKILL` fallback, optional login launch and Homebrew cask. | ✓ External ports · ◐ Menu bar, copy actions and stop signals · ○ Login launch, cask | SwiftUI on macOS 15+, Liquid Glass on macOS 26. Uses `lsof` for the current user (MIT). |
| **process-compose** | [Repository](https://github.com/F1bonacc1/process-compose) | Dependency conditions including successful completion, readiness and liveness probes, recovery policies, interactive processes, per-process/global env and logs, namespaces, dependency graph, file-triggered restarts, REST API and MCP. | ✓ Multi-service launch and logs · ◐ Startup conditions, interactive terminal and env · ○ Recovery, dependency graph, file watching, REST API and MCP | Go CLI/TUI with YAML configuration. |
| **dekit / mprocs** | [Repository](https://github.com/pvolok/dekit) · [Migration](https://dekit.run/docs/start/from-mprocs) | mprocs runs parallel commands in separate interactive terminals. Its successor dekit adds a persistent runner, dependency-aware startup, log-based readiness, crash recovery and a CLI. The compatibility command still accepts `mprocs.yaml`. | ✓ Parallel services and interactive terminal · ◐ Dependency and log handling · ○ Persistent runner, log readiness and recovery | Terminal UI and CLI backed by a runner (MIT). |
| **PortKiller (productdevbook)** | [Repository](https://github.com/productdevbook/port-killer) · [Release notes](https://github.com/productdevbook/port-killer/releases) | Port search, favorites, watched-port notifications, custom labels, Kubernetes port forwards with reconnection and Cloudflare Tunnel status. | ✓ External ports · ◐ Stop controls · ○ Watches, labels, Kubernetes forwards and tunnel status | Cross-platform project with a native macOS menu bar client (MIT). |
| **Portless** | [Repository](https://github.com/vercel-labs/portless) | Starts a development command with an assigned port and provides a stable HTTPS `.localhost` URL. Supports worktree-specific addresses, monorepos, Docker Compose and aliases for already running servers. | ◐ Port assignment, conflict avoidance and project URLs · ○ HTTPS proxy and worktree hostnames | Node.js CLI and local reverse proxy. |

## Commercial / indie macOS apps

| App | Source / Reference | Notable features | `future.md` overlap |
| --- | --- | --- | --- |
| **Portlivo** | [Features](https://portlivo.com/features) | Detects launch commands from a selected folder. Groups live servers by project, branch, worktree or originating agent. Provides Kill Holder & Retry, recent ports across relaunches, HTTP health and latency, previews, log tailing, filtered Stop Visible, Docker/Homebrew/Herd integration, LAN QR sharing, CLI, MCP and Shortcuts. | ✓ External ports, project grouping and menu bar launch · ◐ Manifest detection, conflict guard, bulk stop and logs · ○ Worktree/agent attribution, recent ports, HTTP health, sharing and integrations |
| **Ports** | [Product](https://www.ports-app.com/) · [Changelog](https://www.ports-app.com/changelog.html) | Free macOS menu bar monitor with project and framework filtering, uptime, CPU/RAM/energy, owning-terminal shortcut, automatic HTTP/HTTPS link selection, single stop and confirmed Kill All for visible dev ports. Custom global shortcut and optional login launch. | ✓ External ports · ◐ Metrics, shortcuts and bulk stop · ○ Energy badge and global shortcut |
| **TidyPorts** | [Product](https://tidyports.app/) | Free macOS 15+ menu bar monitor. Shows CPU, memory, Git branch, worktree, originating agent and terminal. Detects Docker and Apple containers, cleans up stray servers in bulk and offers a keep-awake mode. Anonymous usage counts can be disabled. | ✓ External ports · ◐ Metrics, menu bar and bulk stop · ○ Worktree/agent attribution, container views and keep-awake |
| **LocalCan** | [Local domains](https://www.localcan.com/docs/domains/overview) · [Product](https://www.localcan.com/) | Bonjour/mDNS `.local` domains, WebSocket-capable reverse proxy on HTTP/HTTPS, local certificates, public tunnels, request inspection and replay, static snapshots, CLI and MCP. | ○ Named domains, HTTPS proxy, tunnels and request inspection |
| **ServBay** | [Docs](https://support.servbay.com/getting-started/introduction) · [Features](https://www.servbay.com/features) · [Raycast listing](https://www.raycast.com/store/261) | macOS and Windows environment manager. Per-project runtime versions, package/service controls, databases, local DNS, HTTPS, reverse proxy, mail testing, CLI and MCP. A community Raycast extension exposes services, logs and dev ports. | ◐ Service controls and logs · ○ Runtime/database provisioning, DNS/HTTPS and Raycast |
| **Laravel Herd** | [Product](https://herd.laravel.com/) · [HTTPS docs](https://herd.laravel.com/docs/macos/sites/securing-sites) | Laravel/PHP, Rust and Go environment with `.test` routing and per-site HTTPS opt-in. Includes project runtime settings and parallel workspaces with separate domains. Herd Pro adds managed databases/cache, mail testing and logs. | ◐ Project runtime controls and logs · ○ Named domains, HTTPS, workspace isolation and managed databases |

## Candidate features for `DevDock`

*(Focusing on ideas not yet committed to [future.md](../future.md) or upgrades to existing planned items.)*

### High fit (lightweight, daily value)
1. **◐ Adaptive port scanning** *(PortTray, PortGuard)* — Measure `lsof` and `libproc` before choosing a scanner. Refresh on open, reduce scanning while only the badge is visible, and suspend on lock or sleep.
2. **○ Global access and searchable actions** *(PortRadar, PortGuard, Portlivo, Ports)* — Use a configurable global shortcut to open the port list. A searchable palette can add project and service actions.
3. **◐ Framework, worktree and launch attribution** *(PortRadar, Portlivo, TidyPorts)* — Show the detected stack, checkout and originating terminal or editor when identifiable. Keep simultaneous worktrees of one repo distinct.
4. **○ Pinned port watchlist** *(from `PortRadar`)* — Pin frequently used ports (`:3000`, `:5173`, `:8000`) at the top of the menu bar popover for instant open/closed checks and one-click freeing.
5. **◐ Dependency readiness and one-shot jobs** *(localhost, process-compose, dekit)* — Extend the planned TCP wait with optional HTTP or log checks and a successful-exit condition for jobs such as migrations. Define a startup timeout and report which dependency blocked the stack.

### Process and port controls

- **◐ Recheck before stopping** *(PortGuard, Portlivo, Ports)* — Verify the PID still owns the listener before sending a signal, show restricted listeners without enabled stop actions, and preview the target list for bulk stop.
- **○ Recent exits and bounded recovery** *(Portlivo, process-compose, dekit)* — Keep recent runs visible with exit code and time. Consider opt-in retries with backoff and a retry limit.
- **○ Bind address and connection detail** *(PortTray, PortGuard)* — Distinguish loopback, wildcard and specific interfaces, and show established TCP connections or UDP sockets in an optional diagnostic view.

### Optional / later phase
6. **○ Docker containers & Homebrew services view** *(PortKiller by gupsammy, Portlivo)* — Show local Homebrew services and Docker containers alongside project services. Route stop actions through the owning service manager.
7. **○ Companion CLI + Homebrew Cask distribution** *(localhost, PortRadar, Portlivo)* — Consider a cask and a lightweight CLI for status, start and stop operations in shell workflows.
8. **○ Optional MCP server for AI coding agents** *(localhost, Portlivo, process-compose)* — Consider read-only port/service status and recent logs as the initial DevDock scope.
9. **○ Named local HTTPS URLs** *(LocalCan, Laravel Herd, Portless)* — Compare LAN-discoverable `.local`, Herd’s `.test`, and Portless’s loopback-oriented `.localhost` before deciding whether to integrate an existing proxy.
10. **○ Port and process notifications** *(PortKiller by gupsammy and productdevbook, Portlivo, process-compose)* — Consider separate alerts for new listeners on watched ports and unexpected exits of managed services.
