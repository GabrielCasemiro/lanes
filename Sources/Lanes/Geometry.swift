import AppKit

/// A window position in lane units: columns [a, b) out of N lanes, rows [r0, r1) out of 2.
struct Span: Equatable {
    var a: Int
    var b: Int
    var r0: Int = 0
    var r1: Int = 2
}

@MainActor
enum Geo {
    static var primaryHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }

    /// AppKit (bottom-left origin) <-> AX (top-left origin). The transform is its own inverse.
    static func flip(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height)
    }

    static func flip(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x, y: primaryHeight - p.y)
    }

    static func visible(_ s: NSScreen) -> CGRect { flip(s.visibleFrame) }
    static func full(_ s: NSScreen) -> CGRect { flip(s.frame) }

    /// Display holding most of the given AX rect.
    static func screen(for r: CGRect) -> NSScreen {
        NSScreen.screens.max { a, b in
            area(full(a).intersection(r)) < area(full(b).intersection(r))
        } ?? NSScreen.screens[0]
    }

    static func screen(at p: CGPoint) -> NSScreen? {
        NSScreen.screens.first { full($0).contains(p) }
    }

    static func neighbor(of s: NSScreen, _ dir: Int) -> NSScreen? {
        let sorted = NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }
        guard let i = sorted.firstIndex(of: s), sorted.indices.contains(i + dir) else { return nil }
        return sorted[i + dir]
    }

    static func lanes(_ s: NSScreen) -> Int {
        let configured = ConfigStore.shared.config.lanes
        if configured > 0 { return configured }
        return s.frame.width / s.frame.height >= 2.1 ? 4 : 2
    }

    static var gap: CGFloat { CGFloat(max(0, ConfigStore.shared.config.gap)) }

    /// Rect for fractional edges inside `S`, with equal gaps between neighbors and at screen edges.
    static func place(_ S: CGRect, x0: Double, x1: Double, y0: Double = 0, y1: Double = 1) -> CGRect {
        let g = gap
        let w = S.width - g, h = S.height - g
        let left = S.minX + g + w * x0, right = S.minX + w * x1
        let top = S.minY + g + h * y0, bottom = S.minY + h * y1
        return CGRect(x: left.rounded(), y: top.rounded(),
                      width: (right - left).rounded(), height: (bottom - top).rounded())
    }

    static func place(_ S: CGRect, span: Span, lanes n: Int) -> CGRect {
        place(S, x0: Double(span.a) / Double(n), x1: Double(span.b) / Double(n),
              y0: Double(span.r0) / 2, y1: Double(span.r1) / 2)
    }

    /// Inverse of `place`: the fractional edges of `f` inside `S`.
    static func fractions(_ f: CGRect, in S: CGRect) -> FracRect {
        let g = gap
        let w = S.width - g, h = S.height - g
        let x0 = (f.minX - S.minX - g) / w, x1 = (f.maxX - S.minX) / w
        let y0 = (f.minY - S.minY - g) / h, y1 = (f.maxY - S.minY) / h
        func r(_ v: CGFloat) -> Double { (Double(min(1, max(0, v))) * 1000).rounded() / 1000 }
        return FracRect(x: r(x0), y: r(y0), w: r(x1) - r(x0), h: r(y1) - r(y0))
    }

    static func place(_ S: CGRect, frac f: FracRect) -> CGRect {
        place(S, x0: f.x, x1: f.x + f.w, y0: f.y, y1: f.y + f.h)
    }

    /// Snap an arbitrary frame to the nearest lane span.
    static func infer(_ f: CGRect, in S: CGRect, lanes n: Int) -> Span {
        let fr = fractions(f, in: S)
        let a = min(n - 1, max(0, Int((fr.x * Double(n)).rounded())))
        let b = min(n, max(a + 1, Int(((fr.x + fr.w) * Double(n)).rounded())))
        var span = Span(a: a, b: b)
        // Only treat the window as half-height if it is clearly aligned to a row.
        let y0 = fr.y * 2, y1 = (fr.y + fr.h) * 2
        if abs(y0 - y0.rounded()) < 0.15, abs(y1 - y1.rounded()) < 0.15 {
            span.r0 = min(1, max(0, Int(y0.rounded())))
            span.r1 = min(2, max(span.r0 + 1, Int(y1.rounded())))
        }
        return span
    }

    static func lanesRects(_ S: CGRect, lanes n: Int) -> [CGRect] {
        (0..<n).map { place(S, span: Span(a: $0, b: $0 + 1), lanes: n) }
    }

    private static func area(_ r: CGRect) -> CGFloat { r.isNull ? 0 : r.width * r.height }
}
