#!/usr/bin/env python3
"""The Lot (M5 hub, renovated M6): a sci-fi studio lot on a space station deck. A painted tileset (deck
plates, bulkheads with viewports and light strips, hazard-striped railings over open space) and the
Lot's buildings and furniture: the airlock Stage Door with its ON AIR sign, the Accounts Payable teller
module, the Wall of Fame billboard, the Studio Tour holo-pylon, the Merch Store pod, the Craft Services
catering shuttle, the Prop Master's cargo container, the Network Door's blast door, Help Wanted boards,
the Tavern (The Holding Pen: a wood-panelled bar module with a neon sign, its tables, kegs and a
jukebox), construction scaffolding and deck clutter.

make_slice.py calls build() from its main(); this module is not run on its own. It writes
game/assets/tiles/space_lot.png (ArenaTiles source order, like art/biome_art.py), the building sheet
game/assets/sprites/lot_art.png and its layout, game/assets/sprites/lot_art_meta.gd (LotArtMeta).
"""
from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw

import make_slice as ms
from biome_art import A, Decal, P, WEDGES, block, diamond, hx, save_sheet, wedge
from make_slice import LOW_H, TH, TW, WALL_H, blank, disc, h32, mix, put, scale

SP = hx({
    "deck": "4a5566", "deck_hi": "5a6678", "deck_lo": "3e4757", "seam": "262c36", "rivet": "8593a8",
    "grate": "2d333f", "grate_hi": "485264",
    "space": "060814", "star": "e6eeff", "star_dim": "7d8bb0", "neb_a": "2a1f4f", "neb_b": "17345a",
    "wall": "3a4251", "wall_hi": "4d576a", "wall_lo": "2e3542", "wall_dk": "1d222b",
    "cap": "2f3643", "cap_hi": "3c4454", "cap_lo": "262b36",
    "strip": "6ef6ff", "strip_lo": "2f9fb3", "haz_y": "f2c14e", "haz_k": "1c1d23",
    "red": "ff4f5e", "red_lo": "a3283a", "amber": "ffb347", "white": "eef3ff", "white_lo": "b8c2d6",
    "holo": "7af7ff", "holo_lo": "2a8ea3", "purple": "b98cff", "purple_lo": "5d3ea6", "purple_dk": "2c1d52",
    "green": "63f08a", "green_lo": "2e8a4f", "orange": "ff8a3d", "orange_lo": "b35424", "pink": "ff6fb5",
    "planet": "c9785b", "planet_hi": "f0a27e", "planet_lo": "7e4434", "glass": "142036", "glass_hi": "2e4a70",
    "hull": "c9d1dc", "hull_hi": "e6ebf2", "hull_lo": "9aa4b3", "hull_dk": "6c7685",
    "pipe": "7a8494", "pipe_lo": "525b69", "brass": "d1a24a",
    "crate": "5c6b52", "crate_hi": "718265", "crate_lo": "47533f", "steel": "8a94a3",
    "cream": "e8dcc0", "cream_lo": "bfb293", "leaf": "4fbf6a", "leaf_hi": "8bf08a", "leaf_lo": "2d7a45",
    "cushion": "7a3f8f", "cushion_hi": "9a58b0",
    "wood": "7a4a2c", "wood_hi": "9c6238", "wood_lo": "53321f", "wood_dk": "3a2216", "neon": "ff9e5e",
    "bottle_g": "4fa86a", "bottle_b": "4f7fc9", "bottle_r": "c94f5a",
    # The Tavern: old timber, brass, hearth stone, lamplight.
    "plank": "8a5a36", "plank_hi": "a36c42", "plank_lo": "6d4429", "plank_dk": "40271a",
    "oak": "5e3a22", "oak_hi": "7d4f2e", "oak_lo": "45291a", "stone": "7b7268", "stone_hi": "988f83",
    "stone_lo": "564f48", "soot": "2a2420", "fire": "ffb347", "fire_hi": "fff1b0", "fire_lo": "e0522d",
    "lamp": "ffd27a", "green_felt": "2f6b45", "rug": "8f2f2f", "rug_hi": "c9a24a", "chalk": "1f2a24",
})

# --- Tiles ---------------------------------------------------------------------------------------------


def starfield(x, y, u, v, salt):
    """Deep space: a faint nebula wash and stars (no two tiles alike)."""
    n = math.sin(u * 3.1 + salt) * math.cos(v * 2.3 - salt * 0.7)
    c = mix(SP["space"], SP["neb_a"] if salt % 2 else SP["neb_b"], max(0.0, n) * 0.55)
    k = h32(x, y, 61 + salt) % 97
    if k == 0:
        return SP["star"]
    if k < 3:
        return SP["star_dim"]
    return c


def deck(variant):
    def fn(x, y, u, v):
        if u < 0.04 or v < 0.04 or u > 0.97 or v > 0.97:
            return SP["seam"]
        for (ru, rv) in ((0.12, 0.12), (0.88, 0.12), (0.12, 0.88), (0.88, 0.88)):
            if abs(u - ru) < 0.035 and abs(v - rv) < 0.05:
                return SP["rivet"]
        c = SP["deck"]
        if variant == 1:  # a vent grille across the plate
            if 0.28 < v < 0.72 and 0.22 < u < 0.78:
                return SP["grate_hi"] if int(u * 22) % 2 else SP["grate"]
        if variant == 2:  # a floor light: a cyan strip down the middle
            if abs(u - 0.5) < 0.05 and 0.2 < v < 0.8:
                return SP["strip"] if abs(u - 0.5) < 0.025 else SP["strip_lo"]
        if int((u + v) * 14) % 7 == 0:
            c = SP["deck_hi"]  # brushed-metal streaks
        n = h32(x, y, 11 + variant) % 23
        if n == 0:
            c = SP["deck_lo"]
        return c
    return diamond(fn)


def pit():
    return diamond(lambda x, y, u, v: starfield(x, y, u, v, 3))


