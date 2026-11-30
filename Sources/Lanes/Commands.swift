import AppKit

enum Command: String, CaseIterable {
    case moveLeft, moveRight, grow, shrink, up, down
    case lane1, lane2, lane3, lane4, lane5, lane6
    case maximize, center
    case leftHalf, rightHalf, leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
    case agentGrid, tileAll, nextDisplay, undo

    var title: String {
        switch self {
        case .moveLeft: "Move One Lane Left"
        case .moveRight: "Move One Lane Right"
        case .grow: "Grow by One Lane"
        case .shrink: "Shrink by One Lane"
        case .up: "Top Half / Full Height"
        case .down: "Bottom Half / Full Height"
        case .lane1, .lane2, .lane3, .lane4, .lane5, .lane6: "Lane \(laneIndex! + 1)"
        case .maximize: "Maximize"
        case .center: "Center (cycle widths)"
        case .leftHalf: "Left Half"
        case .rightHalf: "Right Half"
        case .leftThird: "Left Third"
        case .centerThird: "Center Third"
        case .rightThird: "Right Third"
        case .leftTwoThirds: "Left Two Thirds"
        case .rightTwoThirds: "Right Two Thirds"
        case .agentGrid: "Grid Front App's Windows"
        case .tileAll: "Tile All Windows on Display"
        case .nextDisplay: "Move to Next Display"
        case .undo: "Undo Last Move"
        }
    }

    var laneIndex: Int? {
        switch self {
        case .lane1: 0
        case .lane2: 1
        case .lane3: 2
        case .lane4: 3
        case .lane5: 4
        case .lane6: 5
        default: nil
        }
    }

    /// Fixed fractional placements (x0, x1).
    var fraction: (Double, Double)? {
        switch self {
        case .leftHalf: (0, 1 / 2)
        case .rightHalf: (1 / 2, 1)
        case .leftThird: (0, 1 / 3)
        case .centerThird: (1 / 3, 2 / 3)
        case .rightThird: (2 / 3, 1)
        case .leftTwoThirds: (0, 2 / 3)
        case .rightTwoThirds: (1 / 3, 1)
        default: nil
        }
    }
}

@MainActor
final class Commander {
    static let shared = Commander()

    private var history: [(Window, CGRect)] = []

