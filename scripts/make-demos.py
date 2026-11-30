#!/usr/bin/env python3
"""Generate the animated SVG demos used in the README (docs/demos/*.svg).

Each demo is a looping SMIL animation of a 3440×1440 ultrawide split into 4 lanes.
Run: python3 scripts/make-demos.py
"""
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "docs" / "demos"
SX, SY, SW, SH, G = 32, 48, 896, 360, 6  # screen area inside the bezel, and window gap
EASE, LINEAR = "0.45 0 0.2 1", "0 0 1 1"
MONO = "ui-monospace, SFMono-Regular, Menlo, monospace"


def place(x0, x1, y0=0.0, y1=1.0):
    """Fractional edges -> rect, with even gaps (same formula as Geometry.swift)."""
    w, h = SW - G, SH - G
    left, right = SX + G + w * x0, SX + w * x1
    top, bottom = SY + G + h * y0, SY + h * y1
    return (round(left, 2), round(top, 2), round(right - left, 2), round(bottom - top, 2))


def lanes(a, b, r0=0, r1=1, rows=1):
    return place(a / 4, b / 4, r0 / rows, r1 / rows)


class Demo:
    def __init__(self, name, title, dur):
        self.name, self.title, self.dur = name, title, dur
        self.layers, self.badges = [], []

    def kt(self, ts):
        return ";".join(f"{t / self.dur:.4f}" for t in ts)

    def frames(self, frames, attrs=("x", "y", "width", "height")):
        """frames: [(t, values) or (t, values, 'linear')] -> SMIL animates."""
        frames = [(f[0], f[1], f[2] if len(f) > 2 else "ease") for f in frames]
        if frames[0][0] > 0:
            frames.insert(0, (0, frames[0][1], "ease"))
        if frames[-1][0] < self.dur:
            frames.append((self.dur, frames[-1][1], "ease"))
        splines = ";".join(LINEAR if f[2] == "linear" else EASE for f in frames[1:])
        kt = self.kt([f[0] for f in frames])
        return "".join(
            f'<animate attributeName="{a}" dur="{self.dur}s" repeatCount="indefinite" keyTimes="{kt}" '
            f'values="{";".join(str(f[1][i]) for f in frames)}" calcMode="spline" keySplines="{splines}"/>'
            for i, a in enumerate(attrs))

    def visible(self, spans, fade=0.15, attr="opacity"):
        pts = [(0.0, 0)]
        for s, e in spans:
            pts += [(s, 0), (s + fade, 1), (e - fade, 1), (e, 0)]
        pts.append((self.dur, 0))
        return (f'<animate attributeName="{attr}" dur="{self.dur}s" repeatCount="indefinite" '
                f'keyTimes="{self.kt([t for t, _ in pts])}" values="{";".join(str(v) for _, v in pts)}"/>')

    def window(self, kind, title, frames, focus=(), n=1):
        x, y, w, h = frames[0][1]
        body = BODIES[kind](n)
        self.layers.append(f'''<svg x="{x}" y="{y}" width="{w}" height="{h}" overflow="hidden">{self.frames(frames)}
  <rect width="100%" height="100%" rx="7" fill="{BG[kind]}"/>
  <rect width="100%" height="17" fill="#ffffff" fill-opacity="0.07"/>
  <circle cx="11" cy="8.5" r="3.6" fill="#ff5f57"/><circle cx="22" cy="8.5" r="3.6" fill="#febc2e"/><circle cx="33" cy="8.5" r="3.6" fill="#28c840"/>
  <text x="44" y="12.5" font-size="10" fill="{TITLE[kind]}">{title}</text>
  {body}
  <rect width="100%" height="100%" rx="7" fill="none" stroke="#5b8dff" stroke-width="5" opacity="0">{self.visible(focus)}</rect>
</svg>''')

    def step(self, s, e, keys, label):
        self.badges.append(f'''<g opacity="0">{self.visible([(s, e)])}
  <rect x="230" y="462" width="500" height="40" rx="20" fill="#f2b62d"/>
  <text x="256" y="488" font-family="{MONO}" font-size="17" font-weight="700" fill="#14171c">{keys}</text>
  <text x="356" y="488" font-size="15" font-weight="600" fill="#14171c">{label}</text>
</g>''')

    def raw(self, svg):
        self.layers.append(svg)

    def write(self):
        svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 515" font-family="-apple-system, BlinkMacSystemFont, 'Segoe UI', Helvetica, Arial, sans-serif">
  <title>{self.title}</title>
  <defs><linearGradient id="wall" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#26374a"/><stop offset="1" stop-color="#47627a"/></linearGradient></defs>
  <rect x="20" y="20" width="920" height="400" rx="16" fill="#14171c"/>
  <rect x="{SX}" y="32" width="{SW}" height="376" rx="6" fill="url(#wall)"/>
  <rect x="{SX}" y="32" width="{SW}" height="16" fill="#000000" fill-opacity="0.35"/>
  <rect x="440" y="420" width="80" height="18" fill="#14171c"/>
  <rect x="380" y="438" width="200" height="9" rx="4.5" fill="#14171c"/>
  <g stroke="#ffffff" stroke-opacity="0.2" stroke-dasharray="5 6" stroke-width="1.5">
    <line x1="256" y1="48" x2="256" y2="408"/><line x1="480" y1="48" x2="480" y2="408"/><line x1="704" y1="48" x2="704" y2="408"/>
  </g>
  <g fill="#ffffff" fill-opacity="0.5" font-size="10" font-weight="600" letter-spacing="1.2">
    <text x="42" y="396">LANE 1</text><text x="266" y="396">LANE 2</text><text x="490" y="396">LANE 3</text><text x="714" y="396">LANE 4</text>
  </g>
  {"".join(self.layers)}
  {"".join(self.badges)}
