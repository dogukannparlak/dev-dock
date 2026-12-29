**English** · [Türkçe](ARCHITECTURE.tr.md)

# DevDock Architecture

## Overview

DevDock is a Swift 6 macOS application (window + menu bar extra) built as a Swift Package with two modules:

- `DevDockCore`: Platform-independent models, rule resolution, JSON persistence, port parsing, and process orchestration logic (tested with Swift Testing).
- `DevDock`: SwiftUI + AppKit interface (main dashboard window, menu bar quick controls, embedded terminal/log viewer).

## Planned Subsystems

1. **Project Registry**: Stores `ProjectDefinition` and `ServiceRule` entries in `~/Library/Application Support/DevDock/projects.json` using forward-compatible `decodeIfPresent` decoding. Supports auto-detecting `package.json`, `pyproject.toml`, `Package.swift`, and `docker-compose.yml`.
2. **Process Runner** resolves the per-service launch environment and optional port injection, then tracks each owned process group and its exit. Stack progression uses the service readiness and completion rules in the [feature plan](../future.md).
3. **Port & Status Monitor** inspects listening TCP sockets (`lsof -iTCP -sTCP:LISTEN -nP`), verifies the configured listener's ownership, and handles conflicts with a per-run override or confirmed stop.
4. **Embedded Terminal / Log Streamer** captures live `stdout`/`stderr` with ANSI colors in a bounded memory buffer. Search, filtering and interactive PTY are planned follow-ons.
