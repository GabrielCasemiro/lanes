import AppKit

/// Save and restore the arrangement of all app windows ("AI Dev": terminal | editor | browser).
@MainActor
enum Workspaces {
    /// Snapshot every visible standard window as fractions of its display.
    static func snapshot(name: String) -> Workspace {
        let screens = NSScreen.screens
        var slots: [WorkspaceSlot] = []
        for w in Window.all() {
            guard let f = w.frame, let app = w.app, let bundleId = app.bundleIdentifier else { continue }
            let screen = Geo.screen(for: f)
            slots.append(WorkspaceSlot(
                bundleId: bundleId,
                appName: app.localizedName ?? bundleId,
                display: screens.firstIndex(of: screen),
                rect: Geo.fractions(f, in: Geo.visible(screen))))
        }
        slots.sort { ($0.display ?? 0, $0.rect.x, $0.rect.y) < ($1.display ?? 0, $1.rect.x, $1.rect.y) }
        return Workspace(name: name, launchApps: true, slots: slots)
    }

    static func apply(_ ws: Workspace) {
        guard AX.isTrusted else { return AX.requestTrust() }
        var order: [String] = []
        var groups: [String: [WorkspaceSlot]] = [:]
        for slot in ws.slots {
            if groups[slot.bundleId] == nil { order.append(slot.bundleId) }
            groups[slot.bundleId, default: []].append(slot)
        }
        for bundleId in order {
            let slots = groups[bundleId]!
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first {
                place(app, slots)
            } else if ws.launchApps ?? true,
                      let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
                let cfg = NSWorkspace.OpenConfiguration()
                cfg.activates = false
                NSWorkspace.shared.openApplication(at: url, configuration: cfg) { app, _ in
                    guard let app else { return }
                    // Give the app time to open its first window.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        MainActor.assumeIsolated { place(app, slots) }
                    }
                }
            }
        }
    }

    /// Assign each slot the nearest unassigned window of the app, so windows don't swap places.
    private static func place(_ app: NSRunningApplication, _ slots: [WorkspaceSlot]) {
        if app.isHidden { app.unhide() }
        var free = Window.windows(of: app).compactMap { w in w.frame.map { (w, $0) } }
        for slot in slots {
            guard !free.isEmpty else { break }
            let screens = NSScreen.screens
            let screen = slot.display.flatMap { screens.indices.contains($0) ? screens[$0] : nil } ?? screens[0]
            let target = Geo.place(Geo.visible(screen), frac: slot.rect)
            let i = free.indices.min { a, b in
                distance(free[a].1, target) < distance(free[b].1, target)
            }!
            let (w, f) = free.remove(at: i)
            Commander.shared.move(w, from: f, to: target)
            w.raise()
        }
    }

    private static func distance(_ a: CGRect, _ b: CGRect) -> CGFloat {
        hypot(a.midX - b.midX, a.midY - b.midY)
    }
}
