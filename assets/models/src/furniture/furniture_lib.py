"""Shared by the furniture build scripts. Every piece of furniture is one mesh with one material, and all pieces use
the same material and the same three pictures, so the game has little to switch between when it draws a room.
The picture (2 m along, eight bands up) holds: stained wood, painted wood, woven rush, dark iron, cloth, glazed
(pottery, enamel, glass), tin, paper. Each band repeats
along its length only; a part takes a slice of its band, and its colour is painted into the mesh.
Points are written as in Godot (X, Y up, Z); pieces stand on the floor at the origin, front toward +Z."""
import sys, os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "house"))
from house_lib import *

FHERE = os.path.dirname(os.path.abspath(__file__))
FOUT = os.path.normpath(os.path.join(FHERE, "..", "..", "furniture"))
WOOD, PAINT, RUSH, IRON, CLOTH, GLAZE, TIN, PAPER = range(8)
BAND = 1 / 8                # a band's share of the picture's height
ALONG = 2.0                 # metres of a band's length in the picture
ACROSS = 0.24               # metres of a band's height; a wider part stretches over the whole band
EDGE = 0.006                # kept clear at a band's edges, so one band never shows in its neighbour


def atlas():
    rng = np.random.default_rng(81); w, h = 2048, 256
    def noise(cells_x, octaves):
        big = fbm(2048, cells_x, octaves, rng)
        return big[:h * 2:2, :]
    bands = []; heights = []; roughs = []
    # stained wood: long grain, a few darker streaks, pores
    grain = smear(fbm(2048, 300, 2, rng), 1, 500, 500)[:h, :]; figure = smear(fbm(2048, 20, 4, rng), 1, 300, 300)[:h, :]   # every step, or the streaks ripple
    wood = np.array([0.62, 0.50, 0.38])[None, None, :] * (0.52 + 0.62 * grain + 0.30 * figure)[..., None]
    bands.append(wood); heights.append(0.10 * grain); roughs.append(0.46 + 0.14 * grain)
    # painted wood: milk paint, brushed along, rubbed through to the wood in soft patches
    brush = smear(fbm(2048, 260, 2, rng), 1, 400, 400)[:h, :]
    rub = step(noise(14, 4), 0.77 - 0.3 * WEAR, 0.88 - 0.3 * WEAR)
    paint = np.array([0.80, 0.80, 0.78])[None, None, :] * (0.93 + 0.07 * brush)[..., None]
    paint = paint * (1 - rub[..., None]) + (wood * 0.8) * rub[..., None]
    bands.append(paint); heights.append(0.05 * brush - 0.12 * rub); roughs.append(0.50 + 0.25 * rub)
    # woven rush: twisted strands side by side, 16 up the band (a seat lays them in four triangles)
    y, x = np.mgrid[0:h, 0:w]; ry = y / h * 16; rx = x / w * 160
    strand = np.sin((ry % 1.0) * math.pi) ** 0.7                 # strands lie side by side along the band
    twist = 0.80 + 0.20 * np.sin(rx * 2.2 + np.floor(ry) * 1.7)
    rush = np.array([0.66, 0.56, 0.36])[None, None, :] * ((0.45 + 0.55 * strand) * twist * (0.9 + 0.2 * noise(40, 2)))[..., None]
    bands.append(rush); heights.append(0.9 * strand); roughs.append(0.75 + 0.0 * strand)
    # dark iron: forged, pitted, a little rust
    pit = noise(200, 3); rust = step(noise(18, 4), 0.62 - 0.3 * WEAR, 0.75 - 0.3 * WEAR)
    iron = np.array([0.10, 0.10, 0.11])[None, None, :] * (0.8 + 0.4 * pit)[..., None]
    iron = iron * (1 - 0.7 * rust[..., None]) + np.array([0.30, 0.15, 0.08])[None, None, :] * 0.7 * rust[..., None]
    bands.append(iron); heights.append(0.3 * pit); roughs.append(0.42 + 0.4 * rust)
    # cloth: a coarse plain weave, a little uneven
    wx, wy = np.sin(x / w * 2 * math.pi * 512), np.sin(y / h * 2 * math.pi * 64)
    weave = 0.5 + 0.25 * wx * np.sign(np.sin(y / h * math.pi * 64)) + 0.25 * wy * np.sign(np.sin(x / w * math.pi * 512))
    bands.append(np.array([0.78, 0.76, 0.72])[None, None, :] * ((0.72 + 0.28 * weave) * (0.88 + 0.24 * noise(24, 4)))[..., None])
    heights.append(0.35 * weave); roughs.append(np.full((h, w), 0.92))
    # glazed: smooth, with faint pooling and a few specks
    pool = noise(16, 3); speck = step(noise(500, 1), 0.86, 0.93)
    bands.append(np.array([0.80, 0.80, 0.79])[None, None, :] * ((0.90 + 0.16 * pool) * (1 - 0.35 * speck))[..., None])
    heights.append(0.03 * pool); roughs.append(0.20 + 0.10 * pool)
    # tin: grey, brushed round, dulled in patches
    brushed = smear(fbm(2048, 260, 2, rng), 1, 400, 400)[:h, :]; dull = noise(14, 4)
    bands.append(np.array([0.50, 0.51, 0.52])[None, None, :] * (0.72 + 0.22 * brushed + 0.22 * dull)[..., None])
    heights.append(0.04 * brushed); roughs.append(0.30 + 0.25 * dull)
    # paper and card: matt, slightly foxed
    fox = step(noise(30, 4), 0.60, 0.85); fibre = noise(300, 2)
    bands.append(np.array([0.78, 0.74, 0.66])[None, None, :] * ((0.92 + 0.12 * fibre) * (1 - 0.22 * fox))[..., None])
    heights.append(0.05 * fibre); roughs.append(np.full((h, w), 0.85))
    colour = np.concatenate([b for b in bands], axis=0)
    height = np.concatenate(heights, axis=0); rough = np.concatenate(roughs, axis=0)
    return (make_image("furniture_color", np.clip(colour, 0, 1)), make_image("furniture_orm", orm_from(rough), "Non-Color"),
            make_image("furniture_normal", normal_from(height, 1.5), "Non-Color"))


