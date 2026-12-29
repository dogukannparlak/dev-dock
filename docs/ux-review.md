**English** · [Türkçe](../tr/ux-review.tr.md)

# DevDock — UX & Codebase Review

> **Date:** December 29, 2026  
> **Reviewed commit:** `07b39f2` (`main`)  
> **Goal:** Prioritize concrete UX gaps, interface friction, and SwiftUI/state bugs in the current app before adding new feature areas.

## Summary

The MVP core (process-group management, `.env` loading, TCP conflict guard, redacted logs, PTY, workspace discovery, menu bar) is largely functional. A full pass over `Sources/DevDock` surfaced **14 concrete UX gaps and UI bugs**. The highest-friction issues are: inability to delete projects or services from the UI, scattered settings with no native `Settings` scene, the `Output` disclosure only toggling on its small chevron, and missing search and browser-launch actions in the `Ports` sheet.

---

## P0 — Critical UX Blockers

### 1. No project or service deletion / reordering in the workspace
- **Files:** `Sources/DevDock/Views/WorkspaceView.swift`, `Sources/DevDock/Workspace/WorkspaceModel.swift`, `Sources/DevDock/Views/ServiceCard.swift`, `Sources/DevDock/Views/RuleEditor.swift`
- **Issue:** Once added, projects cannot be removed or renamed from the sidebar, and service rules cannot be deleted or reordered (even though `Start All` depends on service order). Users have to edit `projects.json` manually.
- **Fix:**
  - Add a confirmed **Remove Project** action (warning/stopping active services) in the sidebar context menu and project toolbar.
  - Add confirmed **Delete Service** and **Move Up / Move Down** (or drag-and-drop) reordering on service cards / `RuleEditor`.

### 2. No native Settings window; preferences are scattered and updates are unwired
- **Files:** `Sources/DevDock/DevDockApp.swift`, `Sources/DevDock/Views/CommandPalette.swift`, `Sources/DevDock/Views/ProjectActions.swift`, `Sources/DevDock/Views/DiscoveryView.swift`, `Sources/DevDock/Updates/`
- **Issue:**
  - `DevDockApp` defines no `Settings` scene (`⌘,`).
  - Global port shortcut lives at the bottom of `CommandPalette` (`⌘K`).
  - Default editor selection is hidden behind a small `ellipsis.circle` icon in `ProjectActions`.
  - Scanner roots (`scannerRoots`) are only editable inside `DiscoveryView`.
  - `GitHubUpdateClient` and `MacUpdateInstaller` are implemented but not connected to any UI control.
- **Fix:** Add a native macOS `Settings` scene (`⌘,`) consolidating General (editor, global shortcut, port conflict policy), Scan Roots, and Updates.

### 3. `Output` section only toggles when clicking the small disclosure chevron
- **Files:** `Sources/DevDock/Views/ServiceCard.swift` (lines 62–73)
- **Issue:** `DisclosureGroup(isExpanded: $showsLog)` on macOS SwiftUI only responds to clicks on the small leading triangle; clicking the `Output` label or row bar does nothing.
- **Fix:** Make the full header row clickable via `.contentShape(Rectangle())` (keeping `PinConsoleButton` independent) so clicking anywhere on the bar toggles the console.

---

## P1 — High-Impact UX Gaps & Bugs

### 4. `Ports` view lacks search, browser launch, and has a `ForEach` identity bug
- **Files:** `Sources/DevDock/Views/PortListView.swift` (lines 16–47, 56–76)
- **Issue:**
  - The only `TextField` in `PortListView` is for pinning a port (`Pin port`); there is no search/filter by port number, command, or project.
  - Managed, external, and pinned port rows have no **Open in Browser** action when a web/HTTP UI is available.
  - **Bug:** Rows use `ForEach(Array(rows.enumerated()), id: \.offset)`. When the inventory refreshes every 2 seconds and row ordering shifts, `@State` inside `FreePortButton` (`pending`, `force`, `working`, `failure`) can attach to the wrong port.
- **Fix:** Add live search, add per-row **Open in Browser** for web-capable listeners, and key `ForEach` by a stable identifier (`"\(listener.pid)-\(listener.address)"`).