def cap(x, y):
    from make_slice import in_diamond
    d = in_diamond(x, y, cy=TH // 2)
    if d > 0.86:
        return SP["cap_hi"]
    return SP["cap_lo"] if h32(x // 2, y, 7) % 9 == 0 else SP["cap"]


def bulkhead(variant, height):
    def face(u, vy, left):
        c = SP["wall"] if h32(int(u), int(vy), 5) % 13 else SP["wall_lo"]
        if vy < 1:
            return SP["wall_hi"]
        if u in (0, 8, 15):
            c = SP["wall_dk"]  # panel seams
        if height <= LOW_H + 1:
            # The deck's edge over open space: a hazard-striped railing.
            return SP["haz_y"] if int(u + vy * 1.5) % 4 < 2 else SP["haz_k"]
        if vy > height - 3:
            return SP["haz_y"] if int(u + vy) % 4 < 2 else SP["haz_k"]
        if 5 <= vy < 6.5:
            return SP["strip"] if vy < 6 else SP["strip_lo"]  # the deck's light strip
        if variant == "viewport" and 2 <= u <= 13 and 8 <= vy < 19:
            if u in (2, 13) or vy < 9 or vy >= 18:
                return SP["wall_hi"]
            # Stars and a planet rising in the corner.
            d = ((u - 12) ** 2 + (vy - 18.5) ** 2) ** 0.5
            if d < 6:
                return SP["planet_hi"] if d < 4 and u + vy < 25 else (SP["planet"] if d < 5.2 else SP["planet_lo"])
            k = h32(int(u), int(vy), 77) % 11
            return SP["star"] if k == 0 else (SP["star_dim"] if k == 1 else mix(SP["space"], SP["neb_b"], 0.4))
        if variant == "onair" and 4 <= u <= 11 and 9 <= vy < 15:
            if u in (4, 11) or vy < 10 or vy >= 14:
                return SP["red_lo"]
            return SP["red"] if (int(u) + int(vy)) % 3 else SP["white"]
        if variant == "pipes":
            if u in (3, 4) and vy >= 7:
                return SP["pipe"] if u == 3 else SP["pipe_lo"]
            if u in (10, 11, 12) and vy >= 7:
                return SP["pipe"] if u == 11 else SP["pipe_lo"]
            if 9 <= u <= 13 and 12 <= vy < 14:
                return SP["red"]  # a valve wheel
        return c
    return face


def railing_cap(x, y):
    from make_slice import in_diamond
    return SP["haz_y"] if in_diamond(x, y, cy=TH // 2) > 0.8 else SP["cap"]


def lot_decal(side, variant):
    d = Decal(side, 5 + variant * 11)
    if variant == 0:
        # A cable conduit along the wall with a junction box blinking green.
        for i in range(9):
            x, y = d.edge(0.08 + i * 0.1, 1.4)
            d.px(x, y, SP["pipe_lo"])
            d.px(x, y + 1, SP["pipe"])
        x, y = d.edge(0.55, 1.6)
        for dx in range(4):
            for dy in range(3):
                d.px(x + dx - 1, y + dy - 1, SP["steel"] if dy else SP["white_lo"])
        d.px(x + 1, y, SP["green"])
    else:
        # A stack of supply canisters.
        for i, t in enumerate((0.3, 0.45, 0.62)):
            x, y = d.edge(t, 2.2)
            d.blob(x, y, 1.7, SP["hull_lo"] if i % 2 else SP["hull"], SP["hull_hi"])
            d.px(x, y - 1, SP["orange"])
    return d.img


def lot_tiles():
    face = bulkhead("plain", WALL_H)
    low = bulkhead("plain", LOW_H)
    return [deck(0), deck(1), deck(2), pit(), block(WALL_H, cap, face), block(LOW_H, railing_cap, low),
            block(WALL_H, cap, bulkhead("viewport", WALL_H)), block(WALL_H, cap, bulkhead("onair", WALL_H)),
            block(WALL_H, cap, bulkhead("pipes", WALL_H))] \
        + [wedge(WALL_H, k, cap, face, SP["cap_hi"]) for k in WEDGES] \
        + [wedge(LOW_H, k, railing_cap, low, SP["haz_y"]) for k in WEDGES] \
        + [lot_decal(s, v) for s in ("nw", "ne") for v in (0, 1)]


# --- Buildings -----------------------------------------------------------------------------------------

BW, BH = 96, 112
ANCHOR = (48, 100)

# A 3x5 pixel font (wider for M and W) for the buildings' signs.
FONT = {
    "A": ("###", "#.#", "###", "#.#", "#.#"), "B": ("##.", "#.#", "##.", "#.#", "##."), "G": ("###", "#..", "#.#", "#.#", "###"),
    "V": ("#.#", "#.#", "#.#", "#.#", ".#."), "C": ("###", "#..", "#..", "#..", "###"),
    "D": ("##.", "#.#", "#.#", "#.#", "##."), "E": ("###", "#..", "##.", "#..", "###"),
    "F": ("###", "#..", "##.", "#..", "#.."), "H": ("#.#", "#.#", "###", "#.#", "#.#"),
    "I": ("###", ".#.", ".#.", ".#.", "###"), "K": ("#.#", "#.#", "##.", "#.#", "#.#"),
    "L": ("#..", "#..", "#..", "#..", "###"), "M": ("#...#", "##.##", "#.#.#", "#...#", "#...#"),
    "N": ("#..#", "##.#", "#.##", "#..#", "#..#"), "O": ("###", "#.#", "#.#", "#.#", "###"),
    "P": ("###", "#.#", "###", "#..", "#.."), "R": ("##.", "#.#", "##.", "#.#", "#.#"),
    "S": ("###", "#..", "###", "..#", "###"), "T": ("###", ".#.", ".#.", ".#.", ".#."),
    "U": ("#.#", "#.#", "#.#", "#.#", "###"), "W": ("#...#", "#...#", "#.#.#", "##.##", "#...#"),
    "Y": ("#.#", "#.#", ".#.", ".#.", ".#."), "?": ("##.", "..#", ".#.", "...", ".#."),
    "$": (".#.", "###", "##.", ".##", "###"), " ": ("..", "..", "..", "..", ".."),
}


def text_width(s):
    return sum(len(FONT[ch][0]) + 1 for ch in s) - 1


class Building:
    def __init__(self):
        self.img = blank(BW, BH)
        self.ax, self.ay = ANCHOR
        self.d = ImageDraw.Draw(self.img)
        self.lights: list[tuple[int, int, str]] = []  # glow spots relative to the feet, with a colour name

    def box(self, sx, sy, hz, top, left, right, z0=0, ox=0, oy=0):
        bx, by = P(self.ax, self.ay, ox, oy)

        def p(ix, iy, z):
            return P(bx, by, ix, iy, z + z0)
        self.d.polygon([p(-sx, sy, 0), p(sx, sy, 0), p(sx, sy, hz), p(-sx, sy, hz)], fill=A(left))
        self.d.polygon([p(sx, -sy, 0), p(sx, sy, 0), p(sx, sy, hz), p(sx, -sy, hz)], fill=A(right))
        self.d.polygon([p(-sx, -sy, hz), p(sx, -sy, hz), p(sx, sy, hz), p(-sx, sy, hz)], fill=A(top))
        return p

    def poly(self, pts, c):
        self.d.polygon(pts, fill=A(c))

    def rect(self, x0, y0, x1, y1, c):
        self.d.rectangle((x0, y0, x1, y1), fill=A(c))

    def line(self, pts, c, width=1):
        self.d.line(pts, fill=A(c), width=width)

    def dot(self, x, y, c):
        put(self.img, int(x), int(y), c)

    def sign(self, text, cx, top, fg, bg, edge):
        """A flat, screen-facing lit sign centred on cx."""
        w = text_width(text) + 4
        x0 = int(cx - w / 2)
        self.rect(x0 - 1, top - 1, x0 + w, top + 7, edge)
        self.rect(x0, top, x0 + w - 1, top + 6, bg)
        x = x0 + 2
        for ch in text:
            glyph = FONT[ch]
            for gy, row in enumerate(glyph):
                for gx, px in enumerate(row):
                    if px == "#":
                        self.dot(x + gx, top + 1 + gy, fg)
            x += len(glyph[0]) + 1
        return x0, top, w

    def light(self, x, y, colour):
        self.lights.append((int(x) - self.ax, int(y) - self.ay, colour))

    def done(self):
        self.img = ms.outline(self.img)
        return self


def hazard_band(b, p, ix0, ix1, iy, z0, z1):
    """Yellow-and-black chevrons on a left (iy = +sy) face between ix0..ix1, z0..z1."""
    steps = int((ix1 - ix0) / 2)
    for i in range(steps):
        a, c = ix0 + i * 2, ix0 + i * 2 + 2
        b.poly([p(a, iy, z0), p(c, iy, z0), p(c, iy, z1), p(a, iy, z1)], SP["haz_y"] if i % 2 == 0 else SP["haz_k"])


def stage_door():
    """An airlock module: a heavy round hatch, hazard frame, and the ON AIR sign over it."""
    b = Building()
    p = b.box(13, 9, 30, SP["hull_hi"], SP["hull"], SP["hull_lo"])
    b.box(14, 10, 3, SP["hull_dk"], SP["hull_lo"], SP["hull_dk"], z0=30)
    hazard_band(b, p, -11, 11, 9, 0, 3)
    # The hatch: an octagon on the front-left face, split down the middle.
    cx, cz, r = 0, 15, 9
    pts = [p(cx + r * math.cos(a), 9, cz + r * math.sin(a)) for a in [i * math.pi / 4 + math.pi / 8 for i in range(8)]]
    b.poly(pts, SP["hull_dk"])
    inner = [p(cx + (r - 2) * math.cos(a), 9, cz + (r - 2) * math.sin(a)) for a in [i * math.pi / 4 + math.pi / 8 for i in range(8)]]
    b.poly(inner, SP["wall"])
    b.line([p(0, 9, cz - r + 2), p(0, 9, cz + r - 2)], SP["wall_dk"])
    b.line([p(-r + 3, 9, cz), p(r - 3, 9, cz)], SP["wall_lo"])
    x, y = p(0, 9, cz)
    disc(b.img, x, y, 1.6, SP["amber"])
    b.light(x, y, "amber")
    # Status lights down the right face.
    for z in (8, 14, 20):
        x, y = p(13, 2, z)
        b.dot(x, y, SP["green"])
    sx, sy = P(b.ax, b.ay, 0, 0, 41)
    b.sign("ON AIR", sx, int(sy) - 6, SP["white"], SP["red"], SP["red_lo"])
    b.light(sx, sy - 3, "red")
    return b.done()


def accounts_payable():
    """The teller module: a window with a bored screen, a cash slot and a queue rope."""
    b = Building()
    p = b.box(11, 8, 24, SP["cap_hi"], SP["wall_hi"], SP["wall"])
    b.box(12, 9, 2, SP["strip"], SP["strip_lo"], SP["strip_lo"], z0=24)
    b.poly([p(-8, 8, 8), p(4, 8, 8), p(4, 8, 19), p(-8, 8, 19)], SP["glass"])
    b.poly([p(-7, 8, 10), p(3, 8, 10), p(3, 8, 17), p(-7, 8, 17)], SP["holo_lo"])
    for z in (12, 14):
        b.line([p(-6, 8, z), p(1, 8, z)], SP["holo"])
    b.poly([p(-8, 8, 7), p(4, 8, 7), p(5, 10, 6), p(-7, 10, 6)], SP["steel"])  # the counter
    x, y = p(-2, 8, 15)
    b.light(x, y, "holo")
    b.poly([p(7, 8, 9), p(10, 8, 9), p(10, 8, 11), p(7, 8, 11)], SP["haz_k"])  # cash slot
    sx, sy = P(b.ax, b.ay, 0, 0, 32)
    b.sign("PAYABLE", sx, int(sy) - 6, SP["haz_k"], SP["holo"], SP["holo_lo"])
    return b.done()


def wall_of_fame():
    """A holo-billboard on two pylons: a grid of portrait frames under the title."""
    b = Building()
    for ox in (-9, 9):
        b.box(1.5, 1.5, 30, SP["hull_hi"], SP["hull"], SP["hull_lo"], ox=ox)
    bx, by = P(b.ax, b.ay, 0, 0, 0)
    x0, x1, y0, y1 = int(bx - 24), int(bx + 24), int(by - 46), int(by - 16)
    b.rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, SP["purple_lo"])
    b.rect(x0, y0, x1, y1, SP["purple_dk"])
    for i in range(4):
        for j in range(2):
            fx, fy = x0 + 3 + i * 11, y0 + 4 + j * 13
            b.rect(fx, fy, fx + 8, fy + 10, SP["purple"])
            b.rect(fx + 1, fy + 1, fx + 7, fy + 9, SP["purple_lo"])
            disc(b.img, fx + 4, fy + 4, 2, SP["cream"])  # a head
            b.rect(fx + 2, fy + 7, fx + 6, fy + 9, SP["cream_lo"])
    b.light(bx, (y0 + y1) / 2, "purple")
    b.sign("WALL OF FAME", bx, y0 - 10, SP["white"], SP["purple"], SP["purple_lo"])
    return b.done()


def studio_tour():
    """A holo-pylon projecting a slowly turning question mark."""
    b = Building()
    b.box(5, 5, 4, SP["hull_hi"], SP["hull"], SP["hull_lo"])
    b.box(2, 2, 22, SP["hull_hi"], SP["hull_lo"], SP["hull_dk"], z0=4)
    b.box(4, 4, 2, SP["holo"], SP["holo_lo"], SP["holo_lo"], z0=26)
    bx, by = P(b.ax, b.ay, 0, 0, 28)
    cone = Image.new("RGBA", (BW, BH), (0, 0, 0, 0))
    ImageDraw.Draw(cone).polygon([(bx - 3, by), (bx + 3, by), (bx + 12, by - 26), (bx - 12, by - 26)], fill=A(SP["holo"], 70))
    b.img.alpha_composite(cone)
    q = FONT["?"]
    for gy, row in enumerate(q):
        for gx, ch in enumerate(row):
            if ch == "#":
                b.rect(bx - 4 + gx * 3, by - 24 + gy * 3, bx - 2 + gx * 3, by - 22 + gy * 3, SP["holo"])
    b.light(bx, by - 14, "holo")
    b.sign("STUDIO TOUR", bx, int(by) - 38, SP["haz_k"], SP["holo"], SP["holo_lo"])
    return b.done()


def merch_store():
    """A kiosk pod under a striped canopy, T-shirts on a rail."""
    b = Building()
    p = b.box(11, 8, 18, SP["hull_hi"], SP["hull"], SP["hull_lo"])
    # The canopy, sloping out over the front.
    for i in range(11):
        c = SP["pink"] if i % 2 == 0 else SP["white"]
        a, z = -11 + i * 2, 0
        b.poly([p(a, -8, 24), p(a + 2, -8, 24), p(a + 2, 12, 19), p(a, 12, 19)], c)
    b.poly([p(-11, 12, 19), p(11, 12, 19), p(11, 12, 17), p(-11, 12, 17)], SP["red_lo"])
    b.line([p(-9, 10, 14), p(9, 10, 14)], SP["pipe"])
    for i, c in enumerate((SP["orange"], SP["holo"], SP["green"], SP["purple"], SP["haz_y"])):
        x, y = p(-7 + i * 3.6, 10, 13)
        b.rect(x - 2, y, x + 2, y + 1, c)
        b.rect(x - 1, y + 2, x + 1, y + 5, c)
        b.dot(x - 2, y + 2, scale(c, 0.7))
        b.dot(x + 2, y + 2, scale(c, 0.7))
    x, y = p(0, 8, 6)
    b.light(x, y - 8, "pink")
    sx, sy = P(b.ax, b.ay, 0, 0, 34)
    b.sign("MERCH", sx, int(sy) - 6, SP["white"], SP["pink"], SP["red_lo"])
    return b.done()


def craft_services():
    """The catering shuttle: a stubby hull on landing struts, serving hatch open under an awning."""
    b = Building()
    for ox, oy in ((-10, 6), (10, 6), (-10, -6), (10, -6)):
        b.box(1, 1, 5, SP["pipe"], SP["pipe_lo"], SP["pipe_lo"], ox=ox, oy=oy)
    p = b.box(15, 8, 15, SP["hull_hi"], SP["hull"], SP["hull_lo"], z0=5)
    b.box(13, 6, 5, SP["hull_hi"], SP["hull_hi"], SP["hull"], z0=20)  # the rounded roof
    b.box(4, 5, 3, SP["orange"], SP["orange_lo"], SP["orange_lo"], z0=25, ox=-6)  # a giant coffee cup? no: a vent
    # Cockpit glass at the nose (front-right face).
    b.poly([p(15, -5, 12), p(15, 5, 12), p(15, 4, 18), p(15, -4, 18)], SP["glass_hi"])
    # Serving hatch on the front-left face, lit warm inside, awning over it.
    b.poly([p(-11, 8, 9), p(5, 8, 9), p(5, 8, 17), p(-11, 8, 17)], SP["wall_dk"])
    b.poly([p(-10, 8, 10), p(4, 8, 10), p(4, 8, 16), p(-10, 8, 16)], SP["amber"])
    for i in range(4):  # cups on the counter
        x, y = p(-8 + i * 4, 8, 11)
        b.rect(x, y - 2, x + 1, y, SP["white"])
    for i in range(9):
        c = SP["orange"] if i % 2 == 0 else SP["cream"]
        a = -12 + i * 2
        b.poly([p(a, 8, 19), p(a + 2, 8, 19), p(a + 2, 12, 16), p(a, 12, 16)], c)
    x, y = p(-3, 8, 13)
    b.light(x, y, "amber")
    sx, sy = P(b.ax, b.ay, 0, 0, 36)
    b.sign("CRAFT SERVICES", sx, int(sy) - 6, SP["haz_k"], SP["orange"], SP["orange_lo"])
    return b.done()


def tavern():
    """The Holding Pen's bar: a long oak counter with a brass rail and taps, and behind it a tall back bar
    of bottle shelves, a mirror and a chalkboard of the day's one dish, under two hanging lamps."""
    b = Building()
    # The back bar against the wall (behind the counter).
    p = b.box(17, 2, 30, SP["oak_hi"], SP["oak"], SP["oak_lo"], oy=-7)
    for z in (9, 16, 23):  # three shelves of bottles
        b.line([p(-16, 2, z), p(16, 2, z)], SP["oak_lo"])
        for i in range(12):
            x, y = p(-15 + i * 2.6, 2, z + 0.5)
            c = (SP["bottle_g"], SP["bottle_b"], SP["bottle_r"], SP["cream"], SP["amber"])[(i + z) % 5]
            b.rect(x, y - 4, x + 1, y - 1, c)
            b.dot(x, y - 5, scale(c, 0.7))
    # A mirror and the chalkboard between the shelves.
    b.poly([p(-5, 2, 24.5), p(5, 2, 24.5), p(5, 2, 29), p(-5, 2, 29)], SP["glass_hi"])
    b.poly([p(7, 2, 2), p(15, 2, 2), p(15, 2, 8), p(7, 2, 8)], SP["chalk"])
    for i, z in enumerate((6.5, 5, 3.5)):
        b.line([p(8, 2, z), p(13 - i * 1.5, 2, z)], SP["cream"])
    # The counter: oak with a brass foot rail, a darker top, and three taps.
    b.box(17, 3.5, 9, SP["oak_hi"], SP["oak"], SP["oak_lo"], oy=6)
    b.box(17.5, 4, 1.2, SP["plank_hi"], SP["oak_lo"], SP["oak_lo"], oy=6, z0=9)
    q = lambda ix, iy, z: P(b.ax, b.ay, ix, iy, z)
    for i in range(9):  # raised panels on the counter's front
        a = -15 + i * 3.4
        b.poly([q(a, 9.6, 2), q(a + 2.6, 9.6, 2), q(a + 2.6, 9.6, 7), q(a, 9.6, 7)], SP["oak_lo"])
    b.line([q(-17, 10, 1.2), q(17, 10, 1.2)], SP["brass"])
    for i in range(3):
        x, y = q(-6 + i * 5, 6, 10.2)
        b.rect(x, y - 4, x, y, SP["brass"])
        b.dot(x + 1, y - 4, SP["brass"])
    for i, (ix, c) in enumerate(((-12, SP["amber"]), (9, SP["cream"]), (13, SP["amber"]))):  # glasses
        x, y = q(ix, 6, 10.2)
        b.rect(x, y - 2, x + 1, y, c)
    # Stools in front of the counter.
    for ix in (-11, -2, 7):
        b.box(0.6, 0.6, 6, SP["oak_lo"], SP["oak_lo"], SP["oak_lo"], ox=ix, oy=14)
        b.box(2, 2, 1.2, SP["rug"], SP["oak"], SP["oak_lo"], ox=ix, oy=14, z0=6)
    # Two lamps hanging from the ceiling on chains.
    for ix in (-9, 9):
        x, y = q(ix, 4, 40)
        b.line([(x, y - 14), (x, y)], SP["oak_lo"])
        b.poly([(x - 3, y), (x + 3, y), (x + 2, y + 3), (x - 2, y + 3)], SP["brass"])
        b.rect(x - 1, y + 3, x + 1, y + 4, SP["lamp"])
        b.light(x, y + 4, "lamp")
    x, y = q(0, -5, 18)
    b.light(x, y, "amber")
    return b.done()


def tavern_sign():
    """A timber post by the Tavern's door with a painted board on chains: a foaming mug, HOLDING PEN,
    and a lantern. The only wood on the deck that isn't a crate."""
    b = Building()
    b.box(1, 1, 34, SP["oak_hi"], SP["oak"], SP["oak_lo"])
    b.box(9, 0.8, 1, SP["oak_hi"], SP["oak"], SP["oak_lo"], z0=33, ox=8)
    bx, by = P(b.ax, b.ay, 0, 0, 33)
    x0, x1, y0, y1 = int(bx + 1), int(bx + 33), int(by + 6), int(by + 24)
    for cx in (x0 + 4, x1 - 4):
        b.line([(cx, by + 4), (cx, y0)], SP["pipe_lo"])
    b.rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, SP["oak_lo"])
    b.rect(x0, y0, x1, y1, SP["plank"])
    for yy in range(y0 + 4, y1, 5):
        b.line([(x0, yy), (x1, yy)], SP["plank_lo"])
    # The mug.
    mx, my = (x0 + x1) // 2, y0 + 3
    b.rect(mx - 3, my + 2, mx + 2, my + 7, SP["amber"])
    b.rect(mx - 3, my, mx + 2, my + 2, SP["cream"])
    b.rect(mx + 3, my + 3, mx + 4, my + 6, SP["amber"])
    w = text_width("HOLDING PEN")
    x = int((x0 + x1) / 2 - w / 2) + 1
    for ch in "HOLDING PEN":
        for gy, row in enumerate(FONT[ch]):
            for gx, px in enumerate(row):
                if px == "#":
                    b.dot(x + gx, y1 - 6 + gy, SP["cream"])
        x += len(FONT[ch][0]) + 1
    # A lantern hung on the post.
    lx, ly = P(b.ax, b.ay, -2, 2, 22)
    b.rect(lx - 2, ly, lx + 2, ly + 5, SP["oak_lo"])
    b.rect(lx - 1, ly + 1, lx + 1, ly + 4, SP["lamp"])
    b.light(lx, ly + 2, "lamp")
    b.light((x0 + x1) / 2, (y0 + y1) / 2, "neon")
    return b.done()


def door_frame():
    """The Tavern's doorway seen from inside: two oak posts and a lintel across a two-cell opening, with
    a lantern on each post and a painted mug hung from the beam. Feet at the middle of the opening."""
    b = Building()
    for oy in (-15, 15):
        p = b.box(1.5, 1.5, 30, SP["oak_hi"], SP["oak"], SP["oak_lo"], oy=oy)
        x, y = p(1.5, 0, 20)
        b.rect(x, y, x + 3, y + 4, SP["oak_lo"])
        b.rect(x + 1, y + 1, x + 2, y + 3, SP["lamp"])
        b.light(x + 1, y + 2, "lamp")
    q = b.box(2, 17, 4, SP["oak_hi"], SP["oak"], SP["oak_lo"], z0=30)
    for a in (-12, -4, 4, 12):
        b.line([q(2, a, 0.5), q(2, a + 2, 3.5)], SP["oak_lo"])
    x, y = P(b.ax, b.ay, 2, 0, 30)
    b.line([(x - 3, y), (x - 3, y + 3)], SP["pipe_lo"])
    b.line([(x + 3, y), (x + 3, y + 3)], SP["pipe_lo"])
    b.rect(x - 6, y + 3, x + 6, y + 11, SP["oak_lo"])
    b.rect(x - 5, y + 4, x + 5, y + 10, SP["plank"])
    b.rect(x - 2, y + 6, x + 1, y + 9, SP["amber"])
    b.rect(x - 2, y + 5, x + 1, y + 6, SP["cream"])
    b.rect(x + 2, y + 6, x + 2, y + 8, SP["amber"])
    return b.done()


def fireplace():
    """A stone hearth against the back wall with a fire that has never once gone out, a mantel, a
    mounted antler rack and two pewter mugs."""
    b = Building()
    p = b.box(11, 3, 30, SP["stone_hi"], SP["stone"], SP["stone_lo"], oy=3)
    for z in range(3, 30, 4):  # courses of stone
        b.line([p(-11, 3, z), p(11, 3, z)], SP["stone_lo"])
        off = 3 if (z // 4) % 2 else 0
        for ix in range(-10 + off, 11, 6):
            b.line([p(ix, 3, z), p(ix, 3, z + 4)], SP["stone_lo"])
    # The firebox, the fire and its embers.
    b.poly([p(-6, 3, 0), p(6, 3, 0), p(6, 3, 11), p(4, 3, 13), p(-4, 3, 13), p(-6, 3, 11)], SP["soot"])
    for (ix, h, c) in ((-3, 8, SP["fire_lo"]), (0, 10, SP["fire"]), (3, 7, SP["fire_lo"]), (-1, 6, SP["fire_hi"]), (1.5, 5, SP["fire_hi"])):
        x0, y0 = p(ix - 1.5, 3, 0.5)
        x1, y1 = p(ix + 1.5, 3, 0.5)
        tx, ty = p(ix, 3, h)
        b.poly([(x0, y0), (x1, y1), (tx, ty)], c)
    b.box(5, 1, 1, SP["oak"], SP["oak_lo"], SP["oak_lo"], oy=7, z0=0)
    # The mantel, mugs and antlers.
    b.box(12.5, 4.5, 1.5, SP["oak_hi"], SP["oak"], SP["oak_lo"], oy=4, z0=16)
    for ix in (-8, 7):
        x, y = P(b.ax, b.ay, ix, 8, 17.5)
        b.rect(x, y - 3, x + 2, y, SP["steel"])
    x, y = p(0, 3, 24)
    for s in (-1, 1):
        b.line([(x, y), (x + s * 4, y - 3), (x + s * 7, y - 2)], SP["cream_lo"])
        b.line([(x + s * 4, y - 3), (x + s * 5, y - 6)], SP["cream_lo"])
    x, y = p(0, 3, 5)
    b.light(x, y, "fire")
    b.light(x, y - 5, "fire")
    return b.done()


def booth():
    """A high-backed wooden booth for two, a table between them, a candle in a bottle."""
    b = Building()
    for oy in (-6, 6):
        b.box(9, 1.5, 4, SP["rug"], SP["oak"], SP["oak_lo"], oy=oy)
        back = -8 if oy < 0 else 8
        b.box(9, 1, 13, SP["oak_hi"], SP["oak"], SP["oak_lo"], oy=back)
    b.box(1, 1, 7, SP["oak_lo"], SP["oak_lo"], SP["oak_lo"])
    b.box(7, 3.5, 1.2, SP["plank_hi"], SP["oak"], SP["oak_lo"], z0=7)
    x, y = P(b.ax, b.ay, 0, 0, 8.2)
    b.rect(x - 1, y - 4, x, y, SP["bottle_g"])
    b.dot(x, y - 5, SP["fire_hi"])
    b.light(x, y - 5, "lamp")
    b.rect(x + 3, y - 2, x + 4, y, SP["amber"])
    return b.done()


def barrels():
    """Three barrels, two down and one on top, chalked with what used to be in them."""
    b = Building()
    for (ox, oy, z) in ((-5, 3, 0), (5, -3, 0), (0, 0, 10)):
        p = b.box(4, 4, 10, SP["oak_hi"], SP["oak"], SP["oak_lo"], ox=ox, oy=oy, z0=z)
        for zz in (2, 8):
            b.line([p(-4, 4, zz), p(4, 4, zz)], SP["steel"])
            b.line([p(4, -4, zz), p(4, 4, zz)], SP["pipe_lo"])
        x, y = p(0, 4, 5)
        b.dot(x, y, SP["brass"])
    return b.done()


def _panel(side, variant):
    """A length of wood wainscot against the Tavern's back wall (side "ne": along the row behind it,
    "nw": along the column), so the bulkhead behind doesn't show. Variants: plain, a bottle shelf, a
    framed portrait of a retiree, a lantern sconce."""
    def make():
        b = Building()
        if side == "ne":
            p = b.box(8.2, 1, 27, SP["oak_hi"], SP["oak"], SP["oak_lo"], oy=1)
            f = lambda a, z: p(a, 1, z)
        else:
            p = b.box(1, 8.2, 27, SP["oak_hi"], SP["oak_lo"], SP["oak"], ox=1)
            f = lambda a, z: p(1, -a, z)
        for a in (-6, -2, 2, 6):  # vertical boards
            b.line([f(a, 0), f(a, 27)], SP["oak_lo"])
        b.poly([f(-8.2, 9), f(8.2, 9), f(8.2, 10.5), f(-8.2, 10.5)], SP["oak_hi"])  # chair rail
        b.poly([f(-8.2, 0), f(8.2, 0), f(8.2, 1.5), f(-8.2, 1.5)], SP["oak_lo"])
        if variant == 1:
            for z in (14, 20):
                b.poly([f(-7, z - 0.8), f(7, z - 0.8), f(7, z), f(-7, z)], SP["plank_hi"])
                for i in range(5):
                    x, y = f(-6 + i * 3, z)
                    c = (SP["bottle_g"], SP["bottle_r"], SP["cream"], SP["bottle_b"], SP["amber"])[(i + z) % 5]
                    b.rect(x, y - 4, x + 1, y - 1, c)
        elif variant == 2:
            b.poly([f(-4.5, 13), f(4.5, 13), f(4.5, 24), f(-4.5, 24)], SP["brass"])
            b.poly([f(-3.5, 14), f(3.5, 14), f(3.5, 23), f(-3.5, 23)], SP["neb_b"])
            x, y = f(0, 18.5)
            disc(b.img, x, y - 1, 2.2, SP["cream"])
            b.rect(x - 2, y + 2, x + 2, y + 4, SP["red_lo"])
        elif variant == 3:
            x, y = f(0, 17)
            b.rect(x - 1, y, x + 1, y + 2, SP["brass"])
            b.rect(x - 2, y - 5, x + 2, y, SP["oak_lo"])
            b.rect(x - 1, y - 4, x + 1, y - 1, SP["lamp"])
            b.light(x, y - 2, "lamp")
        return b.done()
    return make


def bar_table():
    """A round oak table with two stools and a candle."""
    b = Building()
    for ox, oy in ((-7, 3), (6, -4)):
        b.box(0.6, 0.6, 5, SP["oak_lo"], SP["oak_lo"], SP["oak_lo"], ox=ox, oy=oy)
        b.box(2, 2, 1.2, SP["oak_hi"], SP["oak"], SP["oak_lo"], ox=ox, oy=oy, z0=5)
    b.box(0.8, 0.8, 8, SP["oak"], SP["oak_lo"], SP["oak_lo"])
    x, y = P(b.ax, b.ay, 0, 0, 8)
    b.d.ellipse((x - 8, y - 4, x + 8, y + 4), fill=A(SP["oak_lo"]))
    b.d.ellipse((x - 8, y - 5, x + 8, y + 3), fill=A(SP["plank_hi"]))
    b.rect(x - 4, y - 4, x - 3, y - 2, SP["amber"])  # a glass
    b.rect(x + 3, y - 3, x + 4, y - 1, SP["bottle_g"])
    b.rect(x, y - 4, x, y - 2, SP["cream"])  # a candle
    b.dot(x, y - 5, SP["fire_hi"])
    b.light(x, y - 5, "lamp")
    return b.done()


def tavern_floor(variant):
    """Old timber floorboards for the Tavern, laid over the deck plates: planks along one axis with
    staggered butt joints, grain and the odd knot or stain."""
    def fn(x, y, u, v):
        k = int(v * 4)
        if abs(v * 4 - round(v * 4)) < 0.07:
            return SP["plank_dk"]
        joint = ((k * 0.37 + variant * 0.21) % 1.0)
        if abs(u - joint) < 0.03:
            return SP["plank_dk"]
        tone = (SP["plank"], SP["plank_hi"], SP["plank_lo"], SP["plank"])[(k + variant) % 4]
        if h32(int(u * 40), k, 31 + variant) % 7 == 0:
            tone = scale(tone, 0.9)
        if variant == 3 and (u - 0.6) ** 2 + (v - 0.4) ** 2 < 0.004:
            return SP["plank_dk"]  # a knot
        if variant == 2 and (u - 0.35) ** 2 + (v - 0.65) ** 2 < 0.02:
            return mix(tone, SP["plank_dk"], 0.35)  # a stain nobody owns
        return tone
    return diamond(fn)


def keg():
    b = Building()
    p = b.box(3.5, 3.5, 9, SP["wood_hi"], SP["wood"], SP["wood_lo"])
    for z in (2, 7):
        b.line([p(-3.5, 3.5, z), p(3.5, 3.5, z)], SP["steel"])
        b.line([p(3.5, -3.5, z), p(3.5, 3.5, z)], SP["pipe_lo"])
    x, y = p(0, 3.5, 4.5)
    b.dot(x, y, SP["brass"])
    return b.done()


def jukebox():
    """A jukebox that plays one song. Nobody remembers choosing it."""
    b = Building()
    p = b.box(4, 3, 13, SP["wood_hi"], SP["wood"], SP["wood_lo"])
    b.poly([p(-3, 3, 7), p(3, 3, 7), p(3, 3, 12), p(-3, 3, 12)], SP["pink"])
    b.poly([p(-2, 3, 8), p(2, 3, 8), p(2, 3, 11), p(-2, 3, 11)], SP["purple_lo"])
    for z in (2, 4):
        b.line([p(-3, 3, z), p(3, 3, z)], SP["brass"])
    x, y = p(0, 3, 10)
    b.light(x, y, "pink")
    return b.done()


def prop_master():
    """A cargo container, doors open, props spilling out: a skull, a sword, a fake plant."""
    b = Building()
    p = b.box(13, 8, 18, SP["orange"], SP["orange"], SP["orange_lo"])
    for i in range(-12, 13, 3):  # corrugation
        b.line([p(13, i, 1), p(13, i, 17)], SP["orange_lo"])
    b.poly([p(-9, 8, 1), p(9, 8, 1), p(9, 8, 16), p(-9, 8, 16)], SP["wall_dk"])
    b.poly([p(-13, 8, 0), p(-9, 8, 0), p(-12, 14, 0), p(-12, 14, 17), p(-9, 8, 17), p(-13, 8, 17)], SP["orange_lo"])
    x, y = p(-3, 8, 4)
    disc(b.img, x, y - 1, 2.2, SP["cream"])
    b.dot(x - 1, y - 1, SP["haz_k"])
    b.dot(x + 1, y - 1, SP["haz_k"])
    b.line([p(3, 8, 2), p(6, 8, 13)], SP["steel"])
    b.line([p(2, 8, 5), p(5, 8, 4)], SP["brass"])
    b.box(4, 4, 6, SP["crate_hi"], SP["crate"], SP["crate_lo"], ox=12, oy=12)
    b.box(3, 3, 5, SP["crate_hi"], SP["crate"], SP["crate_lo"], ox=12, oy=12, z0=6)
    sx, sy = P(b.ax, b.ay, 0, 0, 26)
    b.sign("PROPS", sx, int(sy) - 6, SP["white"], SP["purple_lo"], SP["purple_dk"])
    return b.done()


def network_door():
    """A blast door in a heavy frame, chevrons and a red lock light. Staff of every show only."""
    b = Building()
    p = b.box(14, 5, 34, SP["wall_hi"], SP["wall"], SP["wall_lo"])
    b.poly([p(-10, 5, 2), p(10, 5, 2), p(10, 5, 28), p(-10, 5, 28)], SP["steel"])
    b.line([p(0, 5, 2), p(0, 5, 28)], SP["wall_dk"])
    for i in range(5):
        z = 6 + i * 4
        for s in (-1, 1):
            b.poly([p(s * 1, 5, z), p(s * 9, 5, z + 3), p(s * 9, 5, z + 4.5), p(s * 1, 5, z + 1.5)],
                   SP["haz_y"] if i % 2 == 0 else SP["haz_k"])
    x, y = p(0, 5, 30.5)
    disc(b.img, x, y, 1.8, SP["red"])
    b.light(x, y, "red")
    sx, sy = P(b.ax, b.ay, 0, 0, 42)
    b.sign("STAFF ONLY", sx, int(sy) - 6, SP["white"], SP["red_lo"], SP["wall_dk"])
    return b.done()


def help_wanted():
    """A notice board on two legs: HELP WANTED, with tear-off strips."""
    b = Building()
    for ox in (-5, 5):
        b.box(0.8, 0.8, 14, SP["pipe"], SP["pipe_lo"], SP["pipe_lo"], ox=ox)
    bx, by = P(b.ax, b.ay, 0, 0, 14)
    x0, x1, y0, y1 = int(bx - 15), int(bx + 15), int(by - 16), int(by)
    b.rect(x0 - 1, y0 - 1, x1 + 1, y1 + 1, SP["haz_k"])
    b.rect(x0, y0, x1, y1, SP["haz_y"])
    b.rect(x0, y0, x1, y0 + 6, SP["red"])
    for label, top, fg in (("HELP", y0 + 1, SP["white"]), ("WANTED", y0 + 8, SP["haz_k"])):
        w = text_width(label)
        x = int(bx - w / 2)
        for ch in label:
            for gy, row in enumerate(FONT[ch]):
                for gx, px in enumerate(row):
                    if px == "#":
                        b.dot(x + gx, top + gy, fg)
            x += len(FONT[ch][0]) + 1
    for i in range(6):
        b.rect(x0 + 2 + i * 5, y1 - 2, x0 + 4 + i * 5, y1, SP["white"])
    b.light(bx, (y0 + y1) / 2, "amber")
    return b.done()


def construction():
    """Scaffolding over a bare plot: poles, planks, hazard tape and a crate of girders."""
    b = Building()
    for ox, oy in ((-11, -8), (11, -8), (-11, 8), (11, 8)):
        b.box(0.8, 0.8, 26, SP["pipe"], SP["pipe_lo"], SP["pipe_lo"], ox=ox, oy=oy)
    for z in (9, 18):
        b.box(12, 9, 1.2, SP["crate_hi"], SP["crate"], SP["crate_lo"], z0=z)
    bx, by = P(b.ax, b.ay, 0, 0, 0)
    p = lambda ix, iy, z: P(b.ax, b.ay, ix, iy, z)
    b.line([p(-11, 8, 26), p(11, 8, 9)], SP["pipe"])
    b.line([p(11, -8, 26), p(11, 8, 9)], SP["pipe_lo"])
    for i in range(11):  # tape round the front
        a = -11 + i * 2
        b.line([p(a, 9, 4), p(a + 2, 9, 4)], SP["haz_y"] if i % 2 == 0 else SP["haz_k"], 2)
    b.box(4, 3, 4, SP["steel"], SP["pipe"], SP["pipe_lo"], ox=4, oy=2)
    b.box(6, 1, 1.5, SP["orange"], SP["orange_lo"], SP["orange_lo"], ox=4, oy=2, z0=4)
    return b.done()


def crate():
    b = Building()
    p = b.box(5, 5, 9, SP["crate_hi"], SP["crate"], SP["crate_lo"])
    b.line([p(-5, 5, 0), p(5, 5, 9)], SP["crate_lo"])
    b.line([p(5, -5, 0), p(5, 5, 9)], SP["crate_lo"])
    x, y = p(0, 5, 6)
    b.rect(x - 2, y - 1, x + 1, y, SP["haz_y"])
    return b.done()


def lamp_pylon():
    b = Building()
    b.box(2, 2, 2, SP["hull_hi"], SP["hull"], SP["hull_lo"])
    b.box(0.8, 0.8, 26, SP["hull"], SP["hull_lo"], SP["hull_dk"], z0=2)
    x, y = P(b.ax, b.ay, 0, 0, 30)
    disc(b.img, x, y, 2.5, SP["strip"])
    b.dot(x, y - 1, SP["white"])
    b.light(x, y, "holo")
    return b.done()


def bench():
    b = Building()
    for ox in (-6, 6):
        b.box(1, 2.5, 4, SP["pipe"], SP["pipe_lo"], SP["pipe_lo"], ox=ox)
    b.box(9, 3, 1.5, SP["cushion_hi"], SP["cushion"], SP["cushion"], z0=4)
    b.box(9, 0.8, 5, SP["cushion_hi"], SP["cushion"], SP["cushion"], z0=4, oy=-3)
    return b.done()


def planter():
    """A hydroponics tray: lit from below, the only green thing for a light year."""
    b = Building()
    b.box(7, 3.5, 5, SP["green_lo"], SP["hull"], SP["hull_lo"])
    x, y = P(b.ax, b.ay, 0, 0, 5)
    for (dx, dy, r, c) in ((-6, 0, 3, SP["leaf_lo"]), (0, -2, 3.5, SP["leaf"]), (6, 0, 3, SP["leaf_lo"]),
                           (-3, -4, 2.5, SP["leaf_hi"]), (3, -5, 2.5, SP["leaf"]), (0, -7, 2, SP["leaf_hi"])):
        disc(b.img, x + dx, y + dy - 2, r, c)
    return b.done()


def camera():
    """A studio camera on a tripod: the show films the Lot too."""
    b = Building()
    bx, by = P(b.ax, b.ay, 0, 0, 0)
    for dx in (-5, 0, 5):
        b.line([(bx + dx, by + (2 if dx == 0 else 0)), (bx, by - 14)], SP["pipe_lo"])
    p = b.box(4, 2.5, 5, SP["wall_hi"], SP["wall"], SP["wall_lo"], z0=14)
    b.box(1.5, 1.5, 2, SP["wall_dk"], SP["glass_hi"], SP["glass"], z0=15, ox=5)
    x, y = p(-3, -2, 5)
    b.dot(x, y - 1, SP["red"])
    b.light(x, y - 1, "red")
    return b.done()


BUILDINGS = {"stage_door": stage_door, "accounts_payable": accounts_payable, "wall_of_fame": wall_of_fame,
             "studio_tour": studio_tour, "merch_store": merch_store, "craft_services": craft_services,
             "prop_master": prop_master, "network_door": network_door, "help_wanted": help_wanted,
             "construction": construction, "crate": crate, "lamp_pylon": lamp_pylon, "bench": bench,
             "planter": planter, "camera": camera, "tavern": tavern, "bar_table": bar_table, "keg": keg,
             "jukebox": jukebox, "tavern_sign": tavern_sign, "door_frame": door_frame, "fireplace": fireplace, "booth": booth,
             "barrels": barrels}
BUILDINGS.update({"panel_%s_%d" % (side, v): _panel(side, v) for side in ("ne", "nw") for v in range(4)})

LIGHT_COLOURS = {"amber": SP["amber"], "red": SP["red"], "holo": SP["holo"], "purple": SP["purple"],
                 "pink": SP["pink"], "neon": SP["neon"], "lamp": SP["lamp"], "fire": SP["fire"]}


def gd(v):
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, (list, tuple)):
        if len(v) == 2 and all(isinstance(x, int) for x in v):
            return "Vector2i(%d, %d)" % v
        return "[" + ", ".join(gd(x) for x in v) + "]"
    return str(v)


def build(tiles_dir: str, sprites_dir: str) -> dict:
    """Writes the tileset and the building sheet with its meta. Returns {tileset: regions}."""
    regions = save_sheet(lot_tiles(), os.path.join(tiles_dir, "space_lot.png"))
    floor = blank(TW * 4, TH)
    for i in range(4):
        floor.alpha_composite(tavern_floor(i), (i * TW, 0))
    floor.save(os.path.join(tiles_dir, "tavern_floor.png"))
    sheet = blank(BW * len(BUILDINGS), BH)
    lines = [
        "class_name LotArtMeta",
        "## GENERATED by art/lot_art.py (via art/make_slice.py): do not edit by hand. The Lot's buildings and",
        "## furniture: frame rect in the sheet, the feet anchor in the frame, and glow spots (relative to the",
        "## feet) with their colour.",
        "",
        'const PATH := "res://assets/sprites/lot_art.png"',
        "const FRAME := Vector2i(%d, %d)" % (BW, BH),
        "const ANCHOR := Vector2i(%d, %d)" % ANCHOR,
        "const LIGHT_COLORS := {%s}" % ", ".join('&"%s": Color8(%d, %d, %d)' % ((k,) + v) for k, v in LIGHT_COLOURS.items()),
        "const SPRITES := {",
    ]
    for i, (name, make) in enumerate(BUILDINGS.items()):
        b = make()
        sheet.alpha_composite(b.img, (i * BW, 0))
        lights = "[%s]" % ", ".join('[Vector2i(%d, %d), &"%s"]' % l for l in b.lights)
        lines.append('\t&"%s": {"rect": Rect2i(%d, 0, %d, %d), "lights": %s},' % (name, i * BW, BW, BH, lights))
    lines += ["}", ""]
    sheet.save(os.path.join(sprites_dir, "lot_art.png"))
    with open(os.path.join(sprites_dir, "lot_art_meta.gd"), "w", newline="\n") as f:
        f.write("\n".join(lines))
    return {"space_lot": regions}
