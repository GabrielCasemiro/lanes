import AppKit

/// A rectangle expressed as fractions (0...1) of a display's visible area.
struct FracRect: Codable, Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double
}

struct WorkspaceSlot: Codable {
    var bundleId: String
    var appName: String
    var display: Int?
    var rect: FracRect
}

struct Workspace: Codable {
    var name: String
    var launchApps: Bool?
    var slots: [WorkspaceSlot]
}

struct Config: Codable {
    /// Number of vertical lanes per display. 0 = auto (4 on ultrawide, 2 otherwise).
    var lanes: Int = 0
    /// Gap in points between windows and around screen edges.
    var gap: Double = 8
    /// Widths (fraction of screen) cycled by the "center" command.
    var centerWidths: [Double] = [0.5, 0.6, 0.4]
    var dragSnap: Bool = true
    /// Modifier held while dragging a window to show lanes.
    var dragModifier: String = "shift"
    /// Extra modifier held while dragging to span multiple lanes.
    var spanModifier: String = "cmd"
    /// Modifiers for workspace hotkeys; workspace N gets <modifiers>+N.
    var workspaceModifiers: String = "ctrl+alt+cmd"
    /// command name -> hotkey ("ctrl+alt+left"). Empty string disables.
    var hotkeys: [String: String] = Config.defaultHotkeys
    var workspaces: [Workspace] = []

    static let defaultHotkeys: [String: String] = [
        Command.moveLeft.rawValue: "ctrl+alt+left",
        Command.moveRight.rawValue: "ctrl+alt+right",
        Command.shrink.rawValue: "ctrl+alt+shift+left",
        Command.grow.rawValue: "ctrl+alt+shift+right",
        Command.up.rawValue: "ctrl+alt+up",
        Command.down.rawValue: "ctrl+alt+down",
        Command.maximize.rawValue: "ctrl+alt+return",
        Command.center.rawValue: "ctrl+alt+c",
        Command.leftHalf.rawValue: "ctrl+alt+[",
        Command.rightHalf.rawValue: "ctrl+alt+]",
        Command.leftThird.rawValue: "ctrl+alt+d",
        Command.centerThird.rawValue: "ctrl+alt+f",
        Command.rightThird.rawValue: "ctrl+alt+g",
        Command.leftTwoThirds.rawValue: "ctrl+alt+e",
        Command.rightTwoThirds.rawValue: "ctrl+alt+t",
        Command.lane1.rawValue: "ctrl+alt+1",
        Command.lane2.rawValue: "ctrl+alt+2",
        Command.lane3.rawValue: "ctrl+alt+3",
        Command.lane4.rawValue: "ctrl+alt+4",
        Command.lane5.rawValue: "ctrl+alt+5",
        Command.lane6.rawValue: "ctrl+alt+6",
        Command.agentGrid.rawValue: "ctrl+alt+a",
        Command.tileAll.rawValue: "ctrl+alt+shift+a",
        Command.nextDisplay.rawValue: "ctrl+alt+n",
        Command.undo.rawValue: "ctrl+alt+z",
    ]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lanes = try c.decodeIfPresent(Int.self, forKey: .lanes) ?? lanes
        gap = try c.decodeIfPresent(Double.self, forKey: .gap) ?? gap
        centerWidths = try c.decodeIfPresent([Double].self, forKey: .centerWidths) ?? centerWidths
        dragSnap = try c.decodeIfPresent(Bool.self, forKey: .dragSnap) ?? dragSnap
        dragModifier = try c.decodeIfPresent(String.self, forKey: .dragModifier) ?? dragModifier
        spanModifier = try c.decodeIfPresent(String.self, forKey: .spanModifier) ?? spanModifier
        workspaceModifiers = try c.decodeIfPresent(String.self, forKey: .workspaceModifiers) ?? workspaceModifiers
        // User entries override defaults; new default commands still show up.
        let user = try c.decodeIfPresent([String: String].self, forKey: .hotkeys) ?? [:]
        hotkeys = Config.defaultHotkeys.merging(user) { _, new in new }
        workspaces = try c.decodeIfPresent([Workspace].self, forKey: .workspaces) ?? []
    }
}

@MainActor
final class ConfigStore {
    static let shared = ConfigStore()
    private(set) var config = Config()
    var lastError: String?

    let url: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/lanes/config.json")

    func load() {
        lastError = nil
        guard let data = try? Data(contentsOf: url) else {
            config = Config()
            save()
            return
        }
        do {
            config = try JSONDecoder().decode(Config.self, from: data)
        } catch {
            lastError = "Config error: \(error.localizedDescription)"
            NSLog("Lanes: failed to parse config: \(error)")
        }
    }

    func update(_ change: (inout Config) -> Void) {
        change(&config)
        save()
    }

    func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try enc.encode(config).write(to: url, options: .atomic)
        } catch {
            NSLog("Lanes: failed to save config: \(error)")
        }
    }
}