def furniture_material():
    return material("farm_furniture_vcol", *atlas())


class Piece(Part):
    """A piece of furniture, built part by part. Colours are tints painted into the mesh."""

    def __init__(self, seed):
        super().__init__(); self.rng = np.random.default_rng(seed)

    def place_uv(self, band, along, across, width, shift):
        """Where a point of a part lies in the picture: along its length, across its width (0 to width)."""
        span = BAND - 2 * EDGE
        take = min(1.0, width / ACROSS) * span
        return (along / ALONG + shift[0], band * BAND + EDGE + shift[1] * (span - take) + (across / max(width, 1e-6)) * take)

    def quad(self, pts, want, band, tint, length_axis, shift=None, smooth=False):
        """A four-sided face. length_axis: 0, 1 or 2, the Godot axis its grain runs along."""
        shift = shift if shift is not None else (self.rng.random(), self.rng.random())
        other = [i for i in range(3) if i != length_axis and abs(want[i]) < 0.5]
        cross = other[0] if other else [i for i in range(3) if i != length_axis][0]
        lo = min(p[cross] for p in pts); width = max(p[cross] for p in pts) - lo
        tints = tint if isinstance(tint, list) else [tint] * len(pts)
        return self.face(pts, want, [self.place_uv(band, p[length_axis], p[cross] - lo, width, shift) for p in pts], tints, smooth)

    def bar(self, a, b, wa, wb, band, tint, cap=True, feet=0.0):
        """A square bar from the middle of one end to the middle of the other, wa and wb wide (width, depth) at the ends.
        Its grain runs along it. feet: how much darker it gets toward end a (a leg's foot)."""
        a, b = Vector(a), Vector(b); axis = max(range(3), key=lambda i: abs(b[i] - a[i]))
        u, v = [i for i in range(3) if i != axis]
        shift = (self.rng.random(), self.rng.random())
        def ring(c, w):
            out = []
            for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = [c[0], c[1], c[2]]; p[u] += su * w[0] / 2; p[v] += sv * w[1] / 2; out.append(tuple(p))
            return out
        ra, rb = ring(a, wa), ring(b, wb)
        dark = tuple(c * (1 - feet) for c in tint)
        for i in range(4):
            j = (i + 1) % 4
            mid = [(ra[i][k] + ra[j][k]) / 2 - a[k] for k in range(3)]; mid[axis] = 0
            pts = [ra[i], ra[j], rb[j], rb[i]]
            other = u if abs(mid[u]) < abs(mid[v]) else v
            lo = min(p[other] for p in pts); width = max(max(p[other] for p in pts) - lo, 1e-6)
            self.face(pts, tuple(mid), [self.place_uv(band, p[axis], p[other] - lo, width, shift) for p in pts], [dark, dark, tint, tint])
        if cap:
            for r, c, other_end in ((rb, b, a), (ra, a, b)):
                want = tuple(c[k] - other_end[k] for k in range(3))
                self.face(r, want, [self.place_uv(band, p[u], p[v] - min(q[v] for q in r), max(wa[1], wb[1]), shift) for p in r], tint if r is rb else dark)

    def slab(self, lo, hi, band, tint, grain=None, skip=()):
        """A flat board or block from corner to corner; grain: the axis its grain runs along (its longest by default)."""
        lo, hi = [min(a, b) for a, b in zip(lo, hi)], [max(a, b) for a, b in zip(lo, hi)]
        size = [hi[i] - lo[i] for i in range(3)]
        grain = max(range(3), key=lambda i: size[i]) if grain is None else grain
        shift = (self.rng.random(), self.rng.random())
        for axis in range(3):
            for sign, name in ((-1, "xyz"[axis] + "-"), (1, "xyz"[axis] + "+")):
                if name in skip:
                    continue
                a, b = [i for i in range(3) if i != axis]
                fixed = hi[axis] if sign > 0 else lo[axis]; pts = []
                for ca, cb in ((lo[a], lo[b]), (hi[a], lo[b]), (hi[a], hi[b]), (lo[a], hi[b])):
                    p = [0.0, 0.0, 0.0]; p[axis] = fixed; p[a] = ca; p[b] = cb; pts.append(tuple(p))
                along = grain if grain != axis else a
                cross = b if along == a else a
                want = [0, 0, 0]; want[axis] = sign
                self.face(pts, tuple(want), [self.place_uv(band, p[along], p[cross] - lo[cross], size[cross], shift) for p in pts], tint)


    def lathe(self, at, profile, band, tints, seg=10, cap=True, squash=(1.0, 1.0), power=1.0, forward=False):
        """A turned shape (jar, pot, sack) standing at a point. profile: (radius, height) from the bottom up; tints: one
        colour, or one per profile point. power under 1 squares it off; squash: its width along X and Z.
        forward: it points toward +Z instead of up (a knob on a drawer)."""
        way = (lambda x, y, z: (x, -z, y)) if forward else (lambda x, y, z: (x, y, z))
        tints = tints if isinstance(tints, list) else [tints] * len(profile)
        shift = (self.rng.random(), 0.0); turn = self.rng.uniform(0, 2 * math.pi) if power == 1.0 else math.pi / seg
        bend = lambda v: math.copysign(abs(v) ** power, v)
        rings = []; long = max(1e-6, sum(math.dist(profile[i], profile[i + 1]) for i in range(len(profile) - 1)))
        for r, y in profile:
            ring = [way(bend(math.cos(turn + k * 2 * math.pi / seg)) * r * squash[0], y, bend(math.sin(turn + k * 2 * math.pi / seg)) * r * squash[1]) for k in range(seg)]
            rings.append([self.bm.verts.new(P(at[0] + q[0], at[1] + q[1], at[2] + q[2])) for q in ring])
        wide = max(r for r, _ in profile); run = 0.0
        for i in range(len(profile) - 1):
            (r0, y0), (r1, y1) = profile[i], profile[i + 1]; part = math.dist(profile[i], profile[i + 1])
            for k in range(seg):
                j = (k + 1) % seg; mid = turn + (k + 0.5) * 2 * math.pi / seg
                want = way(math.cos(mid) * (y1 - y0), r0 - r1, math.sin(mid) * (y1 - y0))
                u0, u1 = k / seg * 2 * math.pi * wide, (k + 1) / seg * 2 * math.pi * wide
                self.face([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], want,
                          [self.place_uv(band, u, v, long, shift) for u, v in ((u0, run), (u1, run), (u1, run + part), (u0, run + part))],
                          [tints[i], tints[i], tints[i + 1], tints[i + 1]], smooth=True)
            run += part
        if cap and profile[-1][0] > 1e-4:
            r = profile[-1][0]
            self.face(rings[-1], way(0, 1, 0), [self.place_uv(band, r + math.cos(k * 2 * math.pi / seg) * r, r + math.sin(k * 2 * math.pi / seg) * r, 2 * r, shift) for k in range(seg)], tints[-1])


