import AppKit

/// NSMenuItem that runs a closure.
final class ActionItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, hotkey: String? = nil, state: Bool = false, _ handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
        self.state = state ? .on : .off
        if let hotkey, let hk = HotkeySpec(hotkey) {
            keyEquivalent = hk.menuKeyEquivalent
            keyEquivalentModifierMask = hk.modifierFlags
        }
    }

    required init(coder: NSCoder) { fatalError() }

    @objc private func fire() { handler() }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let drag = DragSnap()
    private let store = ConfigStore.shared

    func applicationDidFinishLaunching(_ notification: Notification) {
        store.load()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: "Lanes")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        registerHotkeys()
        drag.start()
        if !AX.isTrusted { AX.requestTrust() }
    }

    private func registerHotkeys() {
        let hk = HotkeyCenter.shared
        hk.unregisterAll()
        for cmd in Command.allCases {
            if let spec = store.config.hotkeys[cmd.rawValue] {
                hk.register(spec) { Commander.shared.run(cmd) }
            }
        }
        for (i, ws) in store.config.workspaces.prefix(9).enumerated() {
            hk.register("\(store.config.workspaceModifiers)+\(i + 1)") { Workspaces.apply(ws) }
        }
    }

    private func reload() {
        store.load()
        registerHotkeys()
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let config = store.config

        if !AX.isTrusted {
            menu.addItem(ActionItem("⚠️ Grant Accessibility Access…") {
                AX.requestTrust()
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            })
            menu.addItem(.separator())
        }
        for problem in [store.lastError].compactMap({ $0 }) + HotkeyCenter.shared.failures {
            let item = NSMenuItem(title: "⚠️ \(problem)", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }

        func commandItem(_ cmd: Command) -> NSMenuItem {
            ActionItem(cmd.title, hotkey: config.hotkeys[cmd.rawValue]) { Commander.shared.run(cmd) }
        }

        menu.addItem(header("Lanes"))
        [.moveLeft, .moveRight, .grow, .shrink, .up, .down, .maximize, .center].forEach { menu.addItem(commandItem($0)) }
        let laneMenu = NSMenu()
        [.lane1, .lane2, .lane3, .lane4, .lane5, .lane6].forEach { laneMenu.addItem(commandItem($0)) }
        menu.addItem(submenu("Jump to Lane", laneMenu))
        let fixed = NSMenu()
        [.leftHalf, .rightHalf, .leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds]
            .forEach { fixed.addItem(commandItem($0)) }
        menu.addItem(submenu("Halves & Thirds", fixed))

        menu.addItem(.separator())
        menu.addItem(header("Multi-window"))
        [.agentGrid, .tileAll, .nextDisplay, .undo].forEach { menu.addItem(commandItem($0)) }

        menu.addItem(.separator())
        menu.addItem(header("Workspaces"))
        for (i, ws) in config.workspaces.enumerated() {
            let hotkey = i < 9 ? "\(config.workspaceModifiers)+\(i + 1)" : nil
            menu.addItem(ActionItem("\(ws.name)  (\(ws.slots.count) windows)", hotkey: hotkey) { Workspaces.apply(ws) })
        }
        menu.addItem(ActionItem("Save Current Layout as Workspace…") { [weak self] in self?.saveWorkspace() })
        if !config.workspaces.isEmpty {
            let del = NSMenu()
            for (i, ws) in config.workspaces.enumerated() {
                del.addItem(ActionItem(ws.name) { [weak self] in
                    self?.store.update { $0.workspaces.remove(at: i) }
                    self?.registerHotkeys()
                })
            }
            menu.addItem(submenu("Delete Workspace", del))
        }

        menu.addItem(.separator())
        menu.addItem(submenu("Settings", settingsMenu(config)))
        menu.addItem(ActionItem("Quit Lanes") { NSApp.terminate(nil) })
    }

    private func settingsMenu(_ config: Config) -> NSMenu {
        let m = NSMenu()
        let lanes = NSMenu()
        lanes.addItem(ActionItem("Auto (4 on ultrawide, 2 otherwise)", state: config.lanes == 0) { [weak self] in
            self?.store.update { $0.lanes = 0 }
        })
        for n in 2...6 {
            lanes.addItem(ActionItem("\(n) lanes", state: config.lanes == n) { [weak self] in
                self?.store.update { $0.lanes = n }
            })
        }
        m.addItem(submenu("Lanes per Display", lanes))

        let gaps = NSMenu()
        for g in [0.0, 4, 8, 12, 16, 24] {
            gaps.addItem(ActionItem("\(Int(g)) pt", state: config.gap == g) { [weak self] in
                self?.store.update { $0.gap = g }
            })
        }
        m.addItem(submenu("Window Gaps", gaps))

        m.addItem(ActionItem("Drag to Snap (hold \(config.dragModifier), add \(config.spanModifier) to span)",
                             state: config.dragSnap) { [weak self] in
            self?.store.update { $0.dragSnap.toggle() }
        })

        // Startup is handled by the launch agent installed by scripts/build-app.sh --install.
        let agent = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/com.gabrielcasemiro.lanes.plist")
        let always = NSMenuItem(title: FileManager.default.fileExists(atPath: agent.path)
                                ? "Starts at login, restarts if it crashes" : "Not set to start at login",
                                action: nil, keyEquivalent: "")
        always.isEnabled = false
        m.addItem(always)

        m.addItem(.separator())
        m.addItem(ActionItem("Edit Config File…") { [weak self] in
            guard let self else { return }
            NSWorkspace.shared.open(self.store.url)
        })
        m.addItem(ActionItem("Reload Config") { [weak self] in self?.reload() })
        return m
    }

    private func saveWorkspace() {
        // Capture before the dialog steals focus.
        let snapshot = Workspaces.snapshot(name: "")
        guard !snapshot.slots.isEmpty else { return NSSound.beep() }

        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Save Workspace"
        alert.informativeText = "Captured \(snapshot.slots.count) windows: "
            + Set(snapshot.slots.map(\.appName)).sorted().joined(separator: ", ")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "e.g. AI Dev"
        field.stringValue = "Workspace \(store.config.workspaces.count + 1)"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        var ws = snapshot
        ws.name = field.stringValue.isEmpty ? "Workspace" : field.stringValue
        store.update { $0.workspaces.append(ws) }
        registerHotkeys()
    }

    private func header(_ title: String) -> NSMenuItem {
        if #available(macOS 14.0, *) { return NSMenuItem.sectionHeader(title: title) }
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private func submenu(_ title: String, _ menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = menu
        return item
    }
}
