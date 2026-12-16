"""Draws the wild animals (A: Velvet the tarantula, M: Dot the humming frog, J: Specs the spectacled
caiman, two tiles long) and writes scripts/art_wild.gd.

The other critters come from the web version's art export (scripts/art_data.gd). These two were
added in the Godot version only, in the same style: a soft radial fill, a darker outline, a
ground shadow, and four faces (happy, wait, sad, sleep).

    python tools/wild_art.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "scripts", "art_wild.gd")
MOODS = ["happy", "wait", "sad", "sleep"]


def svg(body):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 100 100">' + body + "</svg>")


def grad(gid, stops, cx=0.42, cy=0.28):
    s = "".join('<stop offset="%s" stop-color="%s"/>' % (o, c) for o, c in stops)
    return '<radialGradient id="%s" cx="%s" cy="%s" r="0.85" fx="%s" fy="%s">%s</radialGradient>' % (gid, cx, cy, cx, cy, s)


def face(lx, rx, ey, my, mood, line, er=5.2, blush="#ff8f87", mouth_w=7.0):
    """Eyes at (lx, ey) and (rx, ey), mouth centred at x=(lx+rx)/2, y=my."""
    mx = (lx + rx) / 2.0
    out = []
    w = 'fill="none" stroke="%s" stroke-linecap="round" stroke-linejoin="round"' % line
    if mood == "happy":
        for x in (lx, rx):
            out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s stroke-width="2.6"/>' % (x - er, ey + 1.5, x, ey - er - 1.5, x + er, ey + 1.5, w))
        out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="#7a2a2a" stroke="%s" stroke-width="1.8" stroke-linejoin="round"/>'
                   % (mx - mouth_w, my, mx, my + mouth_w * 1.4, mx + mouth_w, my, mx, my + 1.5, mx - mouth_w, my, line))
        out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1fZ" fill="#f07c86"/>'
                   % (mx - mouth_w * 0.45, my + mouth_w * 0.75, mx, my + mouth_w * 0.35, mx + mouth_w * 0.45, my + mouth_w * 0.75, mx, my + mouth_w * 1.15, mx - mouth_w * 0.45, my + mouth_w * 0.75))
    elif mood == "sleep":
        for x in (lx, rx):
            out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s stroke-width="2.4"/>' % (x - er, ey, x, ey + er * 0.8, x + er, ey, w))
        out.append('<ellipse cx="%.1f" cy="%.1f" rx="2.2" ry="1.8" fill="#7a2a2a" stroke="%s" stroke-width="1.2"/>' % (mx, my + 2, line))
        out.append('<path d="M78 14 h7 l-7 8 h7 M86 4 h5 l-5 6 h5" %s stroke-width="2"/>' % w)
    else:
        for x in (lx, rx):
            out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#160f0b" stroke="%s" stroke-width="1.2"/>' % (x, ey, er, er * 1.08, line))
            out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#fff"/>' % (x + er * 0.32, ey - er * 0.38, er * 0.36, er * 0.33))
            out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="#fff" opacity=".85"/>' % (x - er * 0.42, ey + er * 0.42, er * 0.16, er * 0.16))
        if mood == "wait":
            out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s stroke-width="2"/>' % (mx - mouth_w * 0.6, my + 1, mx, my + 3.4, mx + mouth_w * 0.6, my + 1, w))
        else:
            # sad: heavy lids and a frown
            for x in (lx, rx):
                out.append('<path d="M%.1f %.1f L%.1f %.1f L%.1f %.1fZ" fill="%s"/>' % (x - er - 1, ey - 0.5, x + er + 1, ey - 0.5, x + er + 1, ey - er - 2, line))
                out.append('<path d="M%.1f %.1f L%.1f %.1f" %s stroke-width="1.8"/>' % (x - er - 0.5, ey - 0.4, x + er + 0.5, ey - 0.4, w))
            out.append('<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" %s stroke-width="2"/>' % (mx - mouth_w * 0.6, my + 3.4, mx, my - 0.6, mx + mouth_w * 0.6, my + 3.4, w))
    if mood in ("happy", "wait"):
        out.append('<ellipse cx="%.1f" cy="%.1f" rx="4.6" ry="2.8" fill="%s" opacity=".55"/>' % (lx - er * 1.2, my - 1, blush))
        out.append('<ellipse cx="%.1f" cy="%.1f" rx="4.6" ry="2.8" fill="%s" opacity=".55"/>' % (rx + er * 1.2, my - 1, blush))
    return "".join(out)


# ---------------------------------------------------------------- Velvet, the tarantula

def tarantula(mood):
    line = "#1d1224"
    d = ["<defs>", grad("tb", [("0", "#8d6aa0"), (".5", "#4c3458"), ("1", "#24182c")]),
         grad("ta", [("0", "#7a5a8c"), (".55", "#3e2a4a"), ("1", "#1d1224")], 0.5, 0.2), "</defs>"]
    d.append('<ellipse cx="50" cy="94" rx="44" ry="4.6" fill="#3a2a14" opacity=".2"/>')
    # eight legs, four a side, each a bent stroke with a light band at the knee
    legs = [((30, 58), (12, 40), (8, 26)), ((28, 64), (8, 58), (3, 50)), ((29, 70), (8, 76), (4, 88)), ((33, 75), (18, 86), (16, 94))]
    for side in (1, -1):
        for a, b, c in legs:
            ax, bx, cx = (a[0], b[0], c[0]) if side == 1 else (100 - a[0], 100 - b[0], 100 - c[0])
            path = "M%d %d Q%d %d %d %d" % (ax, a[1], bx, b[1], cx, c[1])
            d.append('<path d="%s" fill="none" stroke="%s" stroke-width="8.4" stroke-linecap="round"/>' % (path, line))
            d.append('<path d="%s" fill="none" stroke="#4c3458" stroke-width="5" stroke-linecap="round"/>' % path)
            d.append('<circle cx="%d" cy="%d" r="2.6" fill="#e9b7c9" stroke="%s" stroke-width="1"/>' % (bx, b[1], line))
    # the abdomen behind and the round head-body in front
    d.append('<ellipse cx="50" cy="40" rx="24" ry="20" fill="url(#ta)" stroke="%s" stroke-width="2.2"/>' % line)
    for i in range(14):
        x = 30 + i * 3
        d.append('<path d="M%d %d l-1.5 -4" stroke="#8d6aa0" stroke-width="1.4" stroke-linecap="round" opacity=".8"/>' % (x, 22 + abs(i - 6.5) * 1.0))
    d.append('<ellipse cx="50" cy="63" rx="26" ry="22" fill="url(#tb)" stroke="%s" stroke-width="2.4"/>' % line)
    d.append('<ellipse cx="41" cy="51" rx="9" ry="4" fill="#fff" opacity=".18" transform="rotate(-20 41 51)"/>')
    # fuzz around the edge
    for i in range(18):
        import math
        t = math.pi * (0.95 + i / 17 * 1.1)
        x, y = 50 + 26 * math.cos(t), 63 + 22 * math.sin(t)
        d.append('<path d="M%.1f %.1f l%.1f %.1f" stroke="%s" stroke-width="1.3" stroke-linecap="round"/>'
                 % (x, y, 3 * math.cos(t), 3 * math.sin(t), line))
    # tiny fangs (pedipalps) under the mouth
    d.append('<path d="M45 81 q-2 5 1 7 M55 81 q2 5 -1 7" fill="none" stroke="%s" stroke-width="3" stroke-linecap="round"/>' % line)
    d.append(face(41, 59, 59, 69, mood, line, er=5.4, blush="#ff9fc0", mouth_w=6))
    return svg("".join(d))


# ---------------------------------------------------------------- Dot, the humming frog

def humming_frog(mood):
    line = "#2a170e"
    d = ["<defs>", grad("fb", [("0", "#b98a5e"), (".55", "#7a4e30"), ("1", "#3e2416")]),
         grad("fv", [("0", "#fff1dc"), (".6", "#f3c79a"), ("1", "#d99a62")], 0.5, 0.3), "</defs>"]
    d.append('<ellipse cx="50" cy="94" rx="38" ry="4.4" fill="#3a2a14" opacity=".2"/>')
    # back legs tucked at the sides
    for x in (20, 80):
        d.append('<ellipse cx="%d" cy="80" rx="13" ry="9" fill="url(#fb)" stroke="%s" stroke-width="2"/>' % (x, line))
    for x in (9, 16, 84, 91):
        d.append('<ellipse cx="%d" cy="89" rx="4" ry="3" fill="#e8b98a" stroke="%s" stroke-width="1.2"/>' % (x, line))
    # a plump body with a small pointed head: humming frogs are narrow-mouthed frogs
    d.append('<path d="M18 66 Q16 40 38 34 Q50 26 62 34 Q84 40 82 66 Q82 90 50 91 Q18 90 18 66Z" fill="url(#fb)" stroke="%s" stroke-width="2.4" stroke-linejoin="round"/>' % line)
    d.append('<path d="M30 72 Q50 64 70 72 Q70 88 50 88 Q30 88 30 72Z" fill="url(#fv)"/>')
    # cream dots on the back
    for x, y, r in [(27, 52, 2.2), (73, 52, 2.2), (34, 44, 1.6), (66, 44, 1.6), (24, 64, 1.8), (76, 64, 1.8), (50, 34, 1.5), (40, 36, 1.2), (60, 36, 1.2)]:
        d.append('<circle cx="%s" cy="%s" r="%s" fill="#fff3d6" opacity=".9"/>' % (x, y, r))
    d.append('<ellipse cx="40" cy="40" rx="10" ry="4" fill="#fff" opacity=".2" transform="rotate(-20 40 40)"/>')
    # front feet
    for x in (36, 64):
        d.append('<path d="M%d 80 Q%d 85 %d 90" fill="none" stroke="%s" stroke-width="9" stroke-linecap="round"/>' % (x, x - 2 if x < 50 else x + 2, x - 3 if x < 50 else x + 3, line))
        d.append('<path d="M%d 80 Q%d 85 %d 90" fill="none" stroke="#7a4e30" stroke-width="5.4" stroke-linecap="round"/>' % (x, x - 2 if x < 50 else x + 2, x - 3 if x < 50 else x + 3))
    d.append(face(40, 60, 50, 60, mood, line, er=4.6, mouth_w=5.5))
    return svg("".join(d))


# ---------------------------------------------------------------- Specs, the spectacled caiman

def svg_wide(body):
    """A 2:1 picture for an animal two tiles long, lying across."""
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="256" viewBox="0 0 200 100">' + body + "</svg>")


def caiman(mood):
    line = "#1b2410"
    d = ["<defs>", grad("cb", [("0", "#a9b86a"), (".55", "#6c7d3a"), ("1", "#3a4720")], 0.4, 0.25),
         grad("cv", [("0", "#fbf3d2"), (".6", "#e8dca4"), ("1", "#c9b878")], 0.5, 0.3), "</defs>"]
    d.append('<ellipse cx="100" cy="94" rx="92" ry="4.6" fill="#3a2a14" opacity=".2"/>')
    # the tail, sweeping off to the right with a row of ridges on top
    d.append('<path d="M120 58 Q160 50 194 66 Q196 70 190 71 Q158 74 122 80Z" fill="url(#cb)" stroke="%s" stroke-width="2.2" stroke-linejoin="round"/>' % line)
    for i in range(7):
        x = 128 + i * 9
        y = 56 + i * 1.6
        d.append('<path d="M%.1f %.1f l3 -5 l3 5" fill="#55652c" stroke="%s" stroke-width="1.2" stroke-linejoin="round"/>' % (x, y, line))
    # short legs, two a side
    for x in (52, 74, 104, 124):
        d.append('<ellipse cx="%d" cy="84" rx="9" ry="7" fill="url(#cb)" stroke="%s" stroke-width="2"/>' % (x, line))
        d.append('<path d="M%d 89 l-2 3 M%d 89 l0 3.5 M%d 89 l2 3" stroke="%s" stroke-width="1.4" stroke-linecap="round"/>' % (x - 3, x, x + 3, line))
    # the long body, pale belly, and bumpy scutes along the back
    d.append('<path d="M40 62 Q44 40 80 40 Q118 38 134 52 Q140 66 130 78 Q100 90 66 86 Q40 84 40 62Z" fill="url(#cb)" stroke="%s" stroke-width="2.4" stroke-linejoin="round"/>' % line)
    d.append('<path d="M52 74 Q90 66 128 72 Q118 84 88 85 Q62 85 52 74Z" fill="url(#cv)" opacity=".9"/>')
    for row, y0 in ((0, 47), (1, 55)):
        for i in range(6):
            x = 64 + i * 11 + row * 5
            d.append('<ellipse cx="%d" cy="%.1f" rx="3.6" ry="2.4" fill="#55652c" stroke="%s" stroke-width="1"/>' % (x, y0 - abs(i - 2.5) * 0.6, line))
    # the head on the left: a long snout, nostrils at the tip, eyes up on top
    d.append('<path d="M6 60 Q8 50 24 48 Q38 38 56 40 Q68 44 66 60 Q64 72 46 72 L14 70 Q6 68 6 60Z" fill="url(#cb)" stroke="%s" stroke-width="2.4" stroke-linejoin="round"/>' % line)
    d.append('<path d="M12 66 Q30 70 52 68" fill="none" stroke="%s" stroke-width="1.6" stroke-linecap="round"/>' % line)
    for x in (10, 15):
        d.append('<ellipse cx="%d" cy="54" rx="1.4" ry="1.1" fill="%s"/>' % (x, line))
    # raised eye bumps, and the pale "spectacles" ridge between the eyes that gives it its name
    for x in (34, 54):
        d.append('<ellipse cx="%d" cy="42" rx="8" ry="7" fill="url(#cb)" stroke="%s" stroke-width="2"/>' % (x, line))
    d.append('<path d="M38 50 Q44 46 50 50" fill="none" stroke="#e8dca4" stroke-width="2.6" stroke-linecap="round"/>')
    d.append('<ellipse cx="74" cy="46" rx="12" ry="3.6" fill="#fff" opacity=".18" transform="rotate(-8 74 46)"/>')
    d.append(face(34, 54, 42, 58, mood, line, er=4.6, blush="#f6a08a", mouth_w=6))
    return svg_wide("".join(d))


def icon(body):
    return '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24">' + body + "</svg>"


# Badges and chips for dusk, night, sleepers and predators, in the same style as art_data.gd's icons.
ICONS = {
    # keep away: a warning triangle
    "icon_danger": icon('<path d="M12 2.8 L22 20.5 H2Z" fill="#e8624f" stroke="#2b2118" stroke-width="1.3" stroke-linejoin="round"/>'
                        '<path d="M12 9 V14.2" stroke="#fff6e8" stroke-width="2.4" stroke-linecap="round"/>'
                        '<circle cx="12" cy="17.4" r="1.3" fill="#fff6e8"/>'),
    "icon_sleep": icon('<path d="M5 8 H11 L5 15 H11" fill="none" stroke="#5b6fd6" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'
                       '<path d="M14 4 H19 L14 9.5 H19" fill="none" stroke="#5b6fd6" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>'),
}


def cold_rock():
    """The rock from art_data.gd without its warm glow: rocks at night have cooled."""
    src = open(os.path.join(ROOT, "scripts", "art_data.gd"), encoding="utf-8").read()
    i = src.index('"piece_R": """') + len('"piece_R": """')
    svg_r = src[i:src.index('"""', i)]
    glow = '<ellipse cx="50" cy="56" rx="44" ry="34" fill="url(#glow)"/>'
    assert glow in svg_r
    return svg_r.replace(glow, "")


def main():
    art = {}
    for m in MOODS:
        art["A_" + m] = tarantula(m)
        art["M_" + m] = humming_frog(m)
        art["J_" + m] = caiman(m)
    art.update(ICONS)
    art["piece_R_cold"] = cold_rock()
    lines = ["# Generated by tools/wild_art.py: the wild friends and the dusk, night and predator icons.",
             "extends RefCounted", "", "const SVG := {"]
    for k, v in art.items():
        lines.append('\t"%s": """%s""",' % (k, v))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", OUT, len(art), "pictures")


if __name__ == "__main__":
    main()