### 5. No opt-in automatic nearest free port when the default port is occupied
- **Files:** `Sources/DevDockCore/Runtime/ServiceSupervisor.swift`, `Sources/DevDock/Views/ConflictView.swift`, `Sources/DevDock/Views/RuleEditor.swift`
- **Issue:** Every port collision opens the modal `ConflictView` and waits for the user to click `Use Next Free Port`, creating friction for standalone dev servers.
- **Fix:** Add an opt-in per-service or global setting to automatically pick the nearest free port (`+1` / via port monitor), clearly surface the assigned port on the card, and keep explicit confirmation when downstream stack services exist.

### 6. Misleading `Open in Browser` on non-HTTP ports & missing project-level launcher
- **Files:** `Sources/DevDock/Views/ServiceCard.swift` (lines 53–56), `Sources/DevDock/Views/ProjectActions.swift`
- **Issue:** `browserURL(for:)` can generate `http://localhost:<port>` for any open TCP port (e.g. PostgreSQL `:5432`, Redis `:6379`), while `ProjectActions` has no one-click launcher for a project's active web UI.
- **Fix:** Show the browser launcher only when a service exposes an HTTP/web interface (or explicit URL template), and add a one-click project-level open action in `ProjectActions`.

### 7. No live status badges or search in the project sidebar
- **Files:** `Sources/DevDock/Views/WorkspaceView.swift` (lines 17–22)
- **Issue:** Across 20–30 projects, the sidebar only shows a plain folder icon and name—no running count, error indicator, favorite badge, or `.searchable` filter.
- **Fix:** Add live status/running count badges, favorite indicator, and sidebar search.

### 8. Crowded sidebar toolbar with 5 buttons
- **Files:** `Sources/DevDock/Views/WorkspaceView.swift` (lines 25–33)
- **Issue:** Five buttons (`Ports`, `Actions`, `Add Project`, `Scan Workspace`, `Import JSON`) sit inside a `170–220 pt` sidebar column and collapse into an overflow menu on narrower windows.
- **Fix:** Group `Add Project`, `Scan Workspace`, and `Import JSON` under a single **`+` menu**, leaving `Ports` and `Actions` unobstructed.

---

## P2 — Medium UX Bugs & Polish

### 9. No copy feedback; minor errors interrupt via modal `alert`
- **Files:** `Sources/DevDock/Views/WorkspaceView.swift` (lines 79–83, 100–102), `Sources/DevDock/Views/ProjectActions.swift` (lines 52–55)
- **Issue:** Copy buttons give no confirmation feedback. Also, `messagePresented` suppresses `model.message` whenever `conflict != nil`.
- **Fix:** Add brief visual confirmation on copy buttons and use a dismissible inline banner for non-blocking messages.

### 10. Fixed menu bar popover height and no quick filter
- **Files:** `Sources/DevDock/Views/WorkspaceMenu.swift` (lines 10–16, 48)
- **Issue:** `.frame(width: 390, height: 480)` leaves dead space for 1–2 projects and lacks search for large workspaces. `RunningBadge` counts only `.running` (omitting `.starting`).
- **Fix:** Use content-fitted height with a max cap and add a compact search field at the top.

### 11. Console height is fixed at `150 pt`
- **Files:** `Sources/DevDock/Views/ConsoleView.swift` (line 37)
- **Issue:** `150 pt` (~7–8 lines) is cramped when inspecting stack traces, with no expand or resize affordance.
- **Fix:** Add an **Expand / Collapse** toggle or draggable resize handle.

### 12. Command palette (`⌘K`) lacks keyboard navigation and regenerates `UUID` IDs
- **Files:** `Sources/DevDock/Views/CommandPalette.swift` (lines 13–17, 34–38)
- **Issue:** Users cannot move selection with arrow keys (only `Enter` runs `actions.first`). `Action` generates a new `UUID()` on every evaluation, breaking SwiftUI list diffing.
- **Fix:** Use deterministic IDs and support arrow-key selection + `Enter`.

