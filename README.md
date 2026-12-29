**English** · [Türkçe](README.tr.md)

# DevDock

Native macOS app to define run rules for local development projects, launch services on default or custom ports, inspect live port/process status, and follow terminal output without opening Terminal.app.

## Status

DevDock supports manual project and service setup, managed start/stop/restart, ordered stacks, TCP conflict resolution, optional `.env` loading and masked console output. The main window and menu bar share the same runtime.

1. Run `swift run DevDock` and choose **Add Project** to select a local folder.
2. Choose **Add Service** and enter a command. A server can use a default TCP port and a per-run override. A worker or one-shot job can run without a port.
3. Enable **Load .env and .env.local** to include the project and service files. **Preview Environment** shows the effective sources with masked values.

Commands run in zsh and inherit DevDock’s environment. Use the service’s nonsecret environment settings for a custom `PATH`. The app keeps project rules under Application Support.

## Workspace controls

1. **Scan Workspace** reviews direct children of `~/Documents/Projects` and additional roots. Review Node, Python, Swift and Compose suggestions before saving. Discovery reads literal target names and static host mappings without evaluating manifests. Import never starts services.
2. **⌘K** searches projects and service actions. Choose a global port shortcut there (off by default). Use the project star to prioritize favorites alongside active projects in the menu bar. Use the ellipsis beside Editor to select an app.
3. **Ports** separates managed and external listeners. Pin ports for the menu. Stopping a holder requires confirmation and a fresh ownership check. Directory, runtime and launcher attribution is best effort.
4. Pin up to three consoles. Search, filter ERROR/WARN, toggle timestamps and pause following. Optional PTY supports line input (1024 bytes including newline) and Ctrl+C. Basic ANSI foreground colors are supported.

Service rules also support optional manifest fields `browserTemplate` (HTTP/S, e.g. `http://localhost:{PORT}/docs`), `readinessLog` (literal masked-output substring), `readinessPath` (e.g. `/health`) and `interactive` (default false). URL substitution requires the verified run port. The HTTP check expects a 2xx GET on 127.0.0.1 at that port and ignores redirects. All configured checks must pass before the next stack step. Keep secrets out of these portable fields.

## Build & Test

Run `scripts/install.sh` to build and install the locally signed app at `/Applications/DevDock.app`. Use Finder or Spotlight to open it. The installer stops if a copy is already installed.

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

## Project manifest

In **Project Manifest**, choose **Show Managed Manifest in Finder**. On first use, review and save the file. Subsequent opens reveal the existing file for editing without replacing it. Each registered project has its own file at `~/Library/Application Support/DevDock/Manifests/<project-id>/devdock.json`. After editing, choose **Review Managed Manifest Changes** to preview and save. This file uses the registered project root for relative working directories. Saving never starts a service.

Choose **Import JSON**, review the project and service changes, then select **Save Changes**. For files outside the managed folder, the manifest's parent folder is the project root. Services are matched by ID when present, or by exact name when the ID is absent. Existing order and services absent from the file are kept. Import never launches a service.

**Export JSON** shows the exact file before saving. The format omits local environment values, env files, temporary overrides, absolute project paths and logs. Export also blocks known local environment values copied into portable fields. Review command literals for any credentials entered directly.

```json
{
  "schemaVersion": 1,
  "name": "Sample",
  "services": [
    { "name": "Web", "command": "npm run dev -- --port {PORT}", "port": 5173 }
  ]
}
```

Optional service fields are `id` (UUID), `workingDirectory` (relative to the project root), `port`, `kind` (`service` or `job`), `injectPort` (default `true`), `portVariable` (default `PORT`), `loadEnvironmentFiles` (default `false`) and `startupTimeout` (default 30 seconds). Omitted portable fields use manifest defaults. Existing local-only settings are preserved.
