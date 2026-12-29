**English** · [Türkçe](tr/AGENTS.tr.md)

# DevDock

## Purpose

DevDock is a native macOS app (main window + menu bar) for defining local project run rules, launching services on default or custom ports, monitoring live open/closed port and process status, and following embedded terminal logs without opening `Terminal.app`. See [README.md](README.md), [future.md](future.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), and [CHANGELOG.md](CHANGELOG.md).

## Repository layout

- `future.md` — MVP behavior and follow-on features
- `docs/` — Architecture and technical docs (`ARCHITECTURE.md`, `ARCHITECTURE.tr.md`)
- `tr/` — Turkish counterparts (`tr/future.tr.md`, `tr/AGENTS.tr.md`); root also holds `README.tr.md`
- `Sources/` — Swift 6 runtime modules in `DevDockCore/` and workspace/SwiftUI in `DevDock/`
- `Sources/DevDockPTY/` — C bridge for the optional interactive terminal. Keep child setup between fork and exec in C.
- `Tests/` — Swift Testing target and real-process integration tests (`DevDockCoreTests/`)
- `Package.swift`, `VERSION` — Swift Package manifest and single source of truth for version

## Project phase & commands

- **Current phase:** MVP implementation authorized by Doğukan on 2026-12-29. Follow [future.md](future.md) and preserve the ownership checks shared by the menu, workspace and port watchlist.
- Runtime / tools: macOS 15+ (Liquid Glass on macOS 26+), Swift 6 (`Package.swift`)
- Build: `swift build`
- Run: `swift run DevDock`
- Install: `scripts/install.sh`
- Test: `swift test`
- Lint: `swiftlint lint --no-cache Sources Tests Package.swift`

## Project skills

- Follow `~/.agents/skills/proje-baslat/SKILL.md` and `~/.agents/skills/agents-md/SKILL.md`.
- Follow `~/.agents/skills/macos-uygulamasi/SKILL.md`, `~/.agents/skills/swiftui-pro/SKILL.md`, and `~/.agents/skills/write-swift/SKILL.md` when implementation begins.

## Working rules

- Keep process ownership, TCP inspection and environment resolution in separate modules. Keep SwiftUI views independent of OS process and socket APIs. Justify any new dependency.
- Verify with real build, test, lint, and local link checks before claiming completion; report anything unverified.
- Update related docs (`README`, `future.md`, `docs/`, `CHANGELOG`) and bilingual counterparts in the same change; run `agents-md` after structural changes.
- Use English identifiers in code and Turkish comments when needed. Communicate with Doğukan in Turkish, avoid "sen/ben" (use "Doğukan" and the agent's name), question assumptions, and state uncertainty explicitly.
- Enforce Swift 6 strict concurrency and flat colors (no gradients in UI or icons).
- Keep secrets, tokens, `.env` contents, and personal data out of Git.

## Gotchas / Do not touch

- `.build/`, `.swiftpm/`, `DerivedData/` — Generated build artifacts; never commit or edit manually.

## Git and file changes

- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`).
- Get explicit permission from Doğukan before `git push` or `git merge`.
- Ask Doğukan before destructive file deletions or overwrites.
