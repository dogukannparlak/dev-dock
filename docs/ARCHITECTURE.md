**English** · [Türkçe](ARCHITECTURE.tr.md)

# DevDock Architecture

## Overview

DevDock is a Swift 6 macOS application (window + menu bar extra) built as a Swift Package with two modules:

- `DevDockCore`: Platform-independent models, rule resolution, JSON persistence, port parsing, and process orchestration logic (tested with Swift Testing).
- `DevDock`: SwiftUI + AppKit interface (main dashboard window, menu bar quick controls, embedded terminal/log viewer).

## Planned Subsystems

1. **Project Registry**: Stores `ProjectDefinition` and `ServiceRule` entries in `~/Library/Application Support/DevDock/projects.json` using forward-compatible `decodeIfPresent` decoding. Supports auto-detecting `package.json`, `pyproject.toml`, `Package.swift`, and `docker-compose.yml`.
2. **Process Runner**: Spawns services in the user's login shell (`zsh -lc`) with injected `PORT` (or custom env var), `{PORT}` command templating, process-group tracking (`SIGTERM` → `SIGKILL` clean shutdown so child dev servers do not leak).
3. **Port & Status Monitor**: Periodically inspects listening TCP sockets (`lsof -iTCP -sTCP:LISTEN -nP`) to show what is open/closed per project, detect port conflicts before launch, and offer one-click "free port" or "next free port".
4. **Embedded Terminal / Log Streamer**: Captures live `stdout`/`stderr` via `Pipe` or pseudo-terminal (`forkpty`) for ANSI color support, log search/filtering, and optional interactive input without opening Terminal.app.