    func run(_ cmd: Command) {
        guard AX.isTrusted else {
            AX.requestTrust()
            return
        }
        switch cmd {
        case .agentGrid: return agentGrid()
        case .tileAll: return tileAll()
        case .undo: return undo()
        default: break
        }

        guard let w = Window.focused(), let f = w.frame else { return NSSound.beep() }
        var screen = Geo.screen(for: f)
        var S = Geo.visible(screen)
        var n = Geo.lanes(screen)
        var span = Geo.infer(f, in: S, lanes: n)
        NSLog("Lanes: \(cmd.rawValue) frame=\(f) lanes=\(n) span=\(span.a)..<\(span.b) rows=\(span.r0)..<\(span.r1)")

        switch cmd {
        case .moveLeft, .moveRight:
            let dir = cmd == .moveLeft ? -1 : 1
            let width = span.b - span.a
            if (dir < 0 && span.a > 0) || (dir > 0 && span.b < n) {
                span.a += dir
                span.b += dir
            } else if let other = Geo.neighbor(of: screen, dir) {
                // Walk off the edge onto the adjacent display.
                screen = other
                S = Geo.visible(other)
                n = Geo.lanes(other)
                let w2 = min(width, n)
                span.a = dir > 0 ? 0 : n - w2
                span.b = span.a + w2
            } else if width > 1 {
                // Pushing against the edge squeezes the window toward it, one lane at a time.
                if dir > 0 { span.a += 1 } else { span.b -= 1 }
            } else {
                return NSSound.beep()
            }
        case .grow:
            if span.b < n { span.b += 1 } else if span.a > 0 { span.a -= 1 } else { return NSSound.beep() }
        case .shrink:
            guard span.b - span.a > 1 else { return NSSound.beep() }
            span.b -= 1
        case .up:
            (span.r0, span.r1) = (span.r0, span.r1) == (1, 2) ? (0, 2) : (0, 1)
        case .down:
            (span.r0, span.r1) = (span.r0, span.r1) == (0, 1) ? (0, 2) : (1, 2)
        case .maximize:
            span = Span(a: 0, b: n)
        case .lane1, .lane2, .lane3, .lane4, .lane5, .lane6:
            let i = cmd.laneIndex!
            guard i < n else { return NSSound.beep() }
            span = Span(a: i, b: i + 1, r0: span.r0, r1: span.r1)
        case .center:
            return move(w, from: f, to: centered(f, in: S))
        case .nextDisplay:
            guard NSScreen.screens.count > 1 else { return NSSound.beep() }
            let next = Geo.neighbor(of: screen, 1)
                ?? NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }[0]
            let frac = Geo.fractions(f, in: S)
            return move(w, from: f, to: Geo.place(Geo.visible(next), frac: frac))
        default:
            if let (x0, x1) = cmd.fraction {
                return move(w, from: f, to: Geo.place(S, x0: x0, x1: x1))
            }
        }
        move(w, from: f, to: Geo.place(S, span: span, lanes: n))
    }

    /// Cycle through configured center widths.
    private func centered(_ f: CGRect, in S: CGRect) -> CGRect {
        let widths = ConfigStore.shared.config.centerWidths.isEmpty ? [0.5] : ConfigStore.shared.config.centerWidths
        let isCentered = abs(f.midX - S.midX) < 24
        var next = widths[0]
        if isCentered, let i = widths.firstIndex(where: { abs(f.width - Geo.place(S, x0: 0.5 - $0 / 2, x1: 0.5 + $0 / 2).width) < 24 }) {
            next = widths[(i + 1) % widths.count]
        }
        return Geo.place(S, x0: 0.5 - next / 2, x1: 0.5 + next / 2)
    }

    // MARK: - Multi-window

    /// Grid all windows of the frontmost app on its display — e.g. several Claude Code terminals.
    private func agentGrid() {
        guard let app = NSWorkspace.shared.frontmostApplication else { return NSSound.beep() }
        let screen = currentScreen()
        let wins = Window.windows(of: app).filter { on(screen, $0) }
        grid(wins, on: screen)
    }

    private func tileAll() {
        let screen = currentScreen()
        grid(Window.all().filter { on(screen, $0) }, on: screen)
    }

    /// Balanced grid: as few rows as possible given the lane count, last row stretched.
    func grid(_ wins: [Window], on screen: NSScreen) {
        let framed = wins.compactMap { w in w.frame.map { (w, $0) } }
        guard !framed.isEmpty else { return NSSound.beep() }
        // Keep the user's current left-to-right order.
        let sorted = framed.sorted { ($0.1.minX, $0.1.minY) < ($1.1.minX, $1.1.minY) }
        let n = sorted.count
        let maxCols = max(Geo.lanes(screen), 2)
        let rows = Int((Double(n) / Double(maxCols)).rounded(.up))
        let cols = Int((Double(n) / Double(rows)).rounded(.up))
        let S = Geo.visible(screen)
        var i = 0
        for r in 0..<rows {
            let k = min(cols, n - r * cols)
            for c in 0..<k {
                let rect = Geo.place(S, x0: Double(c) / Double(k), x1: Double(c + 1) / Double(k),
                                     y0: Double(r) / Double(rows), y1: Double(r + 1) / Double(rows))
                move(sorted[i].0, from: sorted[i].1, to: rect)
                i += 1
            }
        }
    }

    private func currentScreen() -> NSScreen {
        if let f = Window.focused()?.frame { return Geo.screen(for: f) }
        return NSScreen.main ?? NSScreen.screens[0]
    }

    private func on(_ screen: NSScreen, _ w: Window) -> Bool {
        guard let f = w.frame else { return false }
        return Geo.screen(for: f) == screen
    }

    // MARK: - Undo

    func move(_ w: Window, from old: CGRect, to new: CGRect) {
        history.removeAll { $0.0.isSame(w) && $0.1 == old }
        history.append((w, old))
        if history.count > 100 { history.removeFirst() }
        w.setFrame(new)
    }

    private func undo() {
        guard let w = Window.focused(),
              let i = history.lastIndex(where: { $0.0.isSame(w) }) else { return NSSound.beep() }
        let (_, old) = history.remove(at: i)
        w.setFrame(old)
    }
}