### 13. `Choose Editor` immediately launches the editor after picking it
- **Files:** `Sources/DevDock/Views/ProjectActions.swift` (lines 32–40)
- **Issue:** Changing the preferred editor calls `openEditor()` immediately even when the user only wants to update the setting.
- **Fix:** Move editor configuration into `Settings` and let changing it save without launching.

### 14. Service card hides command and working directory
- **Files:** `Sources/DevDock/Views/ServiceCard.swift`
- **Issue:** The card does not display the command or relative working directory, and `Edit` is disabled while running—making it impossible to inspect the running command.
- **Fix:** Show a single-line monospaced command (and working directory when set) on the card.

---

## Phased Implementation Plan

Each phase is scoped as an independent commit/milestone. Time estimates are for the implementing agent; each phase ends with `swift build`, `swift test`, `swiftlint lint --no-cache Sources Tests Package.swift`, and checkbox updates in `future.md` / `tr/future.tr.md`.

### Phase 0 — Scan Workspace Improvements *(completed · `696f99b`)*
- **Files:** `ProjectDiscovery.swift`, `WorkspaceScan.swift`, `DiscoveryDraft.swift`, `DiscoveryRow.swift`, `DiscoveryView.swift`, `WorkspaceModel.swift`, `WorkspaceView.swift`, `en.lproj` & `tr.lproj`, `DiscoveryTests.swift`
- **Tasks:**
  - [x] Persistent `DiscoverySession`: results survive window closes and only reset on **Clear**; **Scan** scans all configured roots on demand; **Add project folder** inserts a single folder directly.
  - [x] Project search, **Only with suggestions** filter, **Select all / Clear selection**, and summary counts (`new · already tracked · selected`).
  - [x] Collapsible project rows, stack badges (`Manifest`, `Node`, `Python`, `Swift`, `Docker`), `package.json` script previews, and **+ Add Service** before import.
  - [x] `package.json` automatic port inference, `devdock.json` precedence, and monorepo subfolder scanning (`frontend/`, `backend/`, `api/`, `web/`, `server/`) + unit tests (`DiscoveryTests` + `translationParity` passed, 0 SwiftLint violations).
  - [ ] *Remaining verification:* Full `DevDock` executable build once the untracked `MacUpdateInstaller.swift` compile error is resolved.

### Phase 1 — Quick Wins & SwiftUI Bug Fixes *(~8–12 min)*
- **Findings covered:** #3, #4 (search & identity bug), #8, #12, #14
- **Files:** `ServiceCard.swift`, `PortListView.swift`, `CommandPalette.swift`, `WorkspaceView.swift`, `en.lproj` & `tr.lproj`
- **Tasks:**
  - [ ] Make the full `Output` header bar in `ServiceCard` clickable via `.contentShape(Rectangle())` (keeping `PinConsoleButton` independent).
  - [ ] Display a single-line monospaced command summary (and relative working directory when set) on `ServiceCard`, readable even while running.
  - [ ] Replace `ForEach(..., id: \.offset)` in `PortListView` with a stable key (`"\(listener.pid)-\(listener.address)"`) and add a live search field by port, command, or project.
  - [ ] Use deterministic `Action.id` in `CommandPalette` and add arrow-key selection + `Enter` execution.
  - [ ] Group `Add Project`, `Scan Workspace`, and `Import JSON` under a single `+` menu in the sidebar toolbar.
- **Acceptance criteria:** Clicking anywhere on the `Output` bar toggles logs; `Ports` confirmation alerts stay bound to the right row across 2s refreshes; `⌘K` supports arrow-key navigation; build/test/lint pass.

### Phase 2 — Workspace Management: Delete, Rename & Reorder *(~10–15 min)*
- **Findings covered:** #1
- **Files:** `WorkspaceModel.swift`, `WorkspaceView.swift`, `ServiceCard.swift`, `RuleEditor.swift`, `Tests/DevDockCoreTests/`, `en.lproj` & `tr.lproj`
- **Tasks:**
  - [ ] Add project removal, project rename, service deletion, and service reordering methods to `WorkspaceModel` (with active-service guard/stop handling).
  - [ ] Add confirmed **Remove Project** and **Rename** to the sidebar context menu and project menu; clean up favorites and pinned consoles on removal.
  - [ ] Add confirmed **Delete Service** and **Move Up / Move Down** controls on `ServiceCard` / `RuleEditor`.
  - [ ] Add unit tests covering deletion and reordering persistence.
