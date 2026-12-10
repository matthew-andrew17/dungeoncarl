#!/usr/bin/env python3
"""Open outdoor set mockups: no room walls, ground to every edge of the screen, long sightlines.

The Grounds (Gravemark S2, floors 1-2: the Hollowmere estate at night, her little knot maze and empty grave
in the middle of it) and the three campaign sets from docs/CAMPAIGN.md section 4: Wychwood (woods at dusk),
Lowfield (fields and farms, late afternoon) and Ashgate (the county town's market square and canal, at night).
The rule for every map here: it is a place you could walk out of in any direction. Edges are tree lines, water
and buildings far away, never a ring of walls. Imported by season_content_visuals.py.
"""
from __future__ import annotations

import math
import os
import random
import sys

from PIL import ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import concept_biomes as cb  # noqa: E402
import concept_season2_enemies as ce  # noqa: E402
import season_sets as ss  # noqa: E402
import fantasy_bestiary as fb  # noqa: E402
from make_slice import WALL_H, h32, hexc, mix  # noqa: E402

Spr, diamond, block, iso, hx, disc = cb.Spr, cb.diamond, cb.block, cb.iso, cb.hx, cb.disc
PART_H = ss.PART_H
WARM = (1.0, 0.72, 0.42)
N, C = 48, 24  # the grid is big enough that the ground runs off every edge of the 640x360 view


def at(dx, dy):
    return (C + dx, C + dy)


def grid(fn):
    """Rows from fn(dx, dy) -> terrain char, in cells relative to the centre of the view."""
    return ["".join(fn(x - C, y - C) for x in range(N)) for y in range(N)]


def seg_dist(px, py, a, b):
    ax, ay = a
    bx, by = b
    vx, vy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy or 1)))
    return math.hypot(px - ax - vx * t, py - ay - vy * t)