STAIN = (0.34, 0.215, 0.14)         # the dark walnut all stained furniture has
shade = lambda col, k: tuple(v * k for v in col)


class Cabinet(Piece):
    """Boxes with drawers and doors. A front (drawer or door) is a piece of its own, its face at z = 0, so the game can move it."""

    def __init__(self, seed, band=WOOD, stain=STAIN):
        super().__init__(seed); self.band = band; self.stain = stain

    def tone(self, col=None, k=0.08):
        return shade(col or self.stain, self.rng.uniform(1 - k, 1 + k))

    def knob(self, x, y, z=0.0, r=0.017):
        self.lathe((x, y, z), [(r * 0.75, 0.0), (r * 0.45, r * 0.5), (r, r * 1.35), (r * 0.85, r * 1.9), (r * 0.3, r * 2.1)], WOOD, [shade(STAIN, k) for k in (0.5, 0.6, 1.0, 1.3, 1.3)], seg=10, forward=True)

    def raised(self, x0, y0, x1, y1, z, tint, grain, rim=0.035, lift=0.008):
        """A flat front with a panel standing proud in the middle, its edges bevelled."""
        a = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]; r2 = rim + 0.012
        b = [(x0 + rim, y0 + rim), (x1 - rim, y0 + rim), (x1 - rim, y1 - rim), (x0 + rim, y1 - rim)]
        d = [(x0 + r2, y0 + r2), (x1 - r2, y0 + r2), (x1 - r2, y1 - r2), (x0 + r2, y1 - r2)]
        for i in range(4):
            j = (i + 1) % 4; along = 0 if i % 2 == 0 else 1
            self.quad([(*a[i], z), (*a[j], z), (*b[j], z), (*b[i], z)], (0, 0, 1), self.band, tint, along)
            out = ((0, -1), (1, 0), (0, 1), (-1, 0))[i]
            self.quad([(*b[i], z), (*b[j], z), (*d[j], z + lift), (*d[i], z + lift)], (out[0], out[1], 0.6), self.band, [shade(tint, 0.45)] * 2 + [shade(tint, 1.15)] * 2, along)
        self.quad([(*q, z + lift) for q in d], (0, 0, 1), self.band, shade(tint, 1.06), grain)

    def drawer(self, w, h, deep, knobs=2, inner_h=None, inner_drop=0.025):
        """A drawer: its front w by h with the face at z = 0, the tray behind it."""
        t = self.tone(); x, y = w / 2, h / 2
        self.slab((-x, -y, -0.022), (x, y, 0.0), self.band, t, grain=0, skip=("z+",))
        self.raised(-x, -y, x, y, 0.0, t, 0, rim=min(0.035, h * 0.16))
        for k in range(knobs):
            self.knob(((k + 0.5) / knobs - 0.5) * w * 1.04, 0.0, 0.008)
        raw = (0.40, 0.33, 0.25); front, self.band = self.band, WOOD; ix = x - 0.025; lo, hi = -y + inner_drop, y - inner_drop; back = -0.022 - deep; b = 0.012
        self.slab((-ix, lo, back), (ix, lo + b, -0.022), self.band, shade(raw, 0.62), grain=2, skip=("z+",))
        for sx in (-1, 1):
            self.slab((sx * ix, lo, back), (sx * (ix - b), hi, -0.022), self.band, self.tone(raw), grain=2, skip=("z+",))
        self.slab((-ix + b, lo, back), (ix - b, hi, back + b), WOOD, self.tone(raw), grain=0, skip=("x-", "x+")); self.band = front

    def door(self, w, h, hinge_right=False):
        """A cupboard door, hinged at x = 0, reaching toward +X (or -X), its face at z = 0."""
        s = -1 if hinge_right else 1; t = self.tone(); x0, x1 = sorted((0.0, s * w)); y = h / 2
        self.slab((x0, -y, -0.022), (x1, y, 0.0), self.band, t, grain=1, skip=("z+",))
        self.raised(x0, -y, x1, y, 0.0, t, 1, rim=0.065)
        self.knob(s * (w - 0.034), 0.0, 0.0)
        for hy in (-y * 0.72, y * 0.72):                        # strap hinges of dark iron
            self.slab((s * 0.002, hy - 0.014, 0.0), (s * 0.055, hy + 0.014, 0.004), IRON, (1.0, 1.0, 1.0), grain=0, skip=("z-",))

    def side_panel(self, x, y0, y1, z0, z1, out, tint):
        """The outside of a cabinet's side: a frame with a sunk panel."""
        rim = 0.07; dip = 0.010; a = [(y0, z0), (y1, z0), (y1, z1), (y0, z1)]; b = [(y0 + rim, z0 + rim), (y1 - rim, z0 + rim), (y1 - rim, z1 - rim), (y0 + rim, z1 - rim)]
        for i in range(4):
            j = (i + 1) % 4; along = 1 if i % 2 == 0 else 2
            self.quad([(x, *a[i]), (x, *a[j]), (x, *b[j]), (x, *b[i])], (out, 0, 0), self.band, tint, along)
            inward = ((0, 1), (-1, 0), (0, -1), (1, 0))[i]
            self.quad([(x, *b[i]), (x, *b[j]), (x - out * dip, *b[j]), (x - out * dip, *b[i])], (0, *inward), self.band, shade(tint, 0.5), along)
        self.quad([(x - out * dip, *q) for q in b], (out, 0, 0), self.band, shade(tint, 0.9), 1)

    def case(self, hw, y0, y1, back, front, feet=0.12, top_over=0.0, thick=0.03):
        """A cabinet's box from -hw to hw: panelled sides, back, bottom, a moulded top, turned feet. Open in front."""
        t = self.tone(); th = thick; body = y1 - 0.034; inset = 0.014
        for s in (-1, 1):
            x = s * (hw - inset)
            self.side_panel(x, y0, body, back, front, s, t)
            inner = s * (hw - inset - th)
            self.quad([(inner, y0, back), (inner, body, back), (inner, body, front), (inner, y0, front)], (-s, 0, 0), self.band, shade(t, 0.35), 1)
            self.quad([(x, y0, front), (x, body, front), (inner, body, front), (inner, y0, front)], (0, 0, 1), self.band, t, 1)
        w = hw - inset
        self.slab((-w + th, y0, back + 0.001), (w - th, y0 + th, front - 0.001), self.band, shade(t, 0.8), grain=0, skip=("x-", "x+"))
        self.quad([(-w, y0, back), (w, y0, back), (w, body, back), (-w, body, back)], (0, 0, -1), self.band, shade(t, 0.6), 0)
        self.quad([(-w, y0, back + 0.015), (w, y0, back + 0.015), (w, body, back + 0.015), (-w, body, back + 0.015)], (0, 0, 1), self.band, shade(t, 0.35), 0)
        top = self.tone(k=0.05)
        self.slab((-hw + 0.007, y1 - 0.034, back), (hw - 0.007, y1 - 0.022, front + 0.006), self.band, shade(top, 0.7), grain=0)
        self.slab((-hw, y1 - 0.022, back), (hw, y1, front + 0.012), self.band, shade(top, 1.1), grain=0)
        self.slab((-w + 0.05, y0 - 0.045, front - 0.030), (w - 0.05, y0, front - 0.012), self.band, shade(t, 0.75), grain=0, skip=("y+",))
        for sx in (-1, 1):
            for z in (back + 0.055, front - 0.055):
                self.lathe((sx * (hw - 0.072), 0.0, z), [(0.024, 0.0), (0.036, 0.022), (0.043, 0.05), (0.030, feet * 0.72), (0.040, feet * 0.86), (0.040, feet + 0.002)], self.band, [shade(t, k) for k in (0.45, 0.7, 1.0, 0.7, 0.9, 0.7)], seg=10, cap=False)
        return t

    def boards(self, x0, x1, y0, y1, z, out, n, tint):
        """Upright boards side by side, every other one a little proud, facing +Z (out 1) or -Z (out -1)."""
        for i in range(n):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            self.slab((a, y0, z - out * 0.016), (b, y1, z - out * 0.004 * (i % 2)), self.band, shade(self.tone(k=0.12), tint), grain=1, skip=("y-", "y+", "z-" if out > 0 else "z+"))

    def carcass(self, hw, y0, y1, back, front, cx=0.0, panels=True, th=0.03):
        """A cupboard's box that fills its size to the edge, so it can stand against its neighbour. Open in front."""
        t = self.tone(); lo, hi = cx - hw, cx + hw
        for s, x in ((-1, lo), (1, hi)):
            if panels:
                self.side_panel(x, y0, y1, back, front, s, t)
            else:
                self.quad([(x, y0, back), (x, y1, back), (x, y1, front), (x, y0, front)], (s, 0, 0), self.band, t, 1)
            n = x - s * th
            self.quad([(n, y0, back), (n, y1, back), (n, y1, front), (n, y0, front)], (-s, 0, 0), self.band, shade(t, 0.35), 1)
            self.quad([(x, y0, front), (x, y1, front), (n, y1, front), (n, y0, front)], (0, 0, 1), self.band, t, 1)
        for y, k in ((y0, 0.7), (y1 - th, 0.9)):
            self.slab((lo + th, y, back + 0.001), (hi - th, y + th, front - 0.001), self.band, shade(t, k), grain=0, skip=("x-", "x+"))
        self.quad([(lo, y0, back), (hi, y0, back), (hi, y1, back), (lo, y1, back)], (0, 0, -1), self.band, shade(t, 0.6), 0)
        self.quad([(lo, y0, back + 0.02), (hi, y0, back + 0.02), (hi, y1, back + 0.02), (lo, y1, back + 0.02)], (0, 0, 1), self.band, shade(t, 0.35), 0)
        return t


def save_blend(name):
    bpy.ops.file.pack_all(); bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(FHERE, name + ".blend"))


def finish(piece, name, mat, review_only=False, keep_blend=True, mesh_name=None, parts=()):
    """Names the mesh, saves <name>.blend here and writes assets/models/furniture/<name>.glb without its pictures:
    the game gives every piece the one shared material (see scripts/tools/model_post_import.gd).
    parts: ready objects that go in the same file as meshes of their own."""
    o = piece.done(mesh_name or name, mat, auto_smooth=40)
    print("PART", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris")
    if keep_blend:
        save_blend(name)
    if ROTTEN or review_only:
        return o
    os.makedirs(FOUT, exist_ok=True)
    for x in bpy.data.objects:
        x.select_set(x is o or x in parts)
    bpy.context.view_layer.objects.active = o
    path = os.path.join(FOUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_apply=True, export_yup=True, export_image_format="NONE")
    print("EXPORTED", name, os.path.getsize(path) // 1024, "KB")
    return o
