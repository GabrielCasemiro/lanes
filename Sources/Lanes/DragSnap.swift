import AppKit

/// Hold the drag modifier (⇧) while dragging a window to see the lanes; drop to snap.
/// Also hold the span modifier (⌘) to stretch across lanes from where you pressed it.
/// Near the top/bottom of the screen the target becomes the top/bottom half.
@MainActor
final class DragSnap {
    private var monitor: Any?
    private var window: Window?
    private var startFrame: CGRect?
    private var moving = false
    private var anchor: (screen: NSScreen, lane: Int)?
    private var target: CGRect?
    private let overlay = Overlay()

    func start() {
        monitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        ) { [weak self] e in
            MainActor.assumeIsolated { self?.handle(e) }
        }
    }

    private func reset() {
        window = nil
        startFrame = nil
        moving = false
        anchor = nil
        target = nil
        overlay.hide()
    }

    private func handle(_ e: NSEvent) {
        let config = ConfigStore.shared.config
        guard config.dragSnap, AX.isTrusted else { return }
        let mouse = Geo.flip(NSEvent.mouseLocation)

        switch e.type {
        case .leftMouseDown:
            reset()
            window = Window.at(mouse)
            startFrame = window?.frame
        case .leftMouseDragged, .flagsChanged:
            guard let w = window, let start = startFrame else { return }
            if !moving {
                guard let f = w.frame else { return reset() }
                if f.size != start.size { return reset() } // resizing, not moving
                if f.origin == start.origin { return }
                moving = true
            }
            let flags = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags.contains(HotkeySpec.modifiers(config.dragModifier)) {
                update(mouse, span: flags.contains(HotkeySpec.modifiers(config.spanModifier)))
            } else {
                target = nil
                anchor = nil
                overlay.hide()
            }
        case .leftMouseUp:
            if moving, let w = window, let t = target, let start = startFrame {
                // Let the app finish its own drag before we place the window.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    MainActor.assumeIsolated { Commander.shared.move(w, from: start, to: t) }
                }
            }
            reset()
        default:
            break
        }
    }

    private func update(_ p: CGPoint, span: Bool) {
        guard let screen = Geo.screen(at: p) else { return }
        let S = Geo.visible(screen)
        let n = Geo.lanes(screen)
        let lane = min(n - 1, max(0, Int((p.x - S.minX) / S.width * CGFloat(n))))

        var s = Span(a: lane, b: lane + 1)
        if span {
            if anchor == nil || anchor!.screen != screen { anchor = (screen, lane) }
            s.a = min(anchor!.lane, lane)
            s.b = max(anchor!.lane, lane) + 1
        } else {
            anchor = nil
        }
        let py = (p.y - S.minY) / S.height
        if py < 0.12 { (s.r0, s.r1) = (0, 1) } else if py > 0.88 { (s.r0, s.r1) = (1, 2) }

        let t = Geo.place(S, span: s, lanes: n)
        target = t
        let label = "\(s.b - s.a)/\(n)  ·  \(Int(t.width))×\(Int(t.height))"
        overlay.show(on: screen, lanes: Geo.lanesRects(S, lanes: n), highlight: t, label: label)
    }
}

/// Transparent, click-through panel that draws the lanes while dragging.
@MainActor
final class Overlay {
    private let panel: NSPanel
    private let view = OverlayView()

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.overlayWindow)))
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.contentView = view
    }

    func show(on screen: NSScreen, lanes: [CGRect], highlight: CGRect, label: String) {
        if panel.frame != screen.frame { panel.setFrame(screen.frame, display: false) }
        // AX rects -> view-local AppKit rects.
        func local(_ r: CGRect) -> CGRect {
            Geo.flip(r).offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
        }
        view.lanes = lanes.map(local)
        view.highlight = local(highlight)
        view.label = label
        view.needsDisplay = true
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }
}

final class OverlayView: NSView {
    var lanes: [CGRect] = []
    var highlight: CGRect?
    var label = ""

    override func draw(_ dirtyRect: NSRect) {
        for r in lanes {
            let path = NSBezierPath(roundedRect: r.insetBy(dx: 2, dy: 2), xRadius: 12, yRadius: 12)
            NSColor.black.withAlphaComponent(0.10).setFill()
            path.fill()
            NSColor.white.withAlphaComponent(0.35).setStroke()
            path.lineWidth = 1.5
            path.setLineDash([6, 6], count: 2, phase: 0)
            path.stroke()
        }
        guard let h = highlight else { return }
        let path = NSBezierPath(roundedRect: h, xRadius: 12, yRadius: 12)
        NSColor.controlAccentColor.withAlphaComponent(0.28).setFill()
        path.fill()
        NSColor.controlAccentColor.withAlphaComponent(0.9).setStroke()
        path.lineWidth = 3
        path.stroke()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 22, weight: .semibold),
            .foregroundColor: NSColor.white,
            .shadow: { let s = NSShadow(); s.shadowBlurRadius = 6; s.shadowColor = .black; return s }(),
        ]
        let text = NSAttributedString(string: label, attributes: attrs)
        let size = text.size()
        text.draw(at: CGPoint(x: h.midX - size.width / 2, y: h.midY - size.height / 2))
    }
}
