import AppKit
import DevDockCore
import Observation

@MainActor @Observable
final class PortWatch: NSObject {
    private(set) var inventory: ListenerInventory?
    private(set) var failed = false
    private(set) var pinned = (UserDefaults.standard.array(forKey: "portPins") as? [Int] ?? [3000, 5173, 8000])
        .filter { (1...65535).contains($0) }
    private var locked = false
    private var sleeping = false
    private var panels = 0
    private var nextInventory = ContinuousClock.now
    private var nextScan = ContinuousClock.now
    private var visible: Bool {
        panels > 0 || NSApp.windows.contains { $0.canBecomeMain && $0.occlusionState.contains(.visible) }
    }
    private var suspended: Bool { locked || sleeping }
    var needsInventory: Bool { !suspended && ContinuousClock.now >= nextInventory }

    override init() {
        super.init()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
        center.addObserver(self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(self, selector: #selector(lock),
                                name: .init("com.apple.screenIsLocked"), object: nil)
        distributed.addObserver(self, selector: #selector(unlock),
                                name: .init("com.apple.screenIsUnlocked"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(invalidate),
                                               name: NSWindow.didBecomeMainNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(invalidate),
                                               name: NSApplication.didBecomeActiveNotification, object: nil)
    }

    @objc private func sleep() { sleeping = true }
    @objc private func wake() {
        sleeping = false
        invalidate()
    }

    @objc private func lock() { locked = true }
    @objc private func unlock() {
        locked = false
        invalidate()
    }

    @objc func invalidate() {
        nextScan = .now
        nextInventory = .now
    }

    func present(_ open: Bool) {
        panels = max(0, panels + (open ? 1 : -1))
        if open { invalidate() }
    }

    func shouldScan(snapshots: [ServiceRunKey: ServiceSnapshot]) -> Bool {
        guard !suspended else { return false }
        let starting = snapshots.values.contains { $0.state == .starting }
        guard starting || ContinuousClock.now >= nextScan else { return false }
        nextScan = .now.advanced(by: .seconds(visible ? 1 : 8))
        return true
    }

    func refresh(_ supervisor: ServiceSupervisor, projects: [ProjectDefinition]) async {
        guard !suspended else { return }
        nextInventory = .now.advanced(by: .seconds(visible ? 2 : 12))
        inventory = try? await supervisor.inventory(projects: projects, pinned: pinned)
        failed = inventory == nil
    }

    func toggle(_ port: Int) {
        guard (1...65535).contains(port) else { return }
        if pinned.contains(port) { pinned.removeAll { $0 == port } } else { pinned.append(port) }
        UserDefaults.standard.set(pinned, forKey: "portPins")
        invalidate()
    }
}
