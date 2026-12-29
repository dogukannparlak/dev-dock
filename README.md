**English** · [Türkçe](README.tr.md)

# DevDock

Native macOS app to define run rules for local development projects, launch services on default or custom ports, inspect live port/process status, and follow terminal output without opening Terminal.app.

## Status

The first MVP slice supports manual project and service setup, managed start/stop/restart, ordered stacks, TCP conflict resolution, optional `.env` loading and masked console output. The main window and menu bar share the same runtime.

1. Run `swift run DevDock` and choose **Add Project** to select a local folder.
2. Choose **Add Service** and enter a command. A server can use a default TCP port and a per-run override. A worker or one-shot job can run without a port.
3. Enable **Load .env and .env.local** to include the project and service files. **Preview Environment** shows the effective sources with masked values.

Commands run in noninteractive zsh and inherit DevDock’s environment. Use the service’s nonsecret environment settings for a custom `PATH`. The app keeps project rules under Application Support. Automatic import suggestions, the separate external-listener dashboard and styled ANSI/interactive terminal output are remaining MVP or follow-on work.

## Build & Test

```bash
swift build
swift test
swift run DevDock
```

## Documentation

- [Feature Plan (`future.md`)](future.md) ([Türkçe](tr/future.tr.md))
- [Similar Apps & Research (`docs/similar-apps.md`)](docs/similar-apps.md) ([Türkçe](tr/similar-apps.tr.md))
- [Architecture](docs/ARCHITECTURE.md) ([Türkçe](docs/ARCHITECTURE.tr.md))
- [Changelog](CHANGELOG.md)