</svg>
'''
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / f"{self.name}.svg").write_text(svg)
        print(f"docs/demos/{self.name}.svg  ({len(svg) // 1024} KB)")


BG = {"code": "#1d2230", "web": "#f5f6f8", "term": "#0e1014"}
TITLE = {"code": "#cfd5df", "web": "#5d6470", "term": "#cfd5df"}


def text_lines(lines, color):
    out = "".join(
        f'<text x="12" y="{38 + i * 17}" fill="{color}"{" fill-opacity=\"0.5\"" if dim else ""}>{t}</text>'
        for i, (t, dim) in enumerate(lines))
    return f'<g font-family="{MONO}" font-size="11">{out}</g>'


TERM_LINES = [
    [("&gt; claude", 0), ("✻ Editing src/auth.ts", 1), ("● Edit  +12 −4", 0)],
    [("&gt; claude", 0), ("✻ Running tests…", 1), ("✓ 48 passed", 0)],
    [("&gt; claude", 0), ("✻ Reading routes.ts", 1), ("● Plan ready", 0)],
    [("&gt; claude", 0), ("✻ Writing migration…", 1), ("● Edit  +40", 0)],
    [("&gt; claude", 0), ("✻ Reviewing diff", 1), ("? Needs input", 0)],
]
BODIES = {
    "code": lambda n: text_lines([('import { Router } from "express"', 0), ("export const auth = Router()", 0),
                                  ('auth.post("/login", async (req) =&gt; {', 0), ("  const user = await find(req.body)", 0),
                                  ("  // TODO: rate limit", 1), ("  return sign(user)", 0), ("})", 0)], "#9fb3d9"),
    "term": lambda n: text_lines(TERM_LINES[(n - 1) % len(TERM_LINES)], "#b9f3c9"),
    "web": lambda n: ('<rect x="12" y="28" width="70%" height="60" rx="5" fill="#c9ced8"/>'
                      '<rect x="12" y="100" width="55%" height="10" rx="3" fill="#c9ced8"/>'
                      '<rect x="12" y="118" width="45%" height="10" rx="3" fill="#c9ced8"/>'
                      '<rect x="12" y="136" width="60%" height="10" rx="3" fill="#c9ced8"/>'),
}

# ---------------------------------------------------------------- demos


def overview():
    d = Demo("overview", "Lanes: move, grow, jump, agent grid and workspace restore on an ultrawide", 14)
    ed0, ed1, ed2 = lanes(0, 1), lanes(1, 2), lanes(1, 3)
    d.window("code", "auth.ts — VS Code",
             [(0, ed0), (1.2, ed0), (1.6, ed1), (2.8, ed1), (3.2, ed2), (12.6, ed2), (13.2, ed0)], focus=[(0.8, 3.7)])
    br0, br1 = (575, 118, 300, 230), lanes(3, 4)
    d.window("web", "localhost:3000", [(0, br0), (4.4, br0), (4.8, br1), (12.6, br1), (13.2, br0)], focus=[(4.0, 5.5)])
    for i in range(3):
        free = (300 + i * 34, 82 + i * 78, 250, 150)
        grid, stack = place(i / 3, (i + 1) / 3), lanes(0, 1, i, i + 1, rows=3)
        d.window("term", f"claude — agent {i + 1}",
                 [(0, free), (6.0, free), (6.4, grid), (8.0, grid), (8.4, stack), (12.6, stack), (13.2, free)],
                 focus=[(5.6, 8.9)], n=i + 1)
    d.step(0.9, 2.45, "⌃⌥→", "Move one lane right")
    d.step(2.5, 4.05, "⌃⌥⇧→", "Grow by one lane")
    d.step(4.1, 5.65, "⌃⌥4", "Jump to lane 4")
    d.step(5.7, 7.65, "⌃⌥A", "Agent grid: tile every terminal")
    d.step(7.7, 9.65, "⌃⌥⌘1", "Restore your workspace")
    d.step(9.75, 12.6, "✓", "Agents · editor · browser, in their lanes")
    d.write()


def move():
    d = Demo("move", "Move a window one lane at a time with Control-Option-arrow", 9)
    l = [lanes(i, i + 1) for i in range(4)]
    d.window("code", "auth.ts — VS Code",
             [(0, l[0]), (1.0, l[0]), (1.4, l[1]), (2.4, l[1]), (2.8, l[2]), (3.8, l[2]), (4.2, l[3]),
              (5.6, l[3]), (6.0, l[0])], focus=[(0, 9)])
    d.step(0.8, 2.2, "⌃⌥→", "Move one lane right")
    d.step(2.2, 3.6, "⌃⌥→", "…and again")
    d.step(3.6, 5.4, "⌃⌥→", "At the edge it hops to your next display")
    d.step(5.4, 8.6, "⌃⌥1", "Jump straight to lane 1")
    d.write()


def grow():
    d = Demo("grow", "Grow and shrink a window by one lane with Control-Option-Shift-arrow", 9)
    d.window("term", "claude — agent 1", [(0, lanes(0, 1))], n=1)
    d.window("code", "auth.ts — VS Code",
             [(0, lanes(1, 2)), (1.0, lanes(1, 2)), (1.4, lanes(1, 3)), (2.6, lanes(1, 3)), (3.0, lanes(1, 4)),
              (4.6, lanes(1, 4)), (5.0, lanes(1, 3)), (6.2, lanes(1, 3)), (6.6, lanes(1, 2))], focus=[(0, 9)])
    d.step(0.8, 2.4, "⌃⌥⇧→", "Grow by one lane")
    d.step(2.4, 4.4, "⌃⌥⇧→", "Lanes 2–4: 2566 px wide")
    d.step(4.4, 6.0, "⌃⌥⇧←", "Shrink by one lane")
    d.step(6.0, 8.6, "⌃⌥⇧←", "Back to a single lane")
    d.write()


def stack():
    d = Demo("stack", "Stack windows in the top and bottom half of a lane", 10)
    d.window("code", "auth.ts — VS Code", [(0, lanes(0, 3))])
    br_full, br_top = lanes(3, 4), lanes(3, 4, 0, 1, 2)
    d.window("web", "localhost:3000", [(0, br_full), (1.0, br_full), (1.4, br_top), (8.6, br_top), (9.2, br_full)],
             focus=[(0.6, 2.6)])
    t_free, t_lane, t_bottom = (430, 150, 250, 150), lanes(3, 4), lanes(3, 4, 1, 2, 2)
    d.window("term", "claude — agent 1",
             [(0, t_free), (3.4, t_free), (3.8, t_lane), (5.4, t_lane), (5.8, t_bottom), (8.6, t_bottom), (9.2, t_free)],
             focus=[(2.8, 7.4)])
    d.step(0.8, 2.6, "⌃⌥↑", "Top half of the lane")
    d.step(3.0, 5.0, "⌃⌥4", "Jump the terminal to lane 4")
    d.step(5.2, 7.2, "⌃⌥↓", "Bottom half: two windows, one lane")
    d.step(7.4, 8.8, "⌃⌥↑ ↑", "Press again for full height")
    d.write()


def center():
    d = Demo("center", "Center a window at a comfortable reading width, cycling 50, 60 and 40 percent", 10)
    full, c50, c60, c40 = lanes(0, 4), place(.25, .75), place(.2, .8), place(.3, .7)
    d.window("code", "auth.ts — VS Code",
             [(0, full), (1.0, full), (1.4, c50), (3.0, c50), (3.4, c60), (5.0, c60), (5.4, c40), (7.0, c40), (7.4, full)],
             focus=[(0, 10)])
    d.step(0.8, 2.8, "⌃⌥C", "Center at 50%: no more 3440 px lines")
    d.step(2.8, 4.8, "⌃⌥C", "Press again: 60%")
    d.step(4.8, 6.8, "⌃⌥C", "…and 40%")
    d.step(6.8, 9.4, "⌃⌥↩", "Maximize")
    d.write()


def agent_grid():
    d = Demo("agent-grid", "Tile every terminal running an AI coding agent into a balanced grid with Control-Option-A", 9)
    d.window("code", "auth.ts — VS Code", [(0, lanes(1, 3))])
    rows = [[place(c / 3, (c + 1) / 3, 0, .5) for c in range(3)], [place(c / 2, (c + 1) / 2, .5, 1) for c in range(2)]]
    targets = rows[0] + rows[1]
    for i in range(5):
        free = (120 + i * 120, 70 + (i % 3) * 70, 250, 160)
        d.window("term", f"claude — agent {i + 1}",
                 [(0, free), (1.4, free), (1.9, targets[i]), (7.6, targets[i]), (8.2, free)], focus=[(1.0, 7.6)], n=i + 1)
    d.step(1.0, 3.6, "⌃⌥A", "Agent grid: all windows of the front app")
    d.step(3.6, 7.6, "✓", "5 agents → 3 + 2, in any terminal")
    d.write()


def workspace():
    d = Demo("workspace", "Save a multi-app layout and restore it with Control-Option-Command-1", 11)
    ed, br = lanes(1, 3), lanes(3, 4)
    terms = [lanes(0, 1, i, i + 1, 3) for i in range(3)]
    mess = {"ed": (150, 90, 520, 260), "br": (380, 70, 330, 240),
            "t": [(560, 120, 260, 160), (90, 200, 260, 160), (300, 230, 260, 150)]}
    d.window("code", "auth.ts — VS Code", [(0, ed), (2.8, ed), (3.6, mess["ed"]), (5.6, mess["ed"]), (6.1, ed)])
    d.window("web", "localhost:3000", [(0, br), (2.9, br), (3.7, mess["br"]), (5.6, mess["br"]), (6.1, br)])
    for i in range(3):
        d.window("term", f"claude — agent {i + 1}",
                 [(0, terms[i]), (3.0, terms[i]), (3.8, mess["t"][i]), (5.6, mess["t"][i]), (6.1, terms[i])], n=i + 1)
    d.step(0.6, 2.7, "Menu", "Save Current Layout as Workspace…")
    d.step(2.8, 5.4, "…", "Later: meetings, other projects, a messy desk")
    d.step(5.4, 7.8, "⌃⌥⌘1", "Restore it: apps launch, windows go home")
    d.step(7.8, 10.6, "✓", "Each window returns to its nearest slot")
    d.write()


def drag():
    d = Demo("drag", "Hold Shift while dragging to snap into a lane; add Command to span lanes", 11)
    off_x, off_y = 60, 8  # cursor position inside the window's title bar
    w, h = 300, 210
    start = (440, 150)
    lane1, span12 = lanes(0, 1), lanes(0, 2)
    # Cursor path (top-left of window = cursor - offset while dragging).
    c0 = (start[0] + off_x, start[1] + off_y)
    c1 = (150, 120)                                   # end of first drag (lane 1)
    c2 = (lane1[0] + off_x, lane1[1] + off_y)         # grab title bar of snapped window
    c3 = (380, c2[1])                                 # end of second drag (lane 2)
    win = [(0, (*start, w, h)), (0.8, (*start, w, h)),
           (2.6, (c1[0] - off_x, c1[1] - off_y, w, h), "linear"),
           (3.0, lane1),
           (4.4, lane1), (6.4, (c3[0] - off_x, c3[1] - off_y, lane1[2], lane1[3]), "linear"),
           (6.8, span12), (9.8, span12), (10.4, (*start, w, h))]
    d.window("code", "auth.ts — VS Code", win, focus=[(0.4, 9.8)])

    # Lane overlay while the modifier is held.
    # Lane under the cursor: it crosses x=256 at t≈2.05 (first drag) and t≈5.52 (second).
    hi = [(0, lanes(1, 2)), (2.05, lanes(0, 1)), (5.52, lanes(0, 2))]
    lane_boxes = "".join(
        f'<rect x="{r[0]}" y="{r[1]}" width="{r[2]}" height="{r[3]}" rx="7" fill="#000000" fill-opacity="0.12" '
        f'stroke="#ffffff" stroke-opacity="0.45" stroke-width="1.5" stroke-dasharray="6 6"/>' for r in (lanes(i, i + 1) for i in range(4)))
    kt_vals = ";".join(f"{t / d.dur:.4f}" for t, _ in hi + [(d.dur, None)])

    def discrete(i, attr):
        vals = ";".join(str(r[i]) for _, r in hi) + f";{hi[-1][1][i]}"
        return f'<animate attributeName="{attr}" dur="{d.dur}s" repeatCount="indefinite" calcMode="discrete" keyTimes="{kt_vals}" values="{vals}"/>'

    hl = lanes(1, 2)
    d.raw(f'''<g opacity="0">{d.visible([(1.3, 2.75), (4.7, 6.55)], fade=0.1)}
  {lane_boxes}
  <rect x="{hl[0]}" y="{hl[1]}" width="{hl[2]}" height="{hl[3]}" rx="7" fill="#5b8dff" fill-opacity="0.32" stroke="#5b8dff" stroke-width="3">
    {discrete(0, "x")}{discrete(2, "width")}
  </rect>
