**English** · [Türkçe](tr/AGENTS.tr.md)

# DevDock

## Purpose

DevDock is a native macOS app (main window + menu bar) for defining local project run rules, launching services on default or custom ports, monitoring live open/closed port and process status, and following embedded terminal logs without opening `Terminal.app`. See [README.md](README.md), [future.md](future.md), [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md), and [CHANGELOG.md](CHANGELOG.md).

## Repository layout

- `future.md` — Planned feature set (idea & planning phase)
- `docs/` — Architecture and technical docs (`ARCHITECTURE.md`, `ARCHITECTURE.tr.md`)
- `tr/` — Turkish counterparts (`tr/future.tr.md`, `tr/AGENTS.tr.md`); root also holds `README.tr.md`
- `Sources/` — Minimal Swift 6 scaffold (`DevDockCore/`, `DevDock/`)
- `Tests/` — Minimal Swift Testing target (`DevDockCoreTests/`)
- `Package.swift`, `VERSION` — Swift Package manifest and single source of truth for version

## Project phase & commands

- **Current phase (Idea & planning):** Do not write new application code or expand `Sources/`/`Tests/` until Doğukan explicitly says "uygulayalım"; only update planning and documentation files.
- Runtime / tools: macOS 15+ (Liquid Glass on macOS 26+), Swift 6 (`Package.swift`)
- Build: `swift build`
- Run: `swift run DevDock`
- Test: `swift test`

## Project skills

- Follow `~/.agents/skills/proje-baslat/SKILL.md` and `~/.agents/skills/agents-md/SKILL.md`.
- Follow `~/.agents/skills/macos-uygulamasi/SKILL.md`, `~/.agents/skills/swiftui-pro/SKILL.md`, and `~/.agents/skills/write-swift/SKILL.md` when implementation begins.

## Working rules

- Keep changes surgical and scoped; avoid unnecessary abstractions and justify new dependencies.
- Verify with real build, test, lint, and local link checks before claiming completion; report anything unverified.
- Update related docs (`README`, `future.md`, `docs/`, `CHANGELOG`) and bilingual counterparts in the same change; run `agents-md` after structural changes.
- Use English identifiers in code and Turkish comments when needed. Communicate with Doğukan in Turkish, avoid "sen/ben" (use "Doğukan" and the agent's name), question assumptions, and state uncertainty explicitly.
- Enforce Swift 6 strict concurrency and flat colors (no gradients in UI or icons).
- Keep secrets, tokens, `.env` contents, and personal data out of Git.

## Gotchas / Do not touch

- `.build/`, `.swiftpm/`, `DerivedData/` — Generated build artifacts; never commit or edit manually.
- `Sources/` and `Tests/` — Frozen until Doğukan explicitly approves moving from planning to implementation.

## Git and file changes

- Use Conventional Commits (`feat:`, `fix:`, `docs:`, `refactor:`, `chore:`).
- Get explicit permission from Doğukan before `git push` or `git merge`.
- Ask Doğukan before destructive file deletions or overwrites.
