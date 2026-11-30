import AppKit
import ApplicationServices

/// Thin helpers over the Accessibility C API.
enum AX {
    static func value(_ el: AXUIElement, _ attr: String) -> CFTypeRef? {
        var v: CFTypeRef?
        guard AXUIElementCopyAttributeValue(el, attr as CFString, &v) == .success else { return nil }
        return v
    }

    static func element(_ el: AXUIElement, _ attr: String) -> AXUIElement? {
        guard let v = value(el, attr), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    static func elements(_ el: AXUIElement, _ attr: String) -> [AXUIElement] {
        (value(el, attr) as? [AXUIElement]) ?? []
    }

    static func string(_ el: AXUIElement, _ attr: String) -> String? {
        value(el, attr) as? String
    }

    static func bool(_ el: AXUIElement, _ attr: String) -> Bool? {
        (value(el, attr) as? NSNumber)?.boolValue
    }

    static func point(_ el: AXUIElement, _ attr: String) -> CGPoint? {
        guard let v = value(el, attr), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var p = CGPoint.zero
        return AXValueGetValue(v as! AXValue, .cgPoint, &p) ? p : nil
    }

    static func size(_ el: AXUIElement, _ attr: String) -> CGSize? {
        guard let v = value(el, attr), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        var s = CGSize.zero
        return AXValueGetValue(v as! AXValue, .cgSize, &s) ? s : nil
    }

    @discardableResult
    static func set(_ el: AXUIElement, _ attr: String, _ v: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(el, attr as CFString, v) == .success
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }
}

/// A window of another app. Frames are in AX coordinates (origin top-left of the primary display).
@MainActor
final class Window {
    let element: AXUIElement
    let pid: pid_t

    init(_ element: AXUIElement, pid: pid_t) {
        self.element = element
        self.pid = pid
    }

    static func focused() -> Window? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        guard let w = AX.element(axApp, kAXFocusedWindowAttribute) else { return nil }
        return Window(w, pid: app.processIdentifier)
    }

    /// The window under a point in AX coordinates.
    static func at(_ p: CGPoint) -> Window? {
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(p.x), Float(p.y), &hit) == .success,
              let hit else { return nil }
        var pid: pid_t = 0
        AXUIElementGetPid(hit, &pid)
        if pid == getpid() { return nil }
        if AX.string(hit, kAXRoleAttribute) == kAXWindowRole { return Window(hit, pid: pid) }
        if let w = AX.element(hit, kAXWindowAttribute) { return Window(w, pid: pid) }
        return nil
    }

    /// Standard, non-minimized windows of an app.
    static func windows(of app: NSRunningApplication) -> [Window] {
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        return AX.elements(axApp, kAXWindowsAttribute)
            .map { Window($0, pid: app.processIdentifier) }
            .filter { $0.isStandard && !$0.isMinimized }
    }

    /// Standard windows of every regular app, excluding Lanes itself.
    static func all() -> [Window] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isHidden && $0.processIdentifier != getpid() }
            .flatMap { windows(of: $0) }
    }

    var isStandard: Bool { AX.string(element, kAXSubroleAttribute) == kAXStandardWindowSubrole }
    var isMinimized: Bool { AX.bool(element, kAXMinimizedAttribute) ?? false }
    var app: NSRunningApplication? { NSRunningApplication(processIdentifier: pid) }

    var frame: CGRect? {
        guard let p = AX.point(element, kAXPositionAttribute),
              let s = AX.size(element, kAXSizeAttribute) else { return nil }
        return CGRect(origin: p, size: s)
    }

    func setFrame(_ r: CGRect) {
        // Apps with "enhanced user interface" (set by VoiceOver-aware tools) animate and
        // fight frame changes; switch it off while we move the window.
        let axApp = AXUIElementCreateApplication(pid)
        let enhanced = AX.bool(axApp, "AXEnhancedUserInterface") == true
        if enhanced { AX.set(axApp, "AXEnhancedUserInterface", kCFBooleanFalse) }

        var size = r.size
        var origin = r.origin
        let sizeValue = AXValueCreate(.cgSize, &size)!
        let originValue = AXValueCreate(.cgPoint, &origin)!
        // Size, position, size: handles moving between displays of different sizes.
        AX.set(element, kAXSizeAttribute, sizeValue)
        AX.set(element, kAXPositionAttribute, originValue)
        AX.set(element, kAXSizeAttribute, sizeValue)

        if enhanced { AX.set(axApp, "AXEnhancedUserInterface", kCFBooleanTrue) }
    }

    func raise() {
        AXUIElementPerformAction(element, kAXRaiseAction as CFString)
    }

    func isSame(_ other: Window) -> Bool {
        CFEqual(element, other.element)
    }
}