</g>''')

    # Cursor
    path = [(0, c0), (0.8, c0), (2.6, c1), (3.6, c1), (4.4, c2), (6.4, c3), (7.4, c3), (9.8, c3), (10.4, c0)]
    kt = ";".join(f"{t / d.dur:.4f}" for t, _ in path) + ";1"
    vals = ";".join(f"{x} {y}" for _, (x, y) in path) + f";{c0[0]} {c0[1]}"
    splines = ";".join([LINEAR if t in (2.6, 6.4) else EASE for t, _ in path[1:]] + [EASE])
    d.raw(f'''<g><animateTransform attributeName="transform" type="translate" dur="{d.dur}s" repeatCount="indefinite"
    keyTimes="{kt}" values="{vals}" calcMode="spline" keySplines="{splines}"/>
  <path d="M0 0 L0 17 L4.5 13 L7.5 20 L10.5 18.8 L7.6 12 L13 12 Z" fill="#ffffff" stroke="#14171c" stroke-width="1.2"/>
</g>''')
    d.step(0.8, 3.2, "⇧ drag", "Hold Shift to see the lanes, drop to snap")
    d.step(4.2, 7.2, "⇧⌘ drag", "Add Command to span several lanes")
    d.step(7.2, 9.8, "✓", "Lanes 1–2: 1708 px")
    d.write()


if __name__ == "__main__":
    for demo in (overview, move, grow, stack, center, agent_grid, workspace, drag):
        demo()
