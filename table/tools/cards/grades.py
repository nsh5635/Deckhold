"""What tells a card's grade at a glance, painted into its picture: 0 common, 1 rare, 2 epic, 3 legend (data/shop.json).
The common one keeps the plain stone frame. The others get a rim of metal, a name plate of their colour and a crest;
from epic on the crest has wings, and the picture of a legend fills the whole upper half behind the words.
No stars: those are for a card's level."""

RIM = {1: ("#f4fbff", "#7fb9f2", "#2b5f9e", "#d6ecff"), 2: ("#fbe9ff", "#c07cf5", "#5b2496", "#eec9ff"), 3: ("#fffbe0", "#ffce4f", "#9a5a0c", "#ffefad")}
GEM = {1: ("#eaf7ff", "#4aa3ff", "#0f3f8c"), 2: ("#ffe6ff", "#b44dff", "#4a0f86"), 3: ("#fff3d0", "#ff5a2c", "#8c1206")}
WIDE = {1: 13, 2: 16, 3: 20}  # of the rim, in the full card

CSS = """
.full.g1 .nm,.face.g1 .nm{background:linear-gradient(#4b8fd6,#1d4a86 55%,#153a6c);border-color:#d6ecff;color:#fff}
.full.g2 .nm,.face.g2 .nm{background:linear-gradient(#a45be0,#5b2496 55%,#431474);border-color:#eec9ff;color:#fff}
.full.g3 .nm,.face.g3 .nm{background:linear-gradient(#ffe9a0,#f2b632 45%,#b8740f);border-color:#fff3c0;color:#2a1200}
.full.g1 .nm,.full.g2 .nm{-webkit-text-stroke-color:#fff}.full.g3 .nm{-webkit-text-stroke-color:#2a1200}
.g1 .nm,.g2 .nm{text-shadow:0 3px 5px rgba(0,0,20,.7)}.g3 .nm{text-shadow:0 1px 0 rgba(255,250,220,.8)}
.face.g1 .nm i{color:#cfe8ff}.face.g2 .nm i{color:#f3d5ff}.face.g3 .nm i{color:#6a1500}
.full.g1 .bx{border-color:#6fa6dc}.full.g2 .bx{border-color:#a767dd;background:linear-gradient(#f5eaf8,#e6d6ee)}
.full.g3 .bx{border-color:#e9b23c;background:linear-gradient(#2f2119,#150d0a)}.full.g3 .tx{color:#fff1cf}.full.g3 .tx b{color:#ffd566}.full.g3 .fl{color:#e6c585;border-top-color:rgba(255,206,79,.5)}
.full.g1 .ty{border-color:#a9cff2}.full.g2 .ty{border-color:#d3a2f2}.full.g3 .ty{border-color:#ffd566}
.full.g3 .art{left:0;top:0;width:750px;height:640px;border-radius:0;box-shadow:none}.full.g3 .hero{height:500px;bottom:30px}
.face.g3 .art{left:0;top:0;width:496px;height:600px;border-radius:0}
.full.g1,.full.g2,.full.g3{border-radius:32px}.face.g1,.face.g2,.face.g3{border-radius:30px}
.grade{left:0;top:0;width:100%;height:100%}
"""