def path_dist(px, py, pts):
    return min(seg_dist(px, py, pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def wobble(x, y, salt, amp=0.35):
    return amp * math.sin(x * 1.7 + salt) * math.cos(y * 1.3 - salt * 0.7)


def light(dx, dy, r, col, inten):
    return iso(C + dx, C + dy, 0, 0) + (r, col, inten)


def place(lst, dx, dy, spr):
    lst.append((at(dx, dy), spr))


def contestant(row=0, col=0, flip=False):
    return ss.contestant(row, col, flip)


# --- Shared outdoor sprites ------------------------------------------------------------------------

def tree(seed, leaf, leaf_hi, leaf_lo, bark, bark_lo, size=1.0, birch=False):
    """A broad tree, feet at the anchor; canopy lit from the upper left."""
    w, h = int(72 * size) + 8, int(96 * size) + 8
    s = Spr(w, h, w // 2, h - 6)
    s.shadow = (int(20 * size), 70)
    rnd = random.Random(seed)
    ax, ay = s.ax, s.ay
    tw = 2 if birch else max(3, int(4 * size))
    th = int((40 if birch else 34) * size)
    s.rect(ax - tw, ay - th, ax + tw - 1, ay, bark)
    s.rect(ax + tw // 2, ay - th, ax + tw - 1, ay, bark_lo)
    if birch:
        for y in range(ay - th, ay, 5):
            s.rect(ax - tw, y, ax, y, hexc("2a2a26"))
    else:
        s.poly([(ax - tw - 3, ay), (ax - tw, ay - 6), (ax - tw, ay)], bark)
        s.poly([(ax + tw + 2, ay), (ax + tw - 1, ay - 5), (ax + tw - 1, ay)], bark_lo)
    cx, cy = ax, ay - th - int(18 * size)
    r = (16 if birch else 26) * size
    blobs = [(cx + rnd.uniform(-r * 0.7, r * 0.7), cy + rnd.uniform(-r * 0.5, r * 0.45), r * rnd.uniform(0.45, 0.7))
             for _ in range(9)]
    for bx, by, br in blobs:  # shade first, then the lit side on top
        s.ell(bx - br, by - br * 0.85, bx + br, by + br * 0.85, leaf_lo)
    for bx, by, br in blobs:
        s.ell(bx - br * 0.85, by - br * 0.8, bx + br * 0.7, by + br * 0.55, leaf)
    for bx, by, br in blobs[:5]:
        s.ell(bx - br * 0.7, by - br * 0.75, bx + br * 0.05, by - br * 0.05, leaf_hi)
    for _ in range(int(40 * size)):
        x, y = cx + rnd.uniform(-r, r), cy + rnd.uniform(-r * 0.8, r * 0.6)
        if s.img.getpixel((int(x), int(y)))[3]:
            s.dot(int(x), int(y), leaf_hi if rnd.random() < 0.4 else leaf_lo)
    return s.done()


def tuft(seed, col, col_hi, tall=6, n=5):
    """Long grass or crop: soft cover. Small, unoutlined, so it reads as texture."""
    s = Spr(14, tall + 6, 7, tall + 3)
    s.shadow = (3, 30)
    rnd = random.Random(seed)
    for i in range(n):
        x = 2 + rnd.randint(0, 9)
        hgt = tall - rnd.randint(0, tall // 2)
        lean = rnd.choice((-1, 0, 1))
        s.line([(x, s.ay), (x + lean, s.ay - hgt)], col_hi if i % 2 else col)
    return s.done(outline=False)


def rock(seed, top, side, side_lo, size=1.0):
    s = Spr(28, 24, 14, 18)
    s.box(5 * size, 4 * size, 4 * size, top, side, side_lo)
    s.box(3 * size, 2.5 * size, 7 * size, top, side, side_lo, ox=-1, oy=-1)
    return s.done()


def lamp_post(col_iron, col_glass, col_hi, tall=34, rng=80, inten=0.9):
    s = Spr(16, tall + 8, 8, tall + 4)
    s.shadow = (4, 60)
    s.rect(7, 10, 8, s.ay, col_iron)
    s.rect(5, s.ay - 1, 10, s.ay, col_iron)
    s.rect(4, 3, 11, 10, col_iron)
    s.rect(5, 4, 10, 9, col_glass, glow=True)
    s.rect(6, 5, 9, 7, col_hi, glow=True)
    s.lights.append((0, -tall + 6, rng, WARM, inten))
    return s.done()


def fence(col, col_lo, along_x=True):
    """One fence panel: two posts and two rails, running along +x or +y of the grid."""
    s = Spr(36, 30, 18, 22)
    s.shadow = (6, 40)
    a = cb.P(s.ax, s.ay, -8, 0) if along_x else cb.P(s.ax, s.ay, 0, -8)
    b = cb.P(s.ax, s.ay, 8, 0) if along_x else cb.P(s.ax, s.ay, 0, 8)
    for (x, y) in (a, b):
        s.rect(x - 1, y - 12, x, y, col_lo)
    for dz in (5, 10):
        s.line([(a[0], a[1] - dz), (b[0], b[1] - dz)], col, 2)
    return s.done()


def corpse_marker():
    """The campaign's corpse run: your own body where you died, with its gear and a beacon."""
    s = Spr(32, 48, 16, 45)
    body = cb.sheet_frame("contestant", 6, 3)
    s.img.alpha_composite(body, (0, 16))
    for y in range(4, 34):
        a = int(180 * (1 - y / 34))
        for x in (15, 16):
            s.em.putpixel((x, y), (255, 214, 120, a))
            s.img.putpixel((x, y), (255, 230, 170, a))
    s.lights.append((0, -10, 46, (1.0, 0.8, 0.45), 0.6))
    return s


def chyron_place(frame, place, line, accent=(255, 179, 71)):
    """The campaign has no show and no host: a plain location card, and the System AI does the talking."""
    d = ImageDraw.Draw(frame, "RGBA")
    x0, y0, x1, y1 = 700, 900, 1580, 1030
    d.rectangle((x0, y0, x1, y1), fill=(16, 14, 12, 225))
    d.rectangle((x0, y0, x0 + 8, y1), fill=accent)
    fs, fl = cb.font("georgiab.ttf", 30), cb.font("georgia.ttf", 26)
    d.text((x0 + 30, y0 + 16), place, font=fs, fill=accent)
    for i, ln in enumerate(cb.wrap(d, line, fl, x1 - x0 - 60)[:2]):
        d.text((x0 + 30, y0 + 58 + 32 * i), ln, font=fl, fill=(236, 228, 214))


def base(b, **kw):
    d = ss.base(b, **kw)
    d.setdefault("letterbox", False)
    return d


# ==================================================================================================
# The Grounds (Gravemark S2, floors 1-2): the Hollowmere estate at night. Lawns, the lake, the woods'
# edge, the ruined chapel, the house lit up far off; her knot maze and empty grave in the middle.
# ==================================================================================================

GR = hx({"grass": "2f4a3a", "grass_hi": "3c5c46", "grass_lo": "263d30", "clover": "4a6a4e", "gravel": "6a6a66",
         "gravel_hi": "84847c", "gravel_lo": "54544e", "water": "1a2a3a", "water_hi": "4a6a8a", "lily": "3a6a3a",
         "stone": "7a7a72", "stone_hi": "9a9a8e", "stone_lo": "585852", "moss": "4a5a3a", "yew": "2a5628",
         "yew_hi": "3c7a3a", "yew_lo": "1e4220", "window": "ffd68a", "window_hi": "fff2c8", "earth": "4a3a2c",
         "leaf": "2a4a34", "leaf_hi": "3e6a4a", "leaf_lo": "1c3226", "bark": "3a3028", "bark_lo": "2a221c",
         "iron": "26262a", "lantern": "ffbf5a", "lantern_hi": "fff0b0"})


def gr_floor(v):
    def fn(x, y, u, w):
        n = h32(x, y, 61 + v) % 9
        c = GR["grass"] if n > 2 else (GR["grass_lo"] if n else GR["grass_hi"])
        if v == 1 and n == 3:
            c = GR["clover"]
        if v == 2 and h32(x, y, 3) % 11 == 0:
            c = hexc("8a8aa0")  # a pale night flower
        return c
    return diamond(fn)


def gr_pit():
    def fn(x, y, u, w):
        c = GR["water"]
        if abs(math.sin(u * 7 + w * 4)) < 0.07:
            c = GR["water_hi"]
        if ((u - 0.6) ** 2 + (w - 0.3) ** 2) < 0.01:
            c = GR["lily"]
        return c
    return diamond(fn)


def gr_cap(x, y):
    return GR["stone_hi"] if h32(x // 3, y // 2, 5) % 5 == 0 else (GR["moss"] if h32(x, y, 2) % 4 == 0 else GR["stone"])


def gr_face(variant, height):
    def face(u, vy, left):
        n = h32(int(u // 4), int(vy // 3), 11) % 6
        c = GR["stone"] if n > 1 else GR["stone_lo"]
        if int(vy) % 6 == 0 or (int(u) + (int(vy) // 6) * 3) % 8 == 0:
            c = GR["stone_lo"]
        if vy < 6 and h32(int(u), int(vy), 4) % 3 == 0:
            c = GR["moss"]
        if variant == "window" and 5 <= u <= 10 and 12 <= vy <= 26:
            return GR["window_hi"] if 7 <= u <= 8 and vy < 20 else GR["window"]
        if variant == "arch" and 4 <= u <= 11 and vy >= 14 - max(0, 3 - abs(u - 7.5)):
            return hexc("101418")
        return c
    return face


def gr_hedge_face(u, vy, left):
    n = h32(int(u), int(vy), 23) % 7
    c = GR["yew"] if n > 2 else (GR["yew_lo"] if n else GR["yew_hi"])
    return GR["yew_lo"] if vy > PART_H - 2.5 else c


def gr_hedge_cap(x, y):
    n = h32(x // 2, y // 2, 17) % 6
    return GR["yew_hi"] if n == 0 else (GR["yew_lo"] if n == 1 else GR["yew"])


def gr_headstone():
    return ss.hm_headstone()


def gr_open_grave():
    s = Spr(40, 28, 20, 18)
    s.shadow = (0, 0)
    pts = [cb.P(s.ax, s.ay, ix, iy) for ix, iy in ((-7, -3), (7, -3), (7, 3), (-7, 3))]
    s.poly(pts, GR["earth"])
    pts = [cb.P(s.ax, s.ay, ix, iy) for ix, iy in ((-5, -2), (5, -2), (5, 2), (-5, 2))]
    s.poly(pts, hexc("0c0a08"))
    s.box(3, 6, 4, mix(GR["earth"], (255, 255, 255), 0.1), GR["earth"], mix(GR["earth"], (0, 0, 0), 0.3), ox=10, oy=0)
    return s.done(outline=False)


def gr_bench():
    s = Spr(32, 26, 16, 20)
    s.box(7, 2, 3, GR["stone_hi"], GR["stone"], GR["stone_lo"], z0=3)
    for ix in (-5, 5):
        s.box(1, 2, 3, GR["stone"], GR["stone_lo"], GR["stone_lo"], ox=ix)
    return s.done()


def gr_statue():
    s = Spr(28, 52, 14, 47)
    s.box(5, 5, 8, GR["stone"], GR["stone_lo"], mix(GR["stone_lo"], (0, 0, 0), 0.2))
    s.ell(9, 16, 19, 38, GR["stone"])
    s.rect(15, 18, 19, 38, GR["stone_lo"])
    disc(s.img, 14, 12, 4, GR["stone_hi"])
    s.rect(4, 20, 9, 22, GR["stone"])  # an arm raised over the lawn
    s.rect(3, 13, 5, 21, GR["stone"])
    return s.done()


def gr_reeds(seed):
    return tuft(seed, hexc("4a5a3a"), hexc("6a7a4a"), 9, 6)


def biome_grounds():
    t = ss.tiles_of(gr_floor, gr_pit, gr_face, gr_cap, ("plain", "window", "arch", "plain"),
                    gr_hedge_face, gr_hedge_cap)
    lake = lambda dx, dy: ((dx + 9.5) / 4.6) ** 2 + ((dy + 4.0) / 3.2) ** 2 + wobble(dx, dy, 3) * 0.3 < 1
    knot = {(dx, dy) for dx in range(-2, 3) for dy in range(-2, 3) if max(abs(dx), abs(dy)) == 2} - {(0, 2), (2, 0)}
    house = {(dx, -14) for dx in range(-8, 6)} | {(-9, dy) for dy in range(-14, -10)}
    chapel = {(8, -7), (9, -7), (11, -7), (8, -6), (8, -4), (12, -5), (12, -7)}

    def cell(dx, dy):
        if (dx, dy) in house or (dx, dy) in chapel:
            return "#"
        if (dx + 1, dy + 1) in knot:
            return "P"
        if lake(dx, dy):
            return "~"
        return "."
    rows = grid(cell)
    drive = [(-14, 14), (-6, 7), (-1, 3), (1, -1), (0, -8), (-1, -13)]

    def gravel(gx, gy):
        dx, dy = gx - C, gy - C
        d = path_dist(dx, dy, drive) + wobble(dx, dy, 1, 0.12)
        if d < 0.95:
            n = h32(int(gx * 6), int(gy * 6), 9) % 7
            return GR["gravel"] if n > 2 else (GR["gravel_lo"] if n else GR["gravel_hi"])
        if d < 1.1:
            return GR["grass_lo"]
        return None

    props, actors = [], []
    leaf = (GR["leaf"], GR["leaf_hi"], GR["leaf_lo"], GR["bark"], GR["bark_lo"])
    rnd = random.Random(11)
    for i in range(70):  # the woods' edge: a band of trees beyond the lake and down the right side
        a = rnd.uniform(0, math.tau)
        dx, dy = rnd.uniform(-22, 2), rnd.uniform(-22, -8)
        if i % 3 == 0:
            dx, dy = rnd.uniform(10, 22), rnd.uniform(-14, 12)
        if (round(dx), round(dy)) in house or lake(dx, dy) or path_dist(dx, dy, drive) < 2:
            continue
        place(props, dx, dy, tree(i, *leaf, size=rnd.uniform(0.85, 1.25)))
    for dx, dy, sz in ((-5, 9, 1.1), (6, 6, 0.9), (-11, 3, 1.0), (4, 11, 1.2)):  # lone oaks on the lawn
        place(props, dx, dy, tree(dx * 7 + dy, *leaf, size=sz))
    for k in range(26):
        a = k / 26 * math.tau
        place(props, -9.5 + math.cos(a) * 4.9, -4 + math.sin(a) * 3.5, gr_reeds(k))
    place(props, 1, 1, ss.hm_headstone())
    place(props, 0.2, 0.2, gr_open_grave())
    for dx, dy in ((-6.2, 8.2), (-2.6, 5.4), (2.2, 0.2), (1.6, -5.0), (0.2, -10.4), (-3.4, 2.8)):
        place(props, dx, dy, lamp_post(GR["iron"], GR["lantern"], GR["lantern_hi"]))
    place(props, 5.4, -1.6, ss.hm_fountain())
    place(props, -4.6, -0.6, gr_statue())
    place(props, 3.6, 3.6, gr_bench())
    place(props, 10, -5.6, gr_headstone())
    place(props, 10.6, -4.2, gr_headstone())
    for k in range(4):
        place(props, -7 + k * 0.9, 12 + k * 0.4, ss.hm_topiary())

    actors = [((C + 1.6, C + 4.4), contestant(7, 0)), ((C + 4.2, C + 6.2), ce.topiary_hound(True)),
              ((C - 1.6, C + 6.8), ce.topiary_hound()), ((C - 6.2, C + 4.6), ce.scarecrow()),
              ((C + 4.4, C - 3.4), ce.groundskeeper()), ((C + 7.2, C + 1.6), fb.lake_toad(True))]
    lights = [light(-1, -14, 90, (1.0, 0.8, 0.5), 0.5), light(4, -14, 90, (1.0, 0.8, 0.5), 0.5),
              light(-9.5, -4, 120, (0.4, 0.55, 0.9), 0.35)]
    return base(dict(
        id="grounds", name="THE GROUNDS", tiles=t, rows=rows, props=props, actors=actors, decals=[gravel],
        lights=lights, wall_var={(C - 2, C - 14): 1, (C + 1, C - 14): 1, (C + 4, C - 14): 1, (C - 9, C - 12): 1,
                                 (C + 9, C - 7): 2, (C + 8, C - 6): 2},
        ambient=(0.40, 0.46, 0.60), void=(6, 9, 12), particles="moths", overlay=0.4, vignette=0.6,
        accent=(158, 140, 255), telegraph=(C + 4.2, C + 6.2), player_light=(0, 0, 70, (0.55, 0.6, 0.7), 0.4),
        actor_floor=0.55,
        chyron=lambda f: cb.chyron_prestige(f, "Auteur Viktor Gravemark",
                                            "Night on the estate. The gates locked behind us. The house is lit, a long walk off. Walk softly."),
        system="The Grounds. Forty acres of lawn, one lake, one grave. Only one of those is empty.",
        title="THE GROUNDS - FLOOR 2/6", sub="ENEMIES 26   STRIKE 6:30"))


# ==================================================================================================
# Wychwood (campaign Act 1): old woods at dusk. Oaks and birches, a stream with a plank bridge, a clearing
# with mossy standing stones, fallen logs; Board hounds and poachers looking for Dr. Vask. Your corpse.
# ==================================================================================================

WY = hx({"moss": "3e5a2e", "moss_hi": "50703a", "moss_lo": "334a26", "litter": "6a5030", "litter_hi": "8a6a3a",
         "fern": "4a7a34", "fern_hi": "6a9a44", "water": "24404a", "water_hi": "6a9aa8", "stone": "6a6e66",
         "stone_hi": "8a8e80", "stone_lo": "4c5048", "lichen": "8a9a5a", "log": "5a4430", "log_hi": "7a5c3c",
         "log_lo": "3e2e20", "plank": "7a6040", "plank_lo": "5a4630", "leaf": "3a6a2c", "leaf_hi": "5a8a3a",
         "leaf_lo": "264a20", "gold": "b89a3a", "gold_hi": "d8ba5a", "bark": "4a3a2c", "bark_lo": "34281e",
         "birch": "d8d4c4", "birch_lo": "a8a494"})


def wy_floor(v):
    def fn(x, y, u, w):
        n = h32(x, y, 71 + v) % 9
        c = WY["moss"] if n > 2 else (WY["moss_lo"] if n else WY["moss_hi"])
        if v >= 1 and h32(x, y, 13 + v) % 6 == 0:
            c = WY["litter"] if v == 1 else WY["litter_hi"]
        return c
    return diamond(fn)


def wy_pit():
    def fn(x, y, u, w):
        c = WY["water"]
        if abs(math.sin(u * 10 - w * 6)) < 0.09:
            c = WY["water_hi"]
        return c
    return diamond(fn)


def wy_cap(x, y):
    return WY["lichen"] if h32(x // 2, y // 2, 8) % 4 == 0 else (WY["moss_hi"] if h32(x, y, 3) % 3 == 0 else WY["stone_hi"])


def wy_face(variant, height):
    def face(u, vy, left):
        n = h32(int(u // 3), int(vy // 4), 19) % 5
        c = WY["stone"] if n > 1 else WY["stone_lo"]
        if vy < 8 and h32(int(u), int(vy), 7) % 3 == 0:
            c = WY["moss"]
        if variant == "carved" and 6 <= u <= 9 and 14 <= vy <= 24 and (int(u) + int(vy)) % 3 == 0:
            return WY["stone_lo"]
        return c
    return face


def wy_log_face(u, vy, left):
    if vy < 2:
        return WY["log_hi"]
    return WY["log"] if (int(u) + int(vy) * 2) % 5 else WY["log_lo"]


def wy_log_cap(x, y):
    return WY["moss_hi"] if h32(x, y, 4) % 3 == 0 else WY["log_hi"]


def wasp_nest(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(14, 2, 17, 28, WY["log_lo"])
    s.rect(9, 26, 22, 28, WY["log"])
    s.ell(8, 6, 24, 22, hexc("b8ae94"))
    for y in range(8, 21, 3):
        s.rect(9, y, 23, y, hexc("8a826c"))
    s.ell(14, 17, 18, 20, hexc("1a1814"))
    for (x, y) in ((6, 10), (25, 8), (27, 15), (4, 18)) if windup else ((10, 4), (23, 5)):
        s.dot(x, y, hexc("ffd34d"))
        s.dot(x + 1, y, hexc("1a1814"))
    return s.done(rim=hexc("ffd34d"))


def board_hound(windup=False):
    s = Spr(32, 32, 16, 29)
    g, gl, gd = hexc("6a6a70"), hexc("8a8a90"), hexc("46464c")
    ry = -3 if windup else 0
    s.ell(6, 14 + ry, 24, 23 + ry, g)
    s.ell(8, 14 + ry, 18, 17 + ry, gl)
    disc(s.img, 24, 12 + ry, 4.5, g)
    s.rect(26, 13 + ry, 31, 16 + ry, gd)
    s.rect(29, 15 + ry, 30, 16 + ry, hexc("f2f2ee"))
    s.rect(21, 15 + ry, 23, 21 + ry, hexc("c83a2a"))  # Board-red collar and tag
    s.dot(22, 21 + ry, hexc("ffd34d"))
    s.dot(24, 11 + ry, hexc("ff6a3a"), True)
    for x in (8, 12, 18, 22):
        s.rect(x, 22, x + 1, 28, gd)
    s.rect(2, 12 + ry, 6, 14 + ry, g)
    return s.done(rim=hexc("ff8a6a"))


def poacher(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("4a5a30"), hexc("364420"), hexc("4a3e30"), hexc("3a3024"), hexc("241e18"))
    ce._head(s, sk)
    s.poly([(10, 8), (16, -1), (22, 8), (21, 4), (11, 4)], hexc("364420"))  # hood
    s.rect(10, 12, 21, 13, hexc("7a5a3a"))
    if windup:
        s.line([(19, 10), (30, 10)], hexc("5a4430"), 2)
        s.line([(28, 5), (28, 15)], hexc("8a8a90"), 1)
        s.line([(22, 10), (31, 10)], hexc("e8e0cc"))
    else:
        ce._arm(s, False, hexc("4a5a30"), lambda: (s.line([(22, 18), (29, 14)], hexc("5a4430"), 2),
                                                    s.line([(26, 12), (29, 18)], hexc("8a8a90"))))
    return s.done(rim=hexc("b8d06a"))


def huntsman(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("9a2a22"), hexc("701c16"), hexc("e8e0cc"), hexc("c8c0ac"), hexc("1a1814"))
    ce._head(s, sk)
    s.rect(10, 1, 22, 3, hexc("1a1814"))
    s.rect(12, -1, 20, 1, hexc("1a1814"))
    s.ell(5, 14, 11, 19, hexc("d8b04a"))  # hunting horn
    ce._arm(s, windup, hexc("9a2a22"), lambda: s.rect(25, 10, 26, 24, hexc("5a4430")),
            lambda: (s.rect(23, 0, 24, 10, hexc("5a4430")), s.rect(22, 0, 25, 1, hexc("c8c8c0"))))
    return s.done(rim=hexc("ffb35a"))


def warden_ashby(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("2e3a2e"), hexc("202a20"), hexc("2a2a2e"), hexc("1e1e22"), hexc("141416"))
    s.rect(8, 16, 23, 27, hexc("2e3a2e"))  # long greatcoat
    s.rect(19, 16, 23, 27, hexc("202a20"))
    ce._head(s, sk)
    s.rect(9, 2, 23, 3, hexc("1a1a1e"))
    s.rect(11, -1, 21, 2, hexc("1a1a1e"))
    s.dot(13, 14, hexc("d8b04a"))
    s.rect(12, 9, 20, 10, hexc("8a7a6a"))
    ce._arm(s, windup, hexc("2e3a2e"), lambda: (s.rect(24, 12, 30, 13, hexc("4a4a50")), s.rect(23, 13, 25, 16, hexc("5a4430"))),
            lambda: (s.line([(23, 10), (30, 2)], hexc("4a4a50"), 2), s.dot(30, 2, hexc("ffd34d"), True)))
    return s.done(rim=hexc("c8d0c0"))


def biome_wychwood():
    t = ss.tiles_of(wy_floor, wy_pit, wy_face, wy_cap, ("plain", "carved", "plain", "carved"), wy_log_face, wy_log_cap)
    stream = [(-24, -2), (-12, -1), (-6, -4), (0, -6), (6, -5), (12, -9), (24, -12)]
    stones = {(5, 3), (8, 1), (9, 5), (6, 7)}
    logs = {(-6, 5), (-5, 5), (-4, 5), (10, 10), (10, 11)}

    def cell(dx, dy):
        if (dx, dy) in stones:
            return "#"
        if (dx, dy) in logs:
            return "P"
        if path_dist(dx, dy, stream) + wobble(dx, dy, 5, 0.25) < 0.9 and not (-1 <= dx <= 0):
            return "~"
        return "."
    rows = grid(cell)
    trail = [(-16, 16), (-6, 8), (-1, 2), (-0.5, -6), (2, -14), (6, -24)]

    def ground(gx, gy):
        dx, dy = gx - C, gy - C
        if -1.4 <= dx <= 0.4 and path_dist(dx, dy, stream) < 1.3:  # the plank bridge
            return WY["plank"] if int((gy - 0.2) * 3) % 2 else WY["plank_lo"]
        d = path_dist(dx, dy, trail) + wobble(dx, dy, 2, 0.15)
        if d < 0.7:
            return WY["litter"] if h32(int(gx * 5), int(gy * 5), 3) % 4 else WY["litter_hi"]
        if math.hypot(dx - 2, dy - 2) < 6.5 and h32(int(gx * 4), int(gy * 4), 8) % 23 == 0:
            return WY["gold_hi"]  # buttercups in the clearing
        return None

    props = []
    rnd = random.Random(5)
    oak = (WY["leaf"], WY["leaf_hi"], WY["leaf_lo"], WY["bark"], WY["bark_lo"])
    birch = (hexc("6a8a3a"), hexc("8aaa4a"), hexc("4a6a2a"), WY["birch"], WY["birch_lo"])
    for i in range(160):
        dx, dy = rnd.uniform(-23, 23), rnd.uniform(-23, 23)
        if math.hypot(dx - 2, dy - 2) < 7.5 or path_dist(dx, dy, trail) < 1.6 or path_dist(dx, dy, stream) < 1.3:
            continue
        if not (-22 <= dx + dy <= 26 and abs(dx - dy) <= 24):
            continue
        if dx + dy > 14 and rnd.random() < 0.7:  # keep the foreground thin so trees don't hide the action
            continue
        pal = birch if rnd.random() < 0.25 else oak
        place(props, dx, dy, tree(100 + i, *pal, size=rnd.uniform(0.8, 1.35), birch=pal is birch))
    for i in range(140):
        dx, dy = rnd.uniform(-14, 16), rnd.uniform(-12, 16)
        if path_dist(dx, dy, trail) < 1 or path_dist(dx, dy, stream) < 1.1:
            continue
        place(props, dx, dy, tuft(i, WY["fern"], WY["fern_hi"], 7, 6))
    for dx, dy in ((3, 9), (-9, 1), (12, 4)):
        place(props, dx, dy, rock(dx, WY["stone_hi"], WY["stone"], WY["stone_lo"]))
    place(props, -2.2, 7.6, corpse_marker())
    actors = [((C + 0.6, C + 4.8), contestant(0, 0, flip=True)), ((C + 4.0, C + 0.2), board_hound(True)),
              ((C - 3.2, C + 1.6), board_hound()), ((C + 7.4, C + 3.4), huntsman()),
              ((C + 11.0, C - 2.0), fb.tusked_boar(True)), ((C - 5.0, C - 0.8), fb.spriggan()),
              ((C - 1.0, C - 4.0), fb.bramble_shambler()),
              ((C + 3.6, C + 10.2), wasp_nest())]
    sun = (1.0, 0.7, 0.4)
    lights = [light(2, 2, 200, sun, 0.35), light(-8, 10, 110, sun, 0.3), light(10, -4, 120, sun, 0.3)]
    return base(dict(
        id="wychwood", name="WYCHWOOD", tiles=t, rows=rows, props=props, actors=actors, decals=[ground],
        lights=lights, wall_var={(C + 8, C + 1): 1, (C + 6, C + 7): 1},
        ambient=(0.62, 0.58, 0.62), void=(10, 14, 10), particles="leaves", overlay=0.25, vignette=0.55,
        accent=(255, 179, 71), telegraph=(C + 4.0, C + 0.2), player_light=None, actor_floor=0.65,
        chyron=lambda f: chyron_place(f, "ACT 1  ·  WYCHWOOD",
                                      "Marrowfield, dusk. Board hounds on the trail of Dr. Vask. Your body is where you left it."),
        system="Wychwood. Old trees, a stream and a woman who refuses to stay dead. Your corpse is by the log. Collect it.",
        title="WYCHWOOD - ACT 1", sub="CORPSE: 12 m   ENGINE CHARGES 2"))


# ==================================================================================================
# Lowfield (campaign Act 2): open farmland, late afternoon. Wheat, a ploughed field, hedgerows with gaps,
# a dirt road and fences, Mabel's farmhouse, the windmill on the rise, and a sinkhole eating the barn.
# ==================================================================================================

LF = hx({"grass": "6a8a3a", "grass_hi": "84a448", "grass_lo": "587a30", "wheat": "c8a44a", "wheat_hi": "e8c868",
         "wheat_lo": "a8843a", "soil": "6a4a2e", "soil_lo": "553a22", "road": "9a7a52", "road_lo": "806444",
         "pit": "120c08", "pit_edge": "3a2a1c", "wall": "e8e0cc", "wall_lo": "c8bea8", "thatch": "b8944a",
         "thatch_lo": "8a6a32", "window": "4a5a6a", "door": "6a4430", "hedge": "3e6a2a", "hedge_hi": "568a38",
         "hedge_lo": "2e5020", "wood": "8a6a44", "wood_lo": "6a4e30", "leaf": "4a7a2e", "leaf_hi": "6a9a3a",
         "leaf_lo": "345a22", "bark": "5a4430", "bark_lo": "443222"})


def lf_floor(v):
    def fn(x, y, u, w):
        n = h32(x, y, 81 + v) % 9
        c = LF["grass"] if n > 2 else (LF["grass_lo"] if n else LF["grass_hi"])
        if v == 2 and h32(x, y, 6) % 9 == 0:
            c = hexc("f0e8a0")
        return c
    return diamond(fn)


def lf_pit():
    def fn(x, y, u, w):
        return LF["pit_edge"] if (x * 7 + y * 13) % 23 == 0 else LF["pit"]
    return diamond(fn)


def lf_cap(x, y):
    return LF["thatch_lo"] if (x + y) % 4 == 0 else LF["thatch"]


def lf_face(variant, height):
    def face(u, vy, left):
        if vy < 5:
            return LF["thatch"] if (int(u) + int(vy)) % 3 else LF["thatch_lo"]
        c = LF["wall"] if h32(int(u), int(vy), 2) % 9 else LF["wall_lo"]
        if variant == "window" and 5 <= u <= 10 and 12 <= vy <= 20:
            return LF["wall_lo"] if u in (5, 10) or vy in (12, 20) else LF["window"]
        if variant == "door" and 5 <= u <= 10 and vy >= 16:
            return LF["door"]
        return c
    return face


def lf_hedge_face(u, vy, left):
    n = h32(int(u), int(vy), 31) % 6
    c = LF["hedge"] if n > 1 else (LF["hedge_lo"] if n else LF["hedge_hi"])
    if h32(int(u), int(vy), 5) % 17 == 0:
        c = hexc("e8e0f0")  # hawthorn blossom
    return LF["hedge_lo"] if vy > PART_H - 2.5 else c


def lf_hedge_cap(x, y):
    return LF["hedge_hi"] if h32(x // 2, y // 2, 9) % 4 == 0 else LF["hedge"]


def windmill():
    s = Spr(80, 120, 40, 112)
    s.shadow = (14, 80)
    s.poly([(30, 112), (50, 112), (46, 50), (34, 50)], LF["wall"])
    s.poly([(40, 112), (50, 112), (46, 50), (40, 50)], LF["wall_lo"])
    s.poly([(32, 52), (48, 52), (40, 38)], LF["thatch_lo"])
    s.rect(37, 96, 43, 112, LF["door"])
    hub = (40, 46)
    for k in range(4):
        a = k * math.pi / 2 + 0.4
        ex, ey = hub[0] + math.cos(a) * 34, hub[1] + math.sin(a) * 34
        s.line([hub, (ex, ey)], LF["wood_lo"], 2)
        px, py = -math.sin(a) * 5, math.cos(a) * 5
        mx, my = hub[0] + math.cos(a) * 12, hub[1] + math.sin(a) * 12
        s.poly([(mx, my), (ex, ey), (ex + px, ey + py), (mx + px, my + py)], hexc("d8d0bc"))
    disc(s.img, *hub, 2.5, LF["wood_lo"])
    return s.done()


def haystack():
    s = Spr(32, 32, 16, 27)
    s.ell(5, 10, 27, 30, LF["wheat_lo"])
    s.ell(6, 8, 24, 24, LF["wheat"])
    s.ell(9, 9, 18, 16, LF["wheat_hi"])
    return s.done()


def cart():
    s = Spr(44, 34, 22, 26)
    s.box(9, 5, 6, LF["wood"], LF["wood_lo"], mix(LF["wood_lo"], (0, 0, 0), 0.2), z0=4)
    s.box(7, 4, 4, LF["wheat_hi"], LF["wheat"], LF["wheat_lo"], z0=10)
    for ix in (-6, 6):
        x, y = cb.P(s.ax, s.ay, ix, 6)
        s.ell(x - 4, y - 8, x + 4, y, LF["wood_lo"])
        s.ell(x - 2, y - 6, x + 2, y - 2, LF["wood"])
    return s.done()


def bailiff(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("2a2a30"), hexc("1e1e22"), hexc("3a3a40"), hexc("2c2c32"), hexc("141416"))
    ce._head(s, sk)
    s.rect(11, 1, 21, 3, hexc("1a1a1e"))  # bowler
    disc(s.img, 16, 1, 4, hexc("1a1a1e"))
    s.rect(15, 12, 16, 18, hexc("e8e0cc"))
    ce._arm(s, windup, hexc("2a2a30"), lambda: s.rect(24, 13, 29, 19, hexc("e8e0cc")),
            lambda: (s.rect(23, 1, 28, 7, hexc("e8e0cc")), s.rect(24, 5, 27, 6, hexc("b02a2a"))))
    return s.done(rim=hexc("c8c8d0"))


def crow_flock(windup=False):
    s = Spr(32, 32, 16, 29)
    spots = ((8, 12), (17, 6), (24, 14), (12, 20), (21, 22)) if not windup else ((6, 4), (14, 2), (22, 6), (27, 12), (10, 10))
    for i, (x, y) in enumerate(spots):
        s.poly([(x - 4, y), (x, y - 2 - (i % 2) * 2), (x + 4, y), (x, y + 1)], hexc("1a1a22"))
        s.dot(x + 1, y - 1, hexc("ffd34d") if windup else hexc("5a5a6a"))
    return s.done(rim=hexc("8a8ab0"))


def land_surveyor(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("8a6a44"), hexc("6a5034"), hexc("5a4a3a"), hexc("463a2c"), hexc("2a2220"))
    ce._head(s, sk)
    s.rect(11, 1, 21, 3, hexc("6a5034"))
    s.rect(4, 4, 5, 28, hexc("e8e0cc"))  # the measuring staff, striped
    for y in range(4, 28, 4):
        s.rect(4, y, 5, y + 1, hexc("b02a2a"))
    ce._arm(s, windup, hexc("8a6a44"), lambda: s.rect(24, 14, 28, 18, hexc("c8a44a")),
            lambda: (s.rect(23, 2, 28, 6, hexc("c8a44a")), s.dot(28, 4, hexc("ff4a3a"), True)))
    return s.done(rim=hexc("ffd34d"))


def scarecrow_pile(windup=False):
    s = Spr(32, 32, 16, 29)
    s.ell(3, 12, 29, 30, LF["wheat_lo"])
    s.ell(5, 10, 26, 25, LF["wheat"])
    for (x, y) in ((6, 12), (24, 10), (15, 6)):
        s.rect(x, y - 6, x + 1, y, hexc("6b4a2a"))
        disc(s.img, x + 1, y - 7, 2.5, hexc("c8b088"))
    if windup:
        s.ell(10, 14, 22, 24, hexc("1a1410"))
        s.dot(14, 18, hexc("ffd34d"), True)
        s.dot(18, 18, hexc("ffd34d"), True)
    return s.done(rim=hexc("ffd34d"))


def biome_lowfield():
    t = ss.tiles_of(lf_floor, lf_pit, lf_face, lf_cap, ("plain", "window", "door", "window"), lf_hedge_face, lf_hedge_cap)
    road = [(-24, 4), (-8, 3), (0, 1.5), (8, -2), (24, -6)]
    farm = {(dx, dy) for dx in range(8, 13) for dy in range(-12, -8)}
    farm = {c for c in farm if c[0] in (8, 12) or c[1] in (-12, -9)}
    hedges = ({(dx, 6) for dx in range(-14, 12) if dx not in (-6, -5, 3, 4)} |
              {(-15, dy) for dy in range(-6, 6)} | {(dx, -5) for dx in range(-18, -2) if dx not in (-10, -9)})
    sink = lambda dx, dy: ((dx + 6) / 2.6) ** 2 + ((dy + 9) / 1.9) ** 2 + wobble(dx, dy, 4, 0.3) < 1

    def cell(dx, dy):
        if (dx, dy) in farm:
            return "#"
        if path_dist(dx, dy, road) < 1.3:
            return "."
        if (dx, dy) in hedges:
            return "P"
        if sink(dx, dy):
            return "~"
        return "."
    rows = grid(cell)
    wheat_field = lambda dx, dy: 6.5 < dy < 22 and -14 < dx < 12 and path_dist(dx, dy, road) > 1.5
    plough = lambda dx, dy: -5 > dy > -16 and -15 < dx < -2 and not sink(dx, dy) and path_dist(dx, dy, road) > 1.5

    def ground(gx, gy):
        dx, dy = gx - C, gy - C
        d = path_dist(dx, dy, road) + wobble(dx, dy, 6, 0.1)
        if d < 1.15:
            rut = abs(d - 0.55) < 0.12
            return LF["road_lo"] if rut else LF["road"]
        if wheat_field(dx, dy):
            return LF["wheat"] if int((gx + gy) * 3) % 2 else LF["wheat_lo"]
        if plough(dx, dy):
            return LF["soil"] if int((gx - gy) * 2.5) % 2 else LF["soil_lo"]
        return None

    props = []
    rnd = random.Random(9)
    for i in range(240):  # standing wheat: soft cover
        dx, dy = rnd.uniform(-13, 11), rnd.uniform(7, 21)
        if wheat_field(dx, dy) and not (-1 < dx < 6 and dy < 10):
            place(props, dx, dy, tuft(i, LF["wheat"], LF["wheat_hi"], 8, 7))
    for k in range(-20, 22, 2):  # fences along the far side of the road
        x = k
        y = -2 + (-0.25 * k if k > 0 else -0.1 * k) - 1.6
        place(props, x, y, fence(LF["wood"], LF["wood_lo"]))
    oak = (LF["leaf"], LF["leaf_hi"], LF["leaf_lo"], LF["bark"], LF["bark_lo"])
    for dx, dy, sz in ((-15, -7, 1.2), (14, 3, 1.0), (-20, 10, 1.3), (17, -14, 1.1), (-8, -20, 1.0), (4, -18, 0.9)):
        place(props, dx, dy, tree(dx * 3 + dy, *oak, size=sz))
    place(props, 1, -15, windmill())
    for dx, dy in ((-11, -2), (-9, -1), (6, 3.5)):
        place(props, dx, dy, haystack())
    place(props, 6.5, -6, cart())
    for k in range(3):  # a broken fence running into the sinkhole
        place(props, -7.5 + k * 0.9, -6.8 - k * 0.4, fence(LF["wood"], LF["wood_lo"], along_x=False))
    actors = [((C + 1.0, C + 2.6), contestant(0, 0, flip=True)), ((C + 3.8, C + 0.4), fb.gnoll_reaper(True)),
              ((C - 2.6, C + 1.2), fb.giant_mole()), ((C + 0.4, C - 3.6), crow_flock(True)),
              ((C + 6.4, C - 0.8), land_surveyor()), ((C - 4.0, C + 8.6), scarecrow_pile())]
    lights = [light(-6, -9, 70, (0.3, 0.2, 0.15), -0.4)]  # the sinkhole drinks the light
    return base(dict(
        id="lowfield", name="LOWFIELD", tiles=t, rows=rows, props=props, actors=actors, decals=[ground],
        lights=lights, wall_var={(C + 9, C - 9): 1, (C + 11, C - 9): 1, (C + 12, C - 10): 2, (C + 12, C - 11): 1},
        ambient=(1.02, 0.94, 0.80), void=(40, 52, 30), particles="chaff", overlay=0.18, vignette=0.4,
        accent=(255, 179, 71), telegraph=(C + 3.8, C + 0.4), player_light=None, actor_floor=0.8,
        chyron=lambda f: chyron_place(f, "ACT 2  ·  LOWFIELD",
                                      "Mabel Thresh's farm, late afternoon. The barn went down the sinkhole on Tuesday. The bailiffs came on Wednesday."),
        system="Lowfield. Wheat, a windmill and a hole in the ground I am very proud of. The bailiffs are not mine.",
        title="LOWFIELD - ACT 2", sub="CORPSE: SAFE   ENGINE CHARGES 3"))


# ==================================================================================================
# Ashgate streets (campaign Act 3): the county town at night, in the rain. A wide market square open to
# the camera, terraced houses on the far side with alleys between, the canal and its bridge, stalls,
# evacuation barricades, gas lamps. Relocation officers clearing the square.
# ==================================================================================================

AG = hx({"cobble": "4a4a52", "cobble_hi": "5e5e68", "cobble_lo": "3a3a42", "slab": "6a6a70", "water": "1a2430",
         "water_hi": "5a7a9a", "brick": "6a3a30", "brick_lo": "4e2a22", "mortar": "3a2a26", "roof": "3a3a46",
         "roof_hi": "4e4e5c", "window": "ffcf7a", "window_hi": "fff0c0", "window_dk": "1e2430", "door": "2e2018",
         "barricade": "8a6a44", "stripe": "e8d040", "stripe_lo": "2a2a2a", "iron": "1e1e22", "lamp": "ffbf5a",
         "lamp_hi": "fff0b0", "awning_r": "b0302a", "awning_w": "e8e0cc", "awning_b": "2a5a8a", "wood": "6a4e30"})


def ag_floor(v):
    def fn(x, y, u, w):
        n = h32(x // 2, y, 91 + v) % 9
        c = AG["cobble"] if n > 2 else (AG["cobble_lo"] if n else AG["cobble_hi"])
        if (x + 2 * (y // 3)) % 6 == 0 or y % 3 == 0:
            c = AG["cobble_lo"]
        if v == 2 and abs(u - 0.5) < 0.2 and abs(w - 0.5) < 0.1:
            c = hexc("6a7a90")  # a rain puddle catching the lamps
        return c
    return diamond(fn)


def ag_pit():
    def fn(x, y, u, w):
        c = AG["water"]
        if abs(math.sin(u * 8 + w * 5)) < 0.06:
            c = AG["water_hi"]
        if h32(x, y, 2) % 23 == 0:
            c = hexc("8a6a3a")  # a lamp's reflection
        return c
    return diamond(fn)


def ag_cap(x, y):
    return AG["roof_hi"] if (x // 2 + y) % 5 == 0 else AG["roof"]


def ag_face(variant, height):
    def face(u, vy, left):
        if vy < 3:
            return AG["roof"]
        row = int(vy) // 3
        c = AG["mortar"] if int(vy) % 3 == 0 or (int(u) + (row % 2) * 2) % 5 == 0 else (
            AG["brick"] if h32(int(u), row, 3) % 4 else AG["brick_lo"])
        lit = variant in ("lit", "shop")
        for wy0 in (8, 22):
            if 5 <= u <= 10 and wy0 <= vy <= wy0 + 8:
                if variant == "shop" and wy0 == 22:
                    return AG["window"] if vy > 24 else AG["awning_r"]
                if lit or (variant == "half" and wy0 == 8):
                    return AG["window_hi"] if 7 <= u <= 8 and vy < wy0 + 4 else AG["window"]
                return AG["window_dk"]
        if variant == "door" and 5 <= u <= 10 and vy >= height - 13:
            return AG["door"]
        return c
    return face


def ag_barricade_face(u, vy, left):
    if vy < 3 or 8 <= vy < 11:
        return AG["stripe"] if (int(u) // 3) % 2 else AG["stripe_lo"]
    return AG["barricade"] if (int(u) + 1) % 4 else AG["wood"]


def ag_barricade_cap(x, y):
    return AG["stripe"] if (x // 3) % 2 else AG["stripe_lo"]


def stall(col):
    s = Spr(44, 48, 22, 40)
    s.shadow = (12, 60)
    s.box(8, 5, 6, AG["wood"], mix(AG["wood"], (0, 0, 0), 0.2), mix(AG["wood"], (0, 0, 0), 0.35))
    for ix in (-7, 7):
        for iy in (-4, 4):
            x, y = cb.P(s.ax, s.ay, ix, iy)
            s.rect(x, y - 18, x, y - 6, AG["iron"])
    p = s.box(9, 6, 2, col, mix(col, (0, 0, 0), 0.25), mix(col, (0, 0, 0), 0.4), z0=18)
    for k in range(-8, 9, 4):
        a, b = p(k, -6, 2), p(k, 6, 2)
        c2, d2 = p(k + 2, 6, 2), p(k + 2, -6, 2)
        s.poly([a, b, c2, d2], AG["awning_w"])
    s.box(4, 3, 2, hexc("c8783a"), hexc("a85a2a"), hexc("8a4a22"), z0=6, ox=-2)  # crates of apples
    return s.done()


def gas_lamp():
    return lamp_post(AG["iron"], AG["lamp"], AG["lamp_hi"], tall=40, rng=95, inten=0.95)


def relocation_officer(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("5a6070"), hexc("444a58"), hexc("3a3e48"), hexc("2c3038"), hexc("1a1c22"))
    ce._head(s, sk)
    s.rect(11, 0, 21, 3, hexc("444a58"))
    s.rect(10, 3, 22, 3, hexc("1a1c22"))
    s.rect(10, 15, 21, 15, hexc("e8d040"))  # armband: RELOCATION
    ce._arm(s, windup, hexc("5a6070"), lambda: (s.rect(24, 12, 29, 19, hexc("b08f66")), s.rect(25, 13, 28, 18, hexc("e8e0cc"))),
            lambda: s.rect(23, 0, 25, 11, hexc("2a2a2e")))
    return s.done(rim=hexc("c8d0e0"))


def rooftop_bowman(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("2a2a34"), hexc("1e1e26"), hexc("2a2a30"), hexc("1e1e24"), hexc("141418"))
    ce._head(s, sk)
    s.poly([(10, 8), (16, -1), (22, 8), (21, 3), (11, 3)], hexc("1e1e26"))
    s.rect(12, 9, 20, 10, hexc("1e1e26"))  # scarf over the face
    if windup:
        s.line([(24, 0), (28, 8), (24, 18)], hexc("8a6a44"), 2)
        s.line([(24, 0), (19, 9), (24, 18)], hexc("c8c8c0"))
        s.line([(19, 9), (31, 9)], hexc("e8e0cc"))
    else:
        s.line([(22, 6), (26, 14), (22, 24)], hexc("8a6a44"), 2)
    return s.done(rim=hexc("8ab0ff"))


def watch_sergeant(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("2a3a5a"), hexc("1e2a44"), hexc("2a2a30"), hexc("1e1e24"), hexc("141418"))
    ce._head(s, sk)
    s.ell(10, -1, 22, 6, hexc("8a8a90"))  # watch helmet
    s.rect(9, 4, 23, 5, hexc("6a6a70"))
    s.rect(12, 13, 19, 14, hexc("d8b04a"))
    s.rect(5, 16, 7, 20, hexc("ffbf5a"), True)  # lantern at the belt
    ce._arm(s, windup, hexc("2a3a5a"), lambda: (s.rect(25, 0, 26, 28, hexc("6a4e30")), s.poly([(23, 0), (29, 0), (26, -4)], hexc("c8c8d0"))),
            lambda: (s.line([(23, 12), (31, -4)], hexc("6a4e30"), 2), s.poly([(29, -6), (31, 0), (26, -2)], hexc("c8c8d0"))))
    return s.done(rim=hexc("ffd34d"))


def press_gang_wagon(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(3, 8, 28, 24, hexc("3a3a44"))
    s.rect(3, 8, 28, 10, hexc("2a2a32"))
    s.rect(6, 12, 25, 14, hexc("e8d040"))
    for x in (8, 13, 18, 23):
        s.rect(x, 16, x, 22, hexc("1e1e22"))
    for x in (8, 23):
        s.ell(x - 4, 22, x + 4, 30, hexc("2a2018"))
        s.ell(x - 2, 24, x + 2, 28, hexc("6a4e30"))
    if windup:
        s.rect(26, 12, 31, 24, hexc("1a1a1e"))
        s.dot(29, 16, hexc("ffd34d"), True)
    return s.done(rim=hexc("ffd34d"))


def biome_ashgate():
    t = ss.tiles_of(ag_floor, ag_pit, ag_face, ag_cap, ("plain", "lit", "door", "shop", "half"),
                    ag_barricade_face, ag_barricade_cap)
    t["wall"] = [block(WALL_H, ag_cap, ag_face(v, WALL_H)) for v in ("plain", "lit", "door", "shop", "half")]
    terrace = {(dx, -9) for dx in range(-20, 14) if dx not in (-11, -10, 1, 2)}
    side = {(13, dy) for dy in range(-9, 4) if dy not in (-3, -2)}
    canal = [(-24, 9), (-6, 9), (2, 13), (6, 24)]
    barricades = {(-4, -2), (-3, -2), (-2, -2), (5, 2), (5, 3), (-9, 4), (-8, 4)}

    def cell(dx, dy):
        if (dx, dy) in terrace or (dx, dy) in side:
            return "#"
        if (dx, dy) in barricades:
            return "P"
        if dy < -9 or dx > 13:
            return "."
        if path_dist(dx, dy, canal) < 1.6 and not (-11 <= dx <= -9):
            return "~"
        return "."
    rows = grid(cell)

    def ground(gx, gy):
        dx, dy = gx - C, gy - C
        d = path_dist(dx, dy, canal)
        if -11.5 <= dx <= -8.5 and d < 2.2:  # the bridge
            return AG["slab"] if int(gy * 2) % 3 else AG["cobble_lo"]
        if 1.6 <= d < 2.1 and not (-11.5 <= dx <= -8.5):
            return AG["slab"]  # the quay's kerb
        if math.hypot(dx + 1, dy - 1) < 1.2:
            return AG["slab"] if int((gx + gy) * 2) % 2 else AG["cobble_hi"]  # the market cross plinth
        return None

    props = []
    for (dx, dy) in ((-14, -7.4), (-6.4, -7.4), (4.6, -7.4), (11.4, -5.0), (-12.2, 5.6), (3.6, 7.4), (11.4, 4.6), (-3.6, 6.4)):
        place(props, dx, dy, gas_lamp())
    for (dx, dy, col) in ((-7, -5.5, AG["awning_r"]), (-1.5, -5.5, AG["awning_b"]), (6, -5.4, AG["awning_r"]),
                          (8.6, -1.0, AG["awning_b"])):
        place(props, dx, dy, stall(col))
    cross = Spr(20, 60, 10, 55)
    cross.box(4, 4, 6, AG["slab"], AG["cobble"], AG["cobble_lo"])
    cross.rect(9, 10, 11, 46, AG["slab"])
    cross.rect(5, 16, 15, 18, AG["slab"])
    place(props, -1, 1, cross.done())
    actors = [((C + 0.8, C + 3.6), contestant(0, 0, flip=True)), ((C + 3.8, C + 1.2), relocation_officer(True)),
              ((C - 3.4, C + 0.6), fb.cobble_golem()), ((C + 2.0, C - 3.8), watch_sergeant()),
              ((C - 7.0, C - 3.2), fb.rooftop_gargoyle(True)), ((C + 9.6, C + 1.6), fb.the_breach())]
    lights = [light(-6, -9.6, 50, WARM, 0.5), light(6, -9.6, 50, WARM, 0.5), light(13.6, 0, 50, WARM, 0.5)]
    return base(dict(
        id="ashgate", name="ASHGATE", tiles=t, rows=rows, props=props, actors=actors, decals=[ground], lights=lights,
        wall_var={(C - 16, C - 9): 1, (C - 13, C - 9): 3, (C - 8, C - 9): 1, (C - 5, C - 9): 2, (C - 3, C - 9): 4,
                  (C - 1, C - 9): 1, (C + 4, C - 9): 3, (C + 6, C - 9): 1, (C + 9, C - 9): 2, (C + 11, C - 9): 4,
                  (C + 13, C - 6): 1, (C + 13, C - 0): 3, (C + 13, C + 2): 1},
        ambient=(0.38, 0.40, 0.52), void=(8, 9, 12), particles="rain", overlay=0.3, vignette=0.5,
        accent=(255, 179, 71), telegraph=(C + 3.8, C + 1.2), player_light=(0, 0, 60, (0.7, 0.7, 0.8), 0.3),
        actor_floor=0.6,
        chyron=lambda f: chyron_place(f, "ACT 3  ·  ASHGATE",
                                      "Market Square, midnight, rain. The town is being evacuated for its own safety. Nobody asked it."),
        system="Ashgate. Forty thousand people, one canal, and a tower full of men who would like me to file all of it.",
        title="ASHGATE - ACT 3", sub="CORPSE: SAFE   ENGINE CHARGES 4"))


OUTDOOR_SETS = {"grounds": biome_grounds, "wychwood": biome_wychwood, "lowfield": biome_lowfield,
                "ashgate": biome_ashgate}

CAMPAIGN_ROSTER = ("LAST CALL (CAMPAIGN): THE OUTDOOR SETS", hexc("ffb347"), [
    ("Wychwood", hexc("3e5a2e"), [("Board Hound", "grunt", board_hound), ("Tusked Boar", "grunt", fb.tusked_boar),
                                   ("Bramble Shambler", "grunt", fb.bramble_shambler), ("Spriggan", "spitter", fb.spriggan),
                                   ("The Warden's Huntsman", "supervisor", huntsman), ("Wasp Nest", "generator", wasp_nest),
                                   ("Warden Ashby", "boss", warden_ashby)]),
    ("Lowfield", hexc("c8a44a"), [("Giant Mole", "grunt", fb.giant_mole), ("Gnoll Reaper", "grunt", fb.gnoll_reaper),
                                   ("Crow Flock", "grunt", crow_flock), ("Sinkhole Ooze", "spitter", fb.sinkhole_ooze),
                                   ("Land Surveyor", "supervisor", land_surveyor),
                                   ("Haystack Scarecrow Pile", "generator", scarecrow_pile)]),
    ("Ashgate streets", hexc("6a3a30"), [("Relocation Officer", "grunt", relocation_officer),
                                          ("Cobble Golem", "grunt", fb.cobble_golem),
                                          ("Rooftop Gargoyle", "grunt", fb.rooftop_gargoyle),
                                          ("Canal Naga", "spitter", fb.canal_naga),
                                          ("Watch Sergeant", "supervisor", watch_sergeant),
                                          ("The Breach", "generator", fb.the_breach)]),
])


if __name__ == "__main__":
    import time
    out = os.path.join(os.environ.get("TEMP", "."), "scv")
    os.makedirs(out, exist_ok=True)
    for sid in (sys.argv[1:] or list(OUTDOOR_SETS)):
        t0 = time.time()
        cb.mockup(OUTDOOR_SETS[sid]()).convert("RGB").save(os.path.join(out, sid + ".png"))
        print(sid, round(time.time() - t0, 1), "s")