- **Acceptance criteria:** Projects and services can be deleted and reordered from the UI without editing `projects.json`; `Start All` follows the updated order; active runs are protected from accidental deletion.

### Phase 3 — Native macOS Settings (`⌘,`) & Update Wiring *(~12–18 min)*
- **Findings covered:** #2, #13
- **Files:** `DevDockApp.swift`, `Views/SettingsView.swift` *(new)*, `CommandPalette.swift`, `ProjectActions.swift`, `DiscoveryView.swift`, `Updates/`, `en.lproj` & `tr.lproj`
- **Tasks:**
  - [ ] Add a native `Settings` scene (`⌘,`) and `SettingsView` in `DevDockApp`.
  - [ ] **General** tab: default editor picker (saving without launching the project), global port shortcut (`PortShortcut`), default port conflict policy.
  - [ ] **Scan Roots** tab: add/remove `scannerRoots` (preserving default `~/Documents/Projects`).
  - [ ] **Updates** tab: wire existing `GitHubUpdateClient` and `MacUpdateInstaller` into a "Check for Updates" + confirmed install UI.
  - [ ] Simplify the shortcut picker out of `CommandPalette` and stop `Choose Editor` in `ProjectActions` from force-opening the editor.
- **Acceptance criteria:** `⌘,` opens Settings; changing the editor does not launch the project; all settings persist across relaunches; update checks work from the UI.

### Phase 4 — Smart Port Selection & Web UI Launcher *(~12–18 min)*
- **Findings covered:** #4 (browser launch), #5, #6
- **Files:** `ProjectRule.swift`, `ServiceSupervisor.swift`, `ListenerInventory.swift`, `RuleEditor.swift`, `ServiceCard.swift`, `ProjectActions.swift`, `PortListView.swift`, `WorkspaceModel.swift`, `Tests/DevDockCoreTests/`
- **Tasks:**
  - [ ] Add an opt-in per-service / global setting to automatically pick the nearest free port (`+1` via `ServiceSupervisor.nextFreePort`) when the default port is occupied, preserving explicit confirmation when downstream stack services exist.
  - [ ] Add lightweight HTTP/web UI detection (or explicit `browserTemplate`) so non-HTTP TCP ports (databases, caches) do not show misleading browser links.
  - [ ] Add per-row **Open in Browser** buttons in `PortListView` (`Managed`, `External`, `Pinned ports`) for web-capable listeners.
  - [ ] Add a one-click project-level **Open** launcher in `ProjectActions` for the project's active web UI.
  - [ ] Add real-process integration tests for nearest-free-port fallback and stack dependency confirmation.
- **Acceptance criteria:** Occupied default ports automatically resolve to the nearest free port when opted in and display clearly on the card; web UIs launch in one click from both `Ports` and project header; non-HTTP ports hide browser links.

### Phase 5 — Sidebar, Menu Bar & Console Ergonomics *(~10–15 min)*
- **Findings covered:** #7, #9, #10, #11
- **Files:** `WorkspaceView.swift`, `WorkspaceMenu.swift`, `ConsoleView.swift`, `ProjectActions.swift`, `ServiceCard.swift`, `en.lproj` & `tr.lproj`
- **Tasks:**
  - [ ] Add running count, error indicator, favorite badge, and `.searchable` filtering to sidebar project rows.
  - [ ] Add brief visual confirmation on copy actions; replace modal `alert` for non-blocking messages with a dismissible inline banner (without dropping messages while `conflict` is active).
  - [ ] Make the menu bar popover height content-fitted (with a max cap), add quick filtering, and reflect `.starting` services in `RunningBadge`.
  - [ ] Add an **Expand / Collapse** toggle (e.g. `150 pt` ↔ `340 pt`) or draggable resize handle to `ConsoleView`.
- **Acceptance criteria:** Workspaces with 20+ projects filter smoothly in both sidebar and menu bar; copy and info messages do not interrupt flow; console height adapts comfortably.
