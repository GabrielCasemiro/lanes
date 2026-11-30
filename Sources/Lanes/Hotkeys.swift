import AppKit
import Carbon

/// A parsed hotkey like "ctrl+alt+shift+left".
struct HotkeySpec {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let modifierFlags: NSEvent.ModifierFlags
    let key: String

    private static let keyCodes: [String: Int] = [
        "a": kVK_ANSI_A, "b": kVK_ANSI_B, "c": kVK_ANSI_C, "d": kVK_ANSI_D, "e": kVK_ANSI_E,
        "f": kVK_ANSI_F, "g": kVK_ANSI_G, "h": kVK_ANSI_H, "i": kVK_ANSI_I, "j": kVK_ANSI_J,
        "k": kVK_ANSI_K, "l": kVK_ANSI_L, "m": kVK_ANSI_M, "n": kVK_ANSI_N, "o": kVK_ANSI_O,
        "p": kVK_ANSI_P, "q": kVK_ANSI_Q, "r": kVK_ANSI_R, "s": kVK_ANSI_S, "t": kVK_ANSI_T,
        "u": kVK_ANSI_U, "v": kVK_ANSI_V, "w": kVK_ANSI_W, "x": kVK_ANSI_X, "y": kVK_ANSI_Y,
        "z": kVK_ANSI_Z,
        "0": kVK_ANSI_0, "1": kVK_ANSI_1, "2": kVK_ANSI_2, "3": kVK_ANSI_3, "4": kVK_ANSI_4,
        "5": kVK_ANSI_5, "6": kVK_ANSI_6, "7": kVK_ANSI_7, "8": kVK_ANSI_8, "9": kVK_ANSI_9,
        "-": kVK_ANSI_Minus, "=": kVK_ANSI_Equal, "[": kVK_ANSI_LeftBracket, "]": kVK_ANSI_RightBracket,
        ";": kVK_ANSI_Semicolon, "'": kVK_ANSI_Quote, ",": kVK_ANSI_Comma, ".": kVK_ANSI_Period,
        "/": kVK_ANSI_Slash, "\\": kVK_ANSI_Backslash, "`": kVK_ANSI_Grave,
        "left": kVK_LeftArrow, "right": kVK_RightArrow, "up": kVK_UpArrow, "down": kVK_DownArrow,
        "return": kVK_Return, "enter": kVK_Return, "space": kVK_Space, "tab": kVK_Tab,
        "delete": kVK_Delete, "backspace": kVK_Delete, "escape": kVK_Escape,
        "home": kVK_Home, "end": kVK_End, "pageup": kVK_PageUp, "pagedown": kVK_PageDown,
    ]

    init?(_ spec: String) {
        let parts = spec.lowercased().split(separator: "+").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let key = parts.last, let code = Self.keyCodes[key] else { return nil }
        var carbon: UInt32 = 0
        var flags: NSEvent.ModifierFlags = []
        for m in parts.dropLast() {
            switch m {
            case "ctrl", "control": carbon |= UInt32(controlKey); flags.insert(.control)
            case "alt", "opt", "option": carbon |= UInt32(optionKey); flags.insert(.option)
            case "shift": carbon |= UInt32(shiftKey); flags.insert(.shift)
            case "cmd", "command": carbon |= UInt32(cmdKey); flags.insert(.command)
            default: return nil
            }
        }
        self.keyCode = UInt32(code)
        self.carbonModifiers = carbon
        self.modifierFlags = flags
        self.key = key
    }

    /// Key equivalent for displaying the shortcut in an NSMenu.
    var menuKeyEquivalent: String {
        func scalar(_ v: Int) -> String { String(Character(UnicodeScalar(v)!)) }
        switch key {
        case "left": return scalar(NSLeftArrowFunctionKey)
        case "right": return scalar(NSRightArrowFunctionKey)
        case "up": return scalar(NSUpArrowFunctionKey)
        case "down": return scalar(NSDownArrowFunctionKey)
        case "return", "enter": return "\r"
        case "space": return " "
        case "tab": return "\t"
        case "delete", "backspace": return scalar(NSBackspaceCharacter)
        case "escape": return "\u{1b}"
        case "home": return scalar(NSHomeFunctionKey)
        case "end": return scalar(NSEndFunctionKey)
        case "pageup": return scalar(NSPageUpFunctionKey)
        case "pagedown": return scalar(NSPageDownFunctionKey)
        default: return key
        }
    }

    /// Parse a bare modifier list like "ctrl+alt+cmd".
    static func modifiers(_ spec: String) -> NSEvent.ModifierFlags {
        HotkeySpec(spec + "+a")?.modifierFlags ?? []
    }
}

@MainActor
final class HotkeyCenter {
    static let shared = HotkeyCenter()

    private var refs: [EventHotKeyRef] = []
    private var handlers: [UInt32: () -> Void] = [:]
    private var nextId: UInt32 = 1
    private var installed = false
    private(set) var failures: [String] = []

    private func install() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            MainActor.assumeIsolated { HotkeyCenter.shared.fire(id.id) }
            return noErr
        }, 1, &spec, nil, nil)
    }

    func unregisterAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        handlers.removeAll()
        failures.removeAll()
    }

    func register(_ spec: String, _ handler: @escaping () -> Void) {
        guard !spec.isEmpty else { return }
        guard let hk = HotkeySpec(spec) else {
            failures.append("Invalid hotkey: \(spec)")
            return
        }
        install()
        let id = nextId
        nextId += 1
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(hk.keyCode, hk.carbonModifiers,
                                         EventHotKeyID(signature: OSType(0x4C414E45) /* LANE */, id: id),
                                         GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            failures.append("Hotkey in use: \(spec)")
            return
        }
        refs.append(ref)
        handlers[id] = handler
    }

    private func fire(_ id: UInt32) {
        handlers[id]?()
    }
}
