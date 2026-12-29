**English** · [Türkçe](ARCHITECTURE.tr.md)

# DevDock Architecture

## Overview

DevDock is a Swift 6 macOS application (window + menu bar extra) built as a Swift Package with three modules:

- `DevDockCore`: UI-independent models, rule resolution, JSON persistence, port parsing, and process orchestration logic (tested with Swift Testing).
- `DevDock`: SwiftUI + AppKit interface (main dashboard window, menu bar quick controls, embedded terminal/log viewer).

- `DevDockPTY` keeps child setup and `execve` in C after `forkpty`, avoiding Swift runtime calls in the forked child.

## Subsystems

1. **Project Registry**: Stores `ProjectDefinition` and `ServiceRule` entries in `~/Library/Application Support/DevDock/projects.json` using forward-compatible `decodeIfPresent` decoding. Supports auto-detecting `package.json`, `pyproject.toml`, `Package.swift`, and `docker-compose.yml`.
2. **Process Runner** resolves the per-service launch environment and optional port injection, then tracks each owned process group and its exit. Stack progression uses the service readiness and completion rules in the [feature plan](../future.md).
3. **Port & Status Monitor** inspects listening TCP sockets (`lsof -iTCP -sTCP:LISTEN -nP`), verifies the configured listener's ownership, and handles conflicts with a per-run override or confirmed stop.
4. **Embedded Terminal / Log Streamer** captures live `stdout`/`stderr` with ANSI colors in a bounded memory buffer. The console filters masked output and sends input only to the matching PTY session.

## Runtime boundaries

Passive inventory uses libproc. In five local samples with 32 sockets the median was 2.28 ms versus 58.51 ms for the lsof pipeline. These figures are machine-specific. Visible inventory refreshes every 2 seconds, badge-only every 12 seconds. Lock and sleep pause passive polling. Launch and stop still require independent ownership checks. Runtime attribution grants no stop rights.

Startup checks combine managed TCP ownership with optional masked log matching and asynchronous local HTTP probes. Probes use an ephemeral session with redirects disabled and are canceled on stop or exit.

- `DevDockCore/Environment` parses literal file values and resolves the launch environment with source metadata.
- `DevDockCore/Processes` starts a dedicated group via `posix_spawn`, keeps the group leader's identity until managed shutdown finishes, and masks file values before publishing bounded output.
- `DevDockCore/Ports` combines `lsof` with IPv4/IPv6 bind checks. External stop is limited to identifiable same-user development processes with an interactive shell ancestor.
- `DevDockCore/Runtime` owns run reservations and lifecycle transitions in one actor. `DevDock/Workspace` adds persistence and ordered launch coordination, and `DevDock/Views` shares that state across the window and menu bar.
- `DevDockCore/ProjectTransfer` owns the versioned DTO, validation and import plan. AppKit file panels and SwiftUI previews stay in `DevDock`.
- Managed manifest paths are keyed by the registered project UUID. The workspace registry supplies the execution root when planning imports from that location.