def deco(g, full):
    """the rim and the crest, as a picture of lines over the card"""
    if not g:
        return ""
    w, h = (750, 1050) if full else (496, 692)
    k = 1 if full else 0.92
    a, b, c, d = RIM[g]
    t = WIDE[g] * k
    n = f"{'f' if full else 's'}{g}"
    x, y = lambda q: f"{q:.1f}", None
    rim = lambda at, wide, paint, more="": f'<rect x="{at:.1f}" y="{at:.1f}" width="{w - 2 * at:.1f}" height="{h - 2 * at:.1f}" rx="{max(4, 30 - at):.1f}" fill="none" stroke="{paint}" stroke-width="{wide:.1f}" {more}/>'
    o = [f'''<svg class="grade" viewBox="0 0 {w} {h}"><defs><linearGradient id="r{n}" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{a}"/><stop offset=".18" stop-color="{b}"/><stop offset=".34" stop-color="{c}"/><stop offset=".5" stop-color="{a}"/><stop offset=".66" stop-color="{b}"/><stop offset=".84" stop-color="{c}"/><stop offset="1" stop-color="{d}"/></linearGradient>
<linearGradient id="v{n}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset=".45" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></linearGradient>
<radialGradient id="g{n}" cx=".38" cy=".3" r=".8"><stop offset="0" stop-color="{GEM[g][0]}"/><stop offset=".4" stop-color="{GEM[g][1]}"/><stop offset="1" stop-color="{GEM[g][2]}"/></radialGradient>
<filter id="b{n}" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="{9 + 5 * g}"/></filter></defs>''']
    o.append(rim(t, 16 + 10 * g, GEM[g][1] if g < 3 else "#ffb52e", f'filter="url(#b{n})" opacity="{(0, .75, .85, .95)[g]}"'))  # the light inside the rim
    o.append(rim(t / 2, t, f"url(#r{n})"))
    o.append(rim(1.5, 3, "#1a1208"))
    o.append(rim(t + 1, 3, "rgba(20,12,4,.75)"))
    if g > 1:
        o.append(rim(t + 7, 2.5, b))
    for up in (True, False) if full else (True,):
        o.append(crest(g, n, w / 2, t + 2 if up else h - t - 2, k * (1 if up else 0.9), 1 if up else -1, c))
    if g == 3:  # clasps in the middle of the sides
        for at in ((w * 0, 1), (w, -1)):
            o.append(f'<g transform="translate({at[0]} {h * .46}) scale({at[1] * k} {k})"><path d="M0 -74 Q30 -46 27 -20 L42 0 L27 20 Q30 46 0 74Z" fill="url(#v{n})" stroke="#2a1500" stroke-width="3"/><path d="M8 -17 L25 0 L8 17Z" fill="url(#g{n})" stroke="#2a1500" stroke-width="2.5"/></g>')
    return "".join(o) + "</svg>"


def crest(g, n, x, y, k, way, dark):
    ink = 'stroke="#140c1c" stroke-width="3" stroke-linejoin="round"'
    metal = f'fill="url(#v{n})" {ink}'
    s = []
    if g == 1:
        s.append(f'<path d="M-74 -14 L-30 -14 L0 -14 L30 -14 L74 -14 Q52 12 30 14 L0 36 L-30 14 Q-52 12 -74 -14Z" {metal}/>')
        gem = "M0 -17 L19 3 L0 27 L-19 3Z"
    else:
        feathers = 3 if g == 2 else 5
        for side in (1, -1):
            for i in reversed(range(feathers)):
                long, low = 104 + (28 if g == 3 else 0) - i * 17, 6 + i * 10
                s.append(f'<path transform="scale({side} 1)" d="M14 {low - 14} Q{long * .55:.0f} {low - 24} {long} {low - 20} Q{long * .8:.0f} {low + 4} 14 {low + 12}Z" {metal}/>')
        if g == 3 and way > 0:
            s.append(f'<path d="M-40 -2 L-46 -30 L-22 -14 L0 -40 L22 -14 L46 -30 L40 -2Z" transform="translate(0 6)" {metal}/>')
        s.append(f'<path d="M0 -20 L34 8 L22 38 L0 54 L-22 38 L-34 8Z" {metal}/>')
        gem = "M0 -9 L23 11 L14 32 L0 43 L-14 32 L-23 11Z"
    s.append(f'<path d="{gem}" fill="url(#g{n})" stroke="{dark}" stroke-width="2.5"/><path d="M-9 {4 if g > 1 else 0} L0 {-4 if g > 1 else -9} L5 {3 if g > 1 else -2} L-5 {14 if g > 1 else 8}Z" fill="#fff" opacity=".75"/>')
    return f'<g transform="translate({x:.1f} {y:.1f}) scale({k} {k * way})" filter="drop-shadow(0 3px 4px rgba(0,0,0,.6))">{"".join(s)}</g>'
