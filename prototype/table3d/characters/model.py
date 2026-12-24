"""Turns the measurements in people.py into skinned meshes, painted from the three pictures. Used by build.py."""
import os, math, numpy as np, cv2
from shapely.geometry import Polygon, Point
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt
from people import PEOPLE, F, S, B
HERE = os.path.dirname(os.path.abspath(__file__)); U = 1 / 900 # picture points to units: a person is about one unit high

def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def monotone(x, y, q): # a soft curve through measured points that never overshoots
    x, y = np.asarray(x, float), np.asarray(y, float); h = np.diff(x); d = np.diff(y) / h; m = np.zeros(len(x)); m[0], m[-1] = d[0], d[-1]
    for i in range(1, len(x) - 1): m[i] = 0 if d[i - 1] * d[i] <= 0 else 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
    q = np.clip(q, x[0], x[-1]); i = np.clip(np.searchsorted(x, q) - 1, 0, len(x) - 2); t = (q - x[i]) / h[i]
    return y[i] * (1 + 2 * t) * (1 - t) ** 2 + m[i] * h[i] * t * (1 - t) ** 2 + y[i + 1] * t * t * (3 - 2 * t) + m[i + 1] * h[i] * t * t * (t - 1)

class Person:
    """Space here: x as in the front view from the middle, f forward, y as in the picture (down)."""
    def __init__(s, name):
        s.name, s.d = name, PEOPLE[name]; s.im = cv2.imread(f'{HERE}/art/{name}.png'); s.h, s.w = s.im.shape[:2]; s.mf, s.ms, s.mb = s.d['middle']
        lab = cv2.cvtColor(s.im, cv2.COLOR_BGR2LAB).astype(np.float32); s.lab = lab; paper = np.median(lab[:4].reshape(-1, 3), 0)
        s.ink = cv2.erode((np.sqrt(((lab - paper) ** 2).sum(2)) > 13).astype(np.uint8), np.ones((3, 3), np.uint8)); s.ink[:, :] = cv2.morphologyEx(s.ink, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        s.bones(); s.meshes = []; s.tiles = []
        s.parts = []
        for n, r in s.d['rings'].items():
            sides = ('L' if r.get('side') == 'L' else 'R',) if r.get('twin') or r.get('side') else ('',)
            s.parts.append((n, r, sides[0]))
        s.seen()
        for n, r, side in s.parts: s.ring(n, r, side)
        for n, c in s.d['cards'].items(): s.card(n, c)
        if name == 'elf': s.arrow_and_string()
        s.sheet()
    # -- the skeleton: name: (parent, head, tail) as (x, f, y)
    def bones(s):
        d, sp, g = s.d, s.d['spine'], s.d['ground']; b = {'root': (None, (0, 0, g), (0, 0, g - 60)), 'hips': ('root', (0, 0, sp['hips']), (0, 0, sp['spine'])), 'spine': ('hips', (0, 0, sp['spine']), (0, 0, sp['chest'])), 'chest': ('spine', (0, 0, sp['chest']), (0, 0, sp['head'])), 'head': ('chest', (0, 0, sp['head']), (0, 0, sp['head'] - 110))}
        at = lambda p, k: ((p[0] - s.mf) * k, p[2] - s.ms, p[1])
        for side, k in (('R', 1), ('L', -1)):
            a = [at(p, k) for p in d['arm']]; l = [at(p, k) for p in d['leg']]
            b |= {'arm' + side: ('chest', a[0], a[1]), 'fore' + side: ('arm' + side, a[1], a[2]), 'hand' + side: ('fore' + side, a[2], a[3]), 'leg' + side: ('hips', l[0], l[1]), 'shin' + side: ('leg' + side, l[1], l[2]), 'foot' + side: ('shin' + side, l[2], l[3])}
        ws = 'L' if s.name in ('elf', 'vampire') else 'R'; g0 = b['hand' + ws][2]; b['weapon'] = ('hand' + ws, g0, (g0[0], g0[1], g0[2] + 200)); s.weapon_side = ws
        if s.name == 'human': e = b['foreL']; m = tuple((p + q) / 2 for p, q in zip(e[1], e[2])); b['shield'] = ('foreL', m, (m[0], m[1] + 60, m[2]))
        if s.name == 'elf': h = b['handR'][2]; b['arrow'] = ('handR', h, (h[0], h[1], h[2] + 200)); g0 = b['weapon'][1]; b['string'] = ('weapon', (g0[0], g0[1], g0[2] - 64), (g0[0], g0[1], g0[2] - 100))
        s.b = b
    # -- one ring part: points on a grid of angle and height
    def section(s, r, y, a): # a: angle from the front toward the right arm (which is -x)
        ys = [q[0] for q in r['rows']]; x0, x1, b0, b1 = (monotone(ys, [q[k] for q in r['rows']], y) for k in (1, 2, 3, 4))
        c, n, e = np.cos(a), -np.sin(a), 2 / r['n']
        return (x0 + x1) / 2 - s.mf + (x1 - x0) / 2 * np.sign(n) * np.abs(n) ** e, (b0 + b1) / 2 - s.ms + (b1 - b0) / 2 * np.sign(c) * np.abs(c) ** e
    def surface(s, r, side, nu, nv): # x, f, y on a (nv, nu) grid
        t = np.linspace(0, 1, nv)[:, None]; u = np.linspace(0, 1, nu)[None, :]; lo, hi = np.radians(r.get('open', (0, 0))); start = lo + (hi - lo) * t
        a = start + (2 * np.pi - 2 * start) * u; top, end = r['rows'][0][0], r['rows'][-1][0]
        if 'hem' in r: h = np.interp(np.abs((np.degrees(a) + 180) % 360 - 180), *zip(*r['hem']))
        else: h = end
        if 'open' not in r and 'hem' not in r: # closed: more rings where the ends round off
            t = .5 - .5 * np.cos(np.pi * t) * (.55 + .45 * np.abs(np.cos(np.pi * t))) if nv < 60 else t
        y = np.broadcast_to(top + (h - top) * t, (nv, nu)); x, f = s.section(r, y, np.broadcast_to(a, (nv, nu)))
        if side == 'L': x = -x
        return x, f, y, np.broadcast_to(a, (nv, nu))
    def size(s, r): q = r['rows']; g = np.mean([(p[2] - p[1] + p[4] - p[3]) / 2 for p in q]); return int(g * 3.0), int(q[-1][0] - q[0][0]) # paint points around and down
    def onto(s, view, x, f, y): return (x + s.mf if view == F else s.mb - x if view == B else f + s.ms), y
    # -- which part each point of the picture shows
    def seen(s):
        s.who = {v: np.full((s.h, s.w), -1, np.int16) for v in (F, S, B)}; far = {v: np.full((s.h, s.w), -1e9, np.float32) for v in (F, S, B)}
        for i, (n, r, side) in enumerate(s.parts):
            w, h = s.size(r); x, f, y, _ = s.surface(r, side, int(w * 1.4), int(h * 1.3))
            for v in (F, S, B):
                if v not in r.get('views', (F, S, B)) and n not in ('cape', 'torso'): continue
                for k in ((1, -1) if r.get('twin') and v != S else (-1,) if r.get('twin') and side == 'L' else (1,)): # the side view shows the right limbs
                    px, py = s.onto(v, x * k, f, y); z = f if v == F else -f if v == B else -x * k; px, py = px.astype(int).ravel(), py.astype(int).ravel(); z = z.ravel(); order = np.argsort(z)
                    px, py, z = px[order], py[order], z[order]; ok = (px >= 0) & (px < s.w) & (py >= 0) & (py < s.h); px, py, z = px[ok], py[ok], z[ok]
                    near = z >= far[v][py, px]; m = np.zeros((s.h, s.w), np.float32) - 1e9; m[py[near], px[near]] = z[near]; m = cv2.dilate(m, np.ones((3, 3))); win = m > far[v]; far[v][win] = m[win]; s.who[v][win] = i
        for v, polys in s.d['cover'].items():
            for p in polys: i, p = ([q[0] for q in s.parts].index(p[0]), p[1:]) if isinstance(p[0], str) else (-2, p); cv2.fillPoly(s.who[v], [np.array(p, np.int32)], i) # a named outline belongs to that part
    def picture(s, i, v, own=None): # this part as the view shows it; hidden places come from its mirror image, else from the nearest seen point
        n, r, side = s.parts[i]; m = ((s.who[v] == i) & (s.ink > 0)).astype(np.uint8); im = s.im; ok = m
        if r.get('cut') == 'red': red = ((s.lab[:, :, 1] > 143) | ((s.lab[:, :, 0] > 170) & (s.lab[:, :, 2] < 158))).astype(np.uint8); red = cv2.morphologyEx(cv2.morphologyEx(red, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)), cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)); ok = m & red
        ok = cv2.erode(ok, np.ones((5, 5), np.uint8)) if 'cut' not in r else ok
        if v != S:
            mid = s.mf if v == F else s.mb; M = np.float32([[-1, 0, 2 * mid], [0, 1, 0]]); im2 = cv2.warpAffine(im, M, (s.w, s.h)); ok2 = cv2.warpAffine(ok, M, (s.w, s.h), flags=cv2.INTER_NEAREST)
            im = np.where(ok[..., None] > 0, im, im2); full = ok | ok2
        else: full = ok
        if not full.any(): return None, None, None
        return fill(im, full), full, ok
    def ring(s, n, r, side):
        i = [p[0] for p in s.parts].index(n); W, H = s.size(r); x, f, y, a = s.surface(r, side, W, H); a = np.asarray(a); X = np.stack([x, f, -y], 2).astype(np.float32)
        du, dv = np.gradient(X, axis=1), np.gradient(X, axis=0); N = np.cross(du, dv); N /= np.linalg.norm(N, axis=2, keepdims=True) + 1e-6
        c = np.stack([np.broadcast_to(np.mean(x, 1, keepdims=True), x.shape), np.broadcast_to(np.mean(f, 1, keepdims=True), x.shape), -y], 2); N *= np.sign(((X - c) * N).sum(2).mean()) or 1
        out = np.zeros((H, W, 3), np.float32); tot = np.zeros((H, W, 1), np.float32); hole = np.zeros((H, W), np.float32)
        for v, w in ((F, N[..., 1]), (B, -N[..., 1]), (S, np.abs(N[..., 0]) * .9)):
            if v not in r.get('views', (F, S, B)): continue
            im, full, ok = s.picture(i, v)
            if im is None: continue
            px, py = s.onto(v, x, f, y); px, py = px.astype(np.float32), py.astype(np.float32); col = cv2.remap(im, px, py, cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE).astype(np.float32); sure = cv2.remap(full.astype(np.float32), px, py, cv2.INTER_LINEAR)
            # a face is one picture: the profile only shows from the side
            w = np.maximum(w, 0) ** (4 if n != 'head' else 26 if v == S else 1) * (.004 + .996 * sure ** 2) + 1e-7; out += col * w[..., None]; tot += w[..., None]; hole += sure * w
        out /= tot; tile = np.dstack([out, np.full((H, W), 255, np.float32)])
        if 'cut' in r: tile[..., 3] = np.where((hole / tot[..., 0] > .5) | (y < r['rows'][0][0] + 45), 255, 0)
        if 'cut' in r: # no loose scraps
            k, L, st, _ = cv2.connectedComponentsWithStats(cv2.morphologyEx((tile[..., 3] > 0).astype(np.uint8), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (9, 9)))); tile[..., 3] = np.where(np.isin(L, [q for q in range(1, k) if st[q, 1] == 0 and st[q, 4] > 3000]), 255, 0)
            solid = cv2.erode((tile[..., 3] > 0).astype(np.uint8), np.ones((3, 3), np.uint8)); tile[..., :3] = fill(np.clip(tile[..., :3], 0, 255).astype(np.uint8), solid)
        t = s.tile(tile)
        nu, nv = (r.get('mesh') or (28 if W > 360 else 20, max(6, min(26, int(H / 15))))); x, f, y, a = s.surface(r, side, nu + 1, nv + 1); s.lofted(n, r, side, x, f, y, a, nu, nv, t, W)
        if 'lining' in r:
            x0, y0, x1, y1 = r['lining']; sw = s.im[y0:y1, x0:x1].astype(np.float32); sw = cv2.resize(np.hstack([sw, sw[:, ::-1]] * 3), (300, 160)) * .85; t2 = s.tile(np.dstack([sw, np.full((160, 300), 255, np.float32)])); g = 5
            cx, cf = np.mean(x, 1, keepdims=True), np.mean(f, 1, keepdims=True); k = 1 - g / (np.hypot(x - cx, f - cf) + 1e-6); s.lofted(n, r, side, cx + (x - cx) * k, cf + (f - cf) * k, y, a, nu, nv, t2, W, inside=True)
    def lofted(s, n, r, side, x, f, y, a, nu, nv, tile, W, inside=False):
        P = np.stack([x, f, y], 2).reshape(-1, 3); uv = np.stack(np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1)), 2).reshape(-1, 2); T = []
        for j in range(nv):
            for i in range(nu): p = j * (nu + 1) + i; T += [(p, p + nu + 1, p + 1), (p + 1, p + nu + 1, p + nu + 2)]
        if 'open' not in r and 'hem' not in r and 'cut' not in r: # close the ends
            for j, flip in ((0, 0), (nv, 1)):
                m = len(P); row = np.arange(nu + 1) + j * (nu + 1); P = np.vstack([P, P[row].mean(0)]); uv = np.vstack([uv, [.5, float(j > 0)]]); T += [(m, row[i + 1], row[i]) if flip else (m, row[i], row[i + 1]) for i in range(nu)]
        closed = 'open' not in r; weld = [(j * (nu + 1), j * (nu + 1) + nu) for j in range(nv + 1)] if closed else []
        T = np.array(T); G = P[T]; c = G.mean(1); mid = np.array([np.mean(x), np.mean(f), 0]); nrm = np.cross(G[:, 1] - G[:, 0], G[:, 2] - G[:, 0]); s_ = ((c - mid) * nrm)[:, :2].sum() # which way the faces look
        if (s_ < 0) != inside: T = T[:, [0, 2, 1]]
        T = T.tolist()
        s.add(n, r, side, P, uv, T, tile, weld, a=np.degrees(a).ravel(), t=np.repeat(np.linspace(0, 1, nv + 1), nu + 1))
        if 'spikes' in r and not inside: s.spikes(r, tile)
    def spikes(s, r, tile):
        (cx, cy, cs), rad, high = r['spikes']; c = np.array([cx - s.mf, cs - s.ms, cy]); P, T, uv = [], [], []
        dirs = [Vector((math.cos(k * 1.0472) * math.cos(e), math.sin(k * 1.0472) * math.cos(e), math.sin(e))) for e, off in ((0, 0), (.85, .5), (-.75, .5)) for k in (np.arange(6) + off if e == 0 else np.arange(0, 6, 1.5) + off)] + [Vector((0, 0, 1))]
        for d in dirs:
            e = d.orthogonal().normalized(); g = d.cross(e); m = len(P); d, e, g = map(np.array, (d, e, g))
            for k in range(6): P.append(c + d * rad * .92 + (e * math.cos(k * 1.0472) + g * math.sin(k * 1.0472)) * 9); uv.append((.3, .84))
            P.append(c + d * (rad + high)); uv.append((.32, .8)); T += [(m + k, m + (k + 1) % 6, m + 6) for k in range(6)]
        s.add('spikes', r, 'R', np.array(P), np.array(uv), T, tile, [])
    # -- a flat thing from one view, rounded by how wide it is
    def card(s, n, c):
        v = c['view']; m = np.zeros((s.h, s.w), np.uint8); cv2.fillPoly(m, [np.array(c['line'], np.int32)], 1); m &= s.ink; ok = m.copy()
        if 'hide' in c: x0, y0, x1, y1 = c['hide']; ok[y0:y1, x0:x1] = 0; bar = [q for q in c['line'] if 1]; m2 = np.zeros_like(m); cv2.fillPoly(m2, [np.array(c['line'], np.int32)], 1); m[y0:y1, x0:x1] = m2[y0:y1, x0:x1]
        ok = cv2.erode(ok, np.ones((3, 3), np.uint8)); art = fill(s.im, ok); ys, xs = np.nonzero(m); x0, x1, y0, y1 = xs.min() - 4, xs.max() + 5, ys.min() - 4, ys.max() + 5
        cut = lambda im: s.tile(np.dstack([im[y0:y1, x0:x1].astype(np.float32), np.full((y1 - y0, x1 - x0), 255, np.float32)])); front = cut(art); back = front
        if c.get('both'): # the other side of it, from the back view, turned over
            flip = cv2.warpAffine(s.im, np.float32([[-1, 0, s.mb + s.mf], [0, 1, 0]]), (s.w, s.h)); ink = cv2.warpAffine(s.ink, np.float32([[-1, 0, s.mb + s.mf], [0, 1, 0]]), (s.w, s.h)); back = cut(fill(flip, cv2.erode(ink & m, np.ones((5, 5), np.uint8))))
        high = puff(m); cs, _ = cv2.findContours(cv2.GaussianBlur(m * 255, (0, 0), 1.2) // 128, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
        for shape in [Polygon(q[:, 0]).buffer(0).simplify(.8) for q in cs if cv2.contourArea(q) > 60]:
            for piece in (shape.geoms if hasattr(shape, 'geoms') else [shape]):
                pts, rim, tris = triangles(piece, 13 if max(x1 - x0, y1 - y0) > 120 else 7)
                for sgn, tile in ((1, front), (-1, back)):
                    P = []
                    for i, (px, py) in enumerate(pts):
                        z = c['depth'] + sgn * (1.0 if i < rim else max(1.2, high(px, py) * c['thick'])); mid = (x0 + x1) / 2; z -= c.get('bend', 0) * (px - mid) ** 2
                        P.append(s.place(c, v, px, py, z))
                    uv = [((px - x0) / (x1 - x0), (py - y0) / (y1 - y0)) for px, py in pts]
                    for side in (('R', 'L') if c.get('twin') else ('',)):
                        Q = np.array(P) * ([-1, 1, 1] if side == 'L' else 1); look = (np.array(s.place(c, v, 0, 0, 1)) - np.array(s.place(c, v, 0, 0, 0))) * sgn * ([-1, 1, 1] if side == 'L' else 1)
                        G = Q[np.array(tris)]; turn = (np.cross(G[:, 1] - G[:, 0], G[:, 2] - G[:, 0]) @ look).sum() < 0; s.add(n, c, side, Q, np.array(uv), [(p, q2, q1) for p, q1, q2 in tris] if turn else tris, tile, [], twin=False)
    def place(s, c, v, px, py, z):
        if 'hold' not in c: return (px - s.mf, z, py) if v == F else (s.mb - px, z * 1.0, py)
        gx, gy = c['grip']; u, w = px - gx, py - gy # right and down in the picture, from the grip
        if c['hold'] == 'claw': g = s.b['handR'][1]; return (g[0] - u, g[1] + z, g[2] - w)
        g = s.b['weapon'][1]
        if c['hold'] == 'down': return (g[0] + z, g[1] + u, g[2] + w)
        return (g[0] + z, g[1] - w, g[2] + u) # bow: lies forward while the arm hangs, stands up when the arm is raised
    def arrow_and_string(s):
        g = np.array(s.b['arrow'][1], float); sw = lambda x0, y0, x1, y1: s.tile(np.dstack([cv2.resize(s.im[y0:y1, x0:x1], (24, 24)).astype(np.float32), np.full((24, 24), 255, np.float32)])); wood, tip, vane = sw(724, 640, 731, 700), sw(722, 732, 734, 748), sw(700, 470, 712, 500)
        def tube(rows, tile, bone, g):
            P, T = [], []
            for w, rad in rows: P += [g + np.array([math.cos(k * 1.2566) * rad, math.sin(k * 1.2566) * rad, w]) for k in range(5)]
            for j in range(len(rows) - 1):
                for k in range(5): a, b_, c, d = j * 5 + k, j * 5 + (k + 1) % 5, j * 5 + 5 + k, j * 5 + 5 + (k + 1) % 5; T += [(a, b_, c), (b_, d, c)]
            s.add(bone, {'bones': [bone]}, '', np.array(P), np.full((len(P), 2), .5), T, tile, [])
        tube([(-110, 2.6), (175, 2.6)], wood, 'arrow', g); tube([(172, 9), (205, .2)], tip, 'arrow', g)
        for k in range(3):
            d = np.array([math.cos(k * 2.0944), math.sin(k * 2.0944), 0]); P = np.array([g + [0, 0, -40], g + d * 13 + [0, 0, -60], g + d * 13 + [0, 0, -112], g + [0, 0, -100]]); s.add('vane', {'bones': ['arrow']}, '', P, np.full((4, 2), .5), [(0, 1, 2), (0, 2, 3), (2, 1, 0), (3, 2, 0)], vane, [])
        g = np.array(s.b['weapon'][1], float); ends = [g + [0, 238, -64], g + [0, -360, -64]]; mid = g + [0, 0, -64]; P, T, W = [], [], []
        for q, bone in ((ends[0], 'weapon'), (mid, 'string'), (ends[1], 'weapon')):
            for k in range(4): P.append(q + np.array([math.cos(k * 1.5708), 0, math.sin(k * 1.5708)]) * 1.6); W.append({bone: 1.0})
        for j in range(2):
            for k in range(4): a, b_, c, d = j * 4 + k, j * 4 + (k + 1) % 4, j * 4 + 4 + k, j * 4 + 4 + (k + 1) % 4; T += [(a, b_, c), (b_, d, c), (c, b_, a), (c, d, b_)]
        s.add('string', {'bones': []}, '', np.array(P), np.full((len(P), 2), .5), T, vane, [], weights=W)
    # -- weights and storage
    def add(s, n, r, side, P, uv, T, tile, weld, a=None, t=None, weights=None, twin=None):
        W = weights or s.weigh(n, r, side, P, a, t); s.meshes.append((n, np.asarray(P, float), np.asarray(uv, float), T, tile, W, weld))
        if (r.get('twin') if twin is None else twin):
            other = {'R': 'L', 'L': 'R'}; W2 = [{(k[:-1] + other[k[-1]] if k[-1] in 'RL' else k): v for k, v in w.items()} for w in W]
            s.meshes.append((n + other[side], np.asarray(P, float) * [-1, 1, 1], np.asarray(uv, float), [(p, q2, q1) for p, q1, q2 in T], tile, W2, weld))
    def weigh(s, n, r, side, P, a, t):
        if 'cloth' in r:
            out = []; ks = r['cloth']; base = r.get('hang', 'hips')
            top = r['rows'][0][0]; bottom = r['rows'][-1][0]
            for (x, f, y), ang in zip(P, a):
                best = {}
                for k, (c, nm) in enumerate(ks): best[nm] = max(0, math.cos(math.radians(min(180, abs((ang - c + 180) % 360 - 180)) * .92))) ** 1.6 + 1e-3
                tot = sum(best.values()); d = (y - top) / (bottom - top); grip = float(smooth(.0, .28, d)); second = float(smooth(.35, .75, d)) if r['links'] > 1 else 0; w = {base: 1 - grip}
                for nm, v in best.items():
                    v = v / tot * grip; w[f'{n}{nm}1'] = v * (1 - second)
                    if second: w[f'{n}{nm}2'] = v * second
                out.append(top4(w))
            for c, nm in ks:
                y0, y1 = top + (bottom - top) * .06, bottom; ym = (y0 + y1) / 2; A = np.radians(np.array([c])); q = [tuple(float(k[0]) for k in s.section(r, np.array([yy]), A)) + (yy,) for yy in (y0, ym, y1)]
                if r['links'] > 1: s.b[f'{n}{nm}1'] = (base, q[0], q[1]); s.b[f'{n}{nm}2'] = (f'{n}{nm}1', q[1], q[2])
                else: s.b[f'{n}{nm}1'] = (base, q[0], q[2])
            return out
        full = [b if b in s.b or b == 'chest*' else b + side for b in r['bones']]
        if len(full) == 1: return [{full[0]: 1.0} for _ in P]
        out = []
        for p in P:
            w = {}
            for b in full:
                q = b.rstrip('*'); h, e = (np.array(k, float) for k in s.b[q][1:3]); h[1] += 0; d = e - h
                if b == 'chest*': dist = max(0.0, 52 - (abs(s.b['arm' + side][1][0]) - abs(p[0])) * 1.6) + 30 if s.name == 'ogre' else 1e6
                else: k = np.clip(((p - h) @ d) / (d @ d), 0, 1); v = p - (h + d * k); dist = np.linalg.norm(v * ([.35, .35, 1] if q in ('hips', 'spine', 'chest') else [1, .6 if q[:-1] != 'foot' else .5, 1]))
                if dist < 1e5: w[q] = 1 / (dist + 3) ** 5
            z = sum(w.values()); out.append(top4({k: v / z for k, v in w.items()}))
        return out
    def tile(s, im): s.tiles.append(im); return len(s.tiles) - 1
    def sheet(s):
        W = 1536; order = sorted(range(len(s.tiles)), key=lambda i: -s.tiles[i].shape[0]); x = y = row = 0; at = {}; G = 4
        for i in order:
            h, w = s.tiles[i].shape[:2]
            if x + w + 2 * G > W: x, y, row = 0, y + row, 0
            at[i] = (x + G, y + G); x += w + 2 * G; row = max(row, h + 2 * G)
        H = y + row; img = np.zeros((H, W, 4), np.uint8)
        for i, t in enumerate(s.tiles): h, w = t.shape[:2]; X, Y = at[i]; img[Y - G:Y + h + G, X - G:X + w + G] = cv2.copyMakeBorder(np.clip(t, 0, 255).astype(np.uint8), G, G, G, G, cv2.BORDER_REPLICATE)
        s.image = img; s.uvs = []
        for n, P, uv, T, tile, Wt, weld in s.meshes: h, w = s.tiles[tile].shape[:2]; X, Y = at[tile]; s.uvs.append(np.stack([(X + .5 + uv[:, 0] * (w - 1)) / W, 1 - (Y + .5 + uv[:, 1] * (h - 1)) / H], 1))

def top4(w): q = sorted(((v, k) for k, v in w.items() if v > .01), reverse=True)[:4]; z = sum(v for v, _ in q) or 1; return {k: v / z for v, k in q}
def fill(im, ok): # the nearest known colour, softened, wherever ok is 0
    _, lab = cv2.distanceTransformWithLabels(1 - ok, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL); ys, xs = np.nonzero(ok); table = np.zeros((lab.max() + 1, 3), np.uint8); table[lab[ys, xs]] = im[ys, xs]
    near = table[lab]; soft = cv2.GaussianBlur(near, (0, 0), 5); return np.where(ok[..., None] > 0, im, soft)
def puff(m): # the outer skin of all the balls that fit inside
    q = np.pad(m, 2); d = cv2.distanceTransform(q, cv2.DIST_L2, 5); top = (d >= cv2.dilate(d, np.ones((3, 3))) - .05) & (d > 1); out = np.zeros_like(d); H, W = d.shape
    for y, x in zip(*np.nonzero(top)):
        r = d[y, x]; k = int(r) + 1; y0, y1, x0, x1 = max(0, y - k), min(H, y + k + 1), max(0, x - k), min(W, x + k + 1); gy, gx = np.ogrid[y0 - y:y1 - y, x0 - x:x1 - x]; out[y0:y1, x0:x1] = np.maximum(out[y0:y1, x0:x1], np.sqrt(np.maximum(0, r * r - gx * gx - gy * gy)))
    out = cv2.GaussianBlur(out, (0, 0), max(1, float(d.max()) * .1)); return lambda x, y: float(out[min(H - 1, int(y) + 2), min(W - 1, int(x) + 2)])
def triangles(shape, step):
    q = list(shape.exterior.segmentize(step * 1.2).coords)[:-1]; n = len(q); pts = list(q); edges = [(i, (i + 1) % n) for i in range(n)]
    for inset in (2.5, 7):
        k = shape.buffer(-inset)
        for g in (k.geoms if hasattr(k, 'geoms') else [k]):
            if not g.is_empty: pts += list(g.exterior.simplify(.8).segmentize(step * 1.2).coords)[:-1]
    x0, y0, x1, y1 = shape.bounds; core = shape.buffer(-11); y = y0
    while y < y1:
        x = x0
        while x < x1:
            if core.contains(Point(x, y)): pts.append((x, y))
            x += step
        y += step
    v, _, tris, ov, _, _ = delaunay_2d_cdt([Vector(p) for p in pts], edges, [], 1, 1e-4); back = [min(o) if o else -1 for o in ov]; order = sorted(range(len(v)), key=lambda i: 0 if 0 <= back[i] < n else 1); new = {o: i for i, o in enumerate(order)}
    return [tuple(v[i]) for i in order], sum(1 for b in back if 0 <= b < n), [tuple(new[i] for i in t) for t in tris]
