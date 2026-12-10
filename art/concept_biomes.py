#!/usr/bin/env python3
"""Biome concept mockups for M6: The Cubicle Farm, Hollowmere Manor and The Ossuary Set.

These are *concept* renders for docs/ART_DIRECTION.md, not game assets. They reuse the Sewers tile geometry and
helpers from make_slice.py (32x16 iso tiles, 24 px walls, 6 px front-edge walls, 1 px coloured outline), so the
tile painters here can be lifted into make_slice.py when a biome's tileset is made for real.

    py art\\concept_biomes.py        # writes docs/art/biomes/*.png

Per biome it writes a mockup (a 640x360 frame scaled 3x, with lighting, particles, broadcast overlay, chyron and
a stand-in HUD) and a concept board (palette ramps, tiles, props, cast, impact FX and the dial sheet). The Sewers
mockup uses the real game tiles, for comparison.
"""
from __future__ import annotations

import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_slice as ms  # noqa: E402
from make_slice import LOW_H, TH, TW, WALL_H, blank, disc, h32, hexc, in_diamond, mix, put, scale  # noqa: E402

OUT = os.path.join(ms.ROOT, "docs", "art", "biomes")
W, H, UP = 640, 360, 3
SKIP = 0  # sprite canvases: transparent


def A(c, a=255):
    return (c[0], c[1], c[2], a)


def font(name, size):
    for n in (name, "segoeui.ttf"):
        try:
            return ImageFont.truetype(os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts", n), size)
        except OSError:
            pass
    return ImageFont.load_default()


def hx(s):
    return {k: hexc(v) for k, v in s.items()}


# --- Tile builders (same geometry as make_slice.floor_tile / block_tile) --------------------------

def uv(x, y):
    """Diamond-local square coordinates: u runs top->right edge, v left->top edge; both 0..1."""
    return (x + 0.5) / TW + (y + 0.5) / TH - 0.5, (x + 0.5) / TW - (y + 0.5) / TH + 0.5


def diamond(fn):
    img = blank(TW, TH)
    px = img.load()
    for y in range(TH):
        for x in range(TW):
            if in_diamond(x, y) <= 1.0:
                px[x, y] = A(fn(x, y, *uv(x, y)))
    return img


def block(height, cap, face, shade=0.8):
    w, h = TW, TH + height
    img = blank(w, h)
    px = img.load()
    half = TH // 2
    for y in range(h):
        for x in range(w):
            if in_diamond(x, y, cy=half) <= 1.0:
                px[x, y] = A(cap(x, y))
                continue
            left = x < w // 2
            edge = half + (x * 0.5 if left else (w - x) * 0.5)
            if not (edge <= y + 0.5 < edge + height):
                continue
            vy = y + 0.5 - edge
            u = x if left else w - 1 - x
            c = face(u, vy, left)
            px[x, y] = A(c if left else scale(c, shade))
    return img


def noise_cap(base, hi, lo, salt=21):
    def cap(x, y):
        n = h32(x // 3, y // 2, salt) % 9
        return hi if n == 0 else (lo if n == 1 else base)
    return cap


# --- Sprite canvas -------------------------------------------------------------------------------

def P(cx, cy, ix, iy, z=0.0):
    """Iso point: ix runs down-right, iy down-left, z up. A full tile is ix, iy in -8..8."""
    return (cx + ix - iy, cy + (ix + iy) / 2 - z)


class Spr:
    def __init__(self, w=48, h=64, ax=24, ay=56):
        self.img, self.em = blank(w, h), blank(w, h)
        self.ax, self.ay = ax, ay
        self.d, self.de = ImageDraw.Draw(self.img), ImageDraw.Draw(self.em)
        self.lights = []  # (dx, dy, radius, (r, g, b), intensity) relative to the anchor

    def box(self, sx, sy, hz, top, left, right, z0=0, ox=0, oy=0):
        bx, by = P(self.ax, self.ay, ox, oy)

        def p(ix, iy, z):
            return P(bx, by, ix, iy, z + z0)
        self.d.polygon([p(-sx, sy, 0), p(sx, sy, 0), p(sx, sy, hz), p(-sx, sy, hz)], fill=A(left))
        self.d.polygon([p(sx, -sy, 0), p(sx, sy, 0), p(sx, sy, hz), p(sx, -sy, hz)], fill=A(right))
        self.d.polygon([p(-sx, -sy, hz), p(sx, -sy, hz), p(sx, sy, hz), p(-sx, sy, hz)], fill=A(top))
        return p

    def poly(self, pts, c, glow=False):
        self.d.polygon(pts, fill=A(c))
        if glow:
            self.de.polygon(pts, fill=A(c))

    def rect(self, x0, y0, x1, y1, c, glow=False):
        self.d.rectangle((x0, y0, x1, y1), fill=A(c))
        if glow:
            self.de.rectangle((x0, y0, x1, y1), fill=A(c))

    def dot(self, x, y, c, glow=False):
        put(self.img, x, y, c)
        if glow:
            put(self.em, x, y, c)

    def ell(self, x0, y0, x1, y1, c, glow=False):
        self.d.ellipse((x0, y0, x1, y1), fill=A(c))
        if glow:
            self.de.ellipse((x0, y0, x1, y1), fill=A(c))

    def line(self, pts, c, width=1):
        self.d.line(pts, fill=A(c), width=width)

    def flame(self, x, y, pal, tall=2):
        """A 2 px candle flame whose base sits at (x, y)."""
        self.rect(x, y - tall, x + 1, y - 1, pal["flame"], True)
        self.dot(x, y - tall - 1, pal["flame_hi"], True)
        self.dot(x + 1, y - 1, pal["flame_o"], True)

    def done(self, rim=None, outline=True):
        if outline:
            base = self.img
            out = ms.outline(base)
            if rim:
                src, dst = base.load(), out.load()
                for y in range(out.height):
                    for x in range(out.width):
                        if src[x, y][3] == 0 and dst[x, y][3]:
                            dst[x, y] = A(mix(dst[x, y][:3], rim, 0.55))
            self.img = out
        return self


def sheet_frame(name, row=0, col=0):
    img = Image.open(os.path.join(ms.SPRITES, name + ".png")).convert("RGBA")
    return img.crop((col * 32, row * 32, col * 32 + 32, row * 32 + 32))


def actor_spr(frame: Image.Image, flip=False):
    s = Spr(32, 32, 16, 29)
    s.img = frame.transpose(Image.FLIP_LEFT_RIGHT) if flip else frame
    return s


# --- Shared flame palette ------------------------------------------------------------------------

FLAME = hx({"flame": "ffd36b", "flame_hi": "fff6c4", "flame_o": "ff9a3c", "wax": "f0e3c2", "wax_lo": "cbbb94"})
WARM = (1.0, 0.72, 0.42)


# ==================================================================================================
# The Cubicle Farm (Velocorp, layout open_plan)
# ==================================================================================================

CU = hx({
    "carpet": "4d5563", "carpet_hi": "5a6372", "carpet_lo": "424956", "fleck": "6d7890", "seam": "353b46",
    "coffee": "5e4632", "coffee_lo": "45321f",
    "dry": "c6bb9e", "dry_hi": "d6cdb3", "dry_lo": "a99e82", "dry_dk": "8c8268", "base": "3d3a36",
    "cap": "5e5a54", "cap_hi": "6c6861", "cap_lo": "4d4a45",
    "fabric": "56677d", "fabric_hi": "64778f", "fabric_lo": "47566a", "trim": "b3b8c0", "trim_lo": "858b94",
    "white": "f2f2ee", "red": "d9493e", "blue": "3b6fd1", "green": "3f9a5c",
    "poster": "1f3557", "poster_y": "f2c14e",
    "vent": "8e9096", "vent_dk": "55575d",
    "void": "0b0e18", "cable": "26304d", "cable_hi": "36436b", "led_g": "63f08a", "led_r": "ff5a4f",
    "case": "d8d2c0", "case_hi": "e8e3d4", "case_lo": "aca592", "screen": "5fb4ff", "screen_hi": "b8e2ff",
    "desk": "9a7b55", "desk_hi": "b39168", "desk_lo": "7a5f40", "metal": "4a4d55", "metal_hi": "6a6e78",
    "chair": "2f3440", "chair_hi": "414858", "pot": "c46a3c", "pot_lo": "9a4e2a", "leaf": "3f8a4a",
    "leaf_hi": "6cbf5a", "leaf_lo": "2c6436", "water": "8fd0ff", "water_hi": "d0eeff",
    "copier": "dcd8ce", "copier_hi": "ecebe4", "copier_lo": "a8a49a", "copier_dk": "5e5c58",
    "orange": "ff8a2a", "vblue": "2f6bff", "tape": "e8c547",
})


def cu_floor(variant):
    def fn(x, y, u, v):
        if u < 0.045 or v < 0.045:
            return CU["seam"]
        # Carpet tiles are laid quarter-turned, so A and B have the pile at right angles: random
        # placement makes the classic office checkerboard.
        pile = v if variant != 1 else u
        c = CU["carpet"] if int(pile * 11) % 2 else mix(CU["carpet"], CU["carpet_lo"], 0.6)
        n = h32(x, y, 5 + variant) % 17
        if n == 0:
            c = CU["fleck"]
        elif n == 1:
            c = CU["carpet_hi"]
        if variant == 2:
            d = ((u - 0.6) ** 2 + (v - 0.38) ** 2) ** 0.5
            if d < 0.15:
                c = CU["coffee_lo"] if d > 0.12 else mix(c, CU["coffee"], 0.75)
            elif ((u - 0.33) ** 2 + (v - 0.62) ** 2) ** 0.5 < 0.04:
                c = CU["coffee"]
        return c
    return diamond(fn)


def cu_pit():
    def fn(x, y, u, v):
        c = CU["void"]
        k = v * 5 + 0.08 * math.sin(u * 13 + v * 3)
        if abs(k - round(k)) < 0.07:
            c = CU["cable_hi"] if h32(x, y, 2) % 3 == 0 else CU["cable"]
        n = h32(x, y, 9) % 71
        if n == 0:
            c = CU["led_g"]
        elif n == 1:
            c = CU["led_r"]
        return c
    return diamond(fn)


CU_WALLS = ("plain", "whiteboard", "poster", "vent")


def cu_face(variant, height):
    def face(u, vy, left):
        c = CU["dry"] if h32(u, int(vy), 3) % 11 else CU["dry_lo"]
        if vy < 1:
            c = CU["dry_hi"]
        if vy > height - 3.5:
            c = CU["base"] if vy > height - 3 else CU["dry_dk"]
        if height <= 10:
            return c
        if variant == "whiteboard" and 2 <= u <= 13 and 4 <= vy < 15:
            if u in (2, 13) or vy < 5 or vy >= 14:
                return CU["trim_lo"]
            c = CU["white"]
            row = int(vy) - 5
            if row in (1, 3) and 4 <= u <= 11 and h32(u, row, 7) % 4:
                c = (CU["blue"], CU["red"])[row == 3]
            if row in (5, 6, 7) and u in (5, 7, 9, 11) and row >= 8 - (u - 3) // 2:
                c = CU["green"]
        elif variant == "poster" and 4 <= u <= 11 and 3 <= vy < 15:
            c = CU["poster"]
            if u in (4, 11) or vy < 4 or vy >= 14:
                c = CU["trim"]
            elif 6 <= vy < 11 and abs(u - 7.5) <= (vy - 6) * 0.9:
                c = CU["poster_y"] if vy > 7 else CU["white"]
            elif vy >= 12 and 5 <= u <= 10:
                c = CU["white"] if u % 2 else CU["poster"]
        elif variant == "vent" and 3 <= u <= 11 and 2 <= vy < 7:
            c = CU["vent"] if int(vy) % 2 else CU["vent_dk"]
            if 12 <= vy < 18:
                pass
        if variant == "vent" and 11 <= u <= 14 and 9 <= vy < 15:
            # A water stain under the vent, ringed.
            d = ((u - 12.5) ** 2 + (vy - 12) ** 2) ** 0.5
            if d < 3:
                c = mix(c, CU["coffee"], 0.35 if d < 2.2 else 0.6)
        return c
    return face


PART_H = 16  # partitions are shoulder height: lower than the 24 px walls


def cu_part_face(u, vy, left):
    """The cubicle partition: fabric panels in aluminium trim."""
    if vy < 2 or u in (0, 15) or u == 8:
        return CU["trim"] if vy < 1 or u != 8 else CU["trim_lo"]
    if vy > PART_H - 2:
        return CU["metal"]
    c = CU["fabric"] if (u + int(vy)) % 2 else CU["fabric_lo"]
    if 3 <= u <= 6 and 4 <= vy < 9:
        c = CU["white"] if not (u == 5 and vy < 7) else CU["red"]  # a pinned memo
    return c


def cu_part_cap(x, y):
    return CU["trim"] if in_diamond(x, y, cy=TH // 2) > 0.72 else CU["fabric_lo"]


def cubicle_tiles():
    walls = [block(WALL_H, noise_cap(CU["cap"], CU["cap_hi"], CU["cap_lo"]), cu_face(v, WALL_H)) for v in CU_WALLS]
    return {
        "floor": [cu_floor(0), cu_floor(1), cu_floor(2)],
        "pit": cu_pit(),
        "wall": walls,
        "low": block(LOW_H, noise_cap(CU["cap"], CU["cap_hi"], CU["cap_lo"]), cu_face("plain", LOW_H)),
        "inner": block(PART_H, cu_part_cap, cu_part_face),
    }


def cu_desk():
    s = Spr()
    s.box(11, 7, 10, CU["desk_hi"], CU["desk"], CU["desk_lo"])
    # Modesty panel shadow and the CRT, which faces the camera.
    p = s.box(5, 4, 9, CU["case_hi"], CU["case"], CU["case_lo"], z0=10, ox=-3, oy=-1)
    s.poly([p(-3.5, 4, 1.5), p(3.5, 4, 1.5), p(3.5, 4, 7.5), p(-3.5, 4, 7.5)], CU["screen"], glow=True)
    s.poly([p(-2.5, 4, 5.5), p(0.5, 4, 5.5), p(0.5, 4, 6.5), p(-2.5, 4, 6.5)], CU["screen_hi"], glow=True)
    s.box(4, 2, 1, CU["metal_hi"], CU["metal"], CU["metal"], z0=10, ox=3, oy=5)
    s.box(1, 1, 3, CU["white"], CU["red"], CU["red"], z0=10, ox=8, oy=-1)  # mug
    s.lights.append((-4, -20, 30, (0.45, 0.7, 1.0), 0.35))
    return s.done()


def cu_chair():
    s = Spr()
    for dx, dy in ((-6, 2), (6, 2), (0, 4), (-4, -2), (4, -2)):
        s.line([(24, 55), (24 + dx, 55 + dy // 2)], CU["metal"])
    s.rect(23, 46, 24, 55, CU["metal"])
    s.box(4, 4, 2, CU["chair_hi"], CU["chair"], CU["chair"], z0=9)
    s.box(4, 1, 9, CU["chair_hi"], CU["chair"], CU["chair"], z0=11, ox=0, oy=-4)
    return s.done()


def cu_plant():
    s = Spr()
    s.box(3.5, 3.5, 6, CU["pot"], CU["pot"], CU["pot_lo"])
    for (x, y, r, c) in ((24, 40, 5, CU["leaf_lo"]), (20, 44, 4, CU["leaf"]), (28, 43, 4, CU["leaf"]),
                         (24, 34, 4, CU["leaf"]), (21, 38, 3, CU["leaf_hi"]), (27, 37, 2.5, CU["leaf_hi"])):
        disc(s.img, x, y, r, c)
    return s.done()


def cu_cooler():
    s = Spr()
    p = s.box(4, 4, 14, CU["copier_hi"], CU["copier"], CU["copier_lo"])
    s.poly([p(-1, 4, 7), p(1, 4, 7), p(1, 4, 9), p(-1, 4, 9)], CU["vblue"])
    disc(s.img, 24, 36, 4.5, CU["water"])
    s.rect(22, 33, 23, 35, CU["water_hi"])
    s.rect(23, 39, 25, 41, CU["water"])
    return s.done()


def cu_copier():
    s = Spr()
    p = s.box(9, 6, 11, CU["copier_hi"], CU["copier"], CU["copier_lo"])
    s.box(8, 5, 2, CU["copier_dk"], CU["copier_lo"], CU["copier_dk"], z0=11)
    s.poly([p(-6, 6, 4), p(6, 6, 4), p(6, 6, 5), p(-6, 6, 5)], CU["copier_lo"])
    s.poly([p(9, -4, 3), p(9, 2, 3), p(9, 2, 6), p(9, -4, 6)], CU["white"])  # paper tray
    x, y = p(5, 6, 9)
    s.dot(int(x), int(y), CU["led_g"], True)
    return s.done()


def cu_cabinet():
    s = Spr()
    p = s.box(5, 4, 19, CU["metal_hi"], CU["vent"], CU["vent_dk"])
    for z in (6, 12):
        s.line([p(-5, 4, z), p(5, 4, z)], CU["metal"])
    for z in (3, 9, 15):
        x, y = p(0, 4, z)
        s.rect(int(x) - 1, int(y), int(x), int(y), CU["metal"])
    return s.done()


def middle_manager(windup=False):
    s = Spr(32, 32, 16, 29)
    sk, sk_lo = hexc("e0b089"), hexc("c08c66")
    shirt, shirt_lo = hexc("e9e6dc"), hexc("c4c0b2")
    tie, tie_lo = hexc("c0392b"), hexc("8e2a20")
    pants, pants_lo, shoe = hexc("4b505c"), hexc("3a3e48"), hexc("2a2220")
    s.rect(12, 22, 14, 27, pants)
    s.rect(17, 22, 19, 27, pants_lo)
    s.rect(11, 28, 14, 28, shoe)
    s.rect(17, 28, 20, 28, shoe)
    s.rect(10, 12, 21, 21, shirt)
    s.rect(9, 16, 22, 20, shirt)
    s.rect(19, 12, 22, 20, shirt_lo)
    s.rect(10, 21, 21, 21, hexc("2a2a30"))
    s.rect(15, 12, 16, 19, tie)
    s.dot(15, 20, tie_lo)
    s.dot(16, 12, tie_lo)
    s.rect(7, 13, 8, 19, shirt_lo)
    s.rect(7, 20, 8, 21, sk)
    if windup:  # clipboard raised overhead
        s.rect(22, 6, 24, 12, shirt)
        s.rect(21, 1, 28, 6, hexc("b08f66"))
        s.rect(22, 2, 27, 5, hexc("f2f2ee"))
        s.rect(23, 7, 24, 8, sk)
    else:
        s.rect(22, 13, 24, 17, shirt)
        s.rect(22, 17, 26, 18, shirt)
        s.rect(26, 17, 27, 18, sk)
        s.rect(25, 12, 29, 19, hexc("b08f66"))
        s.rect(26, 13, 28, 18, hexc("f2f2ee"))
        s.dot(27, 12, hexc("6b6b70"))
    s.rect(15, 11, 16, 11, sk_lo)
    disc(s.img, 16, 7, 4.5, sk)
    s.rect(12, 2, 20, 3, hexc("6b5a48"))
    for y in (5, 6, 7, 8):
        s.dot(11, y, hexc("6b5a48"))
        s.dot(21, y, hexc("6b5a48"))
    for x in (13, 14, 15, 17, 18, 19):
        s.dot(x, 7, hexc("2a2a30"))
    s.dot(14, 8, hexc("9ad0ff"))
    s.dot(18, 8, hexc("9ad0ff"))
    s.rect(15, 10, 17, 10, sk_lo)
    return s.done(rim=hexc("ff4a6a"))


# ==================================================================================================
# Hollowmere Manor (Gravemark, layout manor)
# ==================================================================================================

MA = hx({
    "wood": "5a3a28", "wood_hi": "6e4a33", "wood_lo": "4a2f20", "wood_dk": "33201a", "gap": "22150f",
    "burg": "6e1f2e", "burg_hi": "8a2a3c", "burg_lo": "4e1522", "gold": "c9a24a", "gold_hi": "ead07a",
    "gold_lo": "8f6f2c", "paper": "4f1a27", "paper_hi": "65243a", "panel": "4a2c20", "panel_hi": "6a4030",
    "panel_lo": "38211a", "crown": "2f1d18", "cap": "3b2722", "cap_hi": "4a332c", "cap_lo": "2e1e1a",
    "glass": "33416e", "glass_hi": "7d8fd0", "moon": "c8c8ff", "ivory": "efe6d2", "ivory_lo": "c9bea4",
    "void": "0a0610", "dust": "1d1428", "sheet": "d8d4ca", "sheet_lo": "aaa499", "marble": "d8d4cc",
    "marble_lo": "a9a49a", "skin": "e6d3c0", "paint": "1e1a2a",
})


def ma_floor(variant):
    def fn(x, y, u, v):
        rows = 6
        j = int(v * rows)
        fv = v * rows - j
        if fv < 0.14:
            return MA["gap"]
        off = (j % 2) * 0.25 + (h32(j, 0, 3) % 3) * 0.08
        k = (u + off) / 0.5
        i = int(k)
        if k - i < 0.05:
            return MA["gap"]
        tone = h32(i, j, 11 + variant) % 5
        c = (MA["wood"], MA["wood_hi"], MA["wood_lo"], MA["wood"], MA["wood_lo"])[tone]
        if h32(x, y, 4) % 23 == 0:
            c = MA["wood_dk"]
        if variant == 1 and ((u - 0.5) ** 2 + (v - 0.5) ** 2) < 0.06 and h32(x, y, 8) % 3:
            c = mix(c, MA["ivory_lo"], 0.18)  # scuffed by a century of pacing
        if variant == 2 and h32(x // 2, y, 6) % 19 == 0:
            c = MA["burg_hi"]  # a rose petal; the props department buys them by the sack
        return c
    return diamond(fn)


def ma_pit():
    def fn(x, y, u, v):
        c = MA["void"]
        if h32(x // 2, y, 7) % 19 == 0:
            c = MA["dust"]
        return c
    return diamond(fn)


MA_WALLS = ("plain", "portrait", "sconce", "window")


def ma_face(variant, height):
    def face(u, vy, left):
        if height <= 10:
            if vy < 1:
                return MA["panel_hi"]
            return MA["crown"] if vy > height - 1.5 else (MA["panel"] if 2 <= u % 8 <= 6 else MA["panel_lo"])
        if vy < 2:
            return MA["crown"] if vy < 1 else MA["gold_lo"]
        if vy >= 14:
            if vy < 15:
                return MA["panel_hi"]
            if vy > height - 1.5:
                return MA["crown"]
            inset = 2 <= u % 8 <= 6 and 16.5 <= vy < 21.5
            c = MA["panel"] if inset else MA["panel_lo"]
            if inset and (u % 8 == 2 or vy < 17.5):
                c = MA["panel_hi"]
            return c
        # Damask wallpaper: a small lattice of diamonds with a gold fleck at each centre.
        mu, mv = u % 6 - 2.5, (vy - 2) % 6 - 2.5
        c = MA["paper"]
        if abs(mu) + abs(mv) < 1.6:
            c = MA["paper_hi"]
        if abs(mu) < 0.6 and abs(mv) < 0.6:
            c = MA["gold_lo"]
        if variant == "portrait" and 3 <= u <= 12 and 3 <= vy < 13:
            if u in (3, 12) or vy < 4 or vy >= 12:
                c = MA["gold"] if (u + int(vy)) % 3 else MA["gold_hi"]
            else:
                c = MA["paint"]
                if ((u - 7.5) ** 2 + ((vy - 7) * 1.2) ** 2) < 5:
                    c = MA["skin"]
                if int(vy) == 6 and u in (7, 9):
                    c = MA["paint"]  # the eyes, which follow you
                if vy >= 9.5 and abs(u - 7.5) < 3:
                    c = MA["burg_lo"]
        elif variant == "sconce":
            if 7 <= u <= 8 and 9 <= vy < 11:
                c = MA["gold"]
            elif 7 <= u <= 8 and 5 <= vy < 9:
                c = FLAME["wax"] if u == 7 else FLAME["wax_lo"]
            elif 7 <= u <= 8 and 3 <= vy < 5:
                c = FLAME["flame"] if vy >= 4 else FLAME["flame_hi"]
            else:
                d = ((u - 7.5) ** 2 + (vy - 5) ** 2) ** 0.5
                if d < 6:
                    c = mix(c, hexc("b0603a"), 0.45 * (1 - d / 6))
        elif variant == "window" and 4 <= u <= 11 and 2 <= vy < 14:
            if u in (4, 11) or vy >= 13 or (vy < 4 and abs(u - 7.5) > (vy - 1) * 1.8):
                c = MA["crown"]
            elif u in (7, 8) or int(vy) == 8:
                c = MA["crown"]
            else:
                c = MA["glass_hi"] if (u + int(vy)) % 5 == 0 or (u < 7 and vy < 7) else MA["glass"]
        if variant == "window" and u in (2, 3, 12, 13) and 2 <= vy < 14:
            c = MA["burg"] if u in (3, 12) else MA["burg_lo"]  # curtains
        return c
    return face


def manor_tiles():
    cap = noise_cap(MA["cap"], MA["cap_hi"], MA["cap_lo"])
    return {
        "floor": [ma_floor(0), ma_floor(1), ma_floor(2)],
        "pit": ma_pit(),
        "wall": [block(WALL_H, cap, ma_face(v, WALL_H)) for v in MA_WALLS],
        "low": block(LOW_H, cap, ma_face("plain", LOW_H)),
    }


def ma_candelabra():
    s = Spr()
    s.box(3, 3, 2, MA["gold_hi"], MA["gold"], MA["gold_lo"])
    s.rect(23, 32, 24, 54, MA["gold"])
    s.dot(24, 40, MA["gold_lo"])
    s.rect(17, 34, 30, 34, MA["gold"])
    s.rect(17, 33, 18, 33, MA["gold_lo"])
    s.rect(29, 33, 30, 33, MA["gold_lo"])
    for (x, top) in ((17, 28), (23, 25), (29, 28)):
        s.rect(x, top, x + 1, 32 if x != 23 else 31, FLAME["wax"])
        s.flame(x, top, FLAME)
    s.lights.append((0, -26, 90, WARM, 0.95))
    return s.done()


def ma_clock():
    s = Spr(48, 72, 24, 64)
    p = s.box(5, 4, 34, MA["wood_hi"], MA["wood"], MA["wood_lo"])
    s.box(6, 5, 3, MA["wood_hi"], MA["wood_dk"], MA["wood_dk"], z0=34)
    cx, cy = p(0, 4, 28)
    s.ell(cx - 4, cy - 4, cx + 3, cy + 3, MA["ivory"])
    s.line([(cx, cy), (cx, cy - 3)], MA["paint"])
    s.line([(cx, cy), (cx + 2, cy)], MA["paint"])
    s.poly([p(-2, 4, 6), p(2, 4, 6), p(2, 4, 20), p(-2, 4, 20)], MA["wood_dk"])
    gx, gy = p(0, 4, 9)
    disc(s.img, gx, gy, 1.5, MA["gold"])
    return s.done()


def ma_armchair():
    s = Spr()
    s.box(7, 6, 7, MA["burg_hi"], MA["burg"], MA["burg_lo"])
    s.box(7, 1.5, 14, MA["burg_hi"], MA["burg"], MA["burg_lo"], z0=0, oy=-6)
    s.box(1.5, 6, 11, MA["burg_hi"], MA["burg"], MA["burg_lo"], ox=-6)
    s.box(1.5, 6, 11, MA["burg_hi"], MA["burg"], MA["burg_lo"], ox=6)
    return s.done()


def ma_sheet():
    s = Spr()
    s.ell(12, 38, 36, 60, MA["sheet_lo"])
    s.ell(12, 34, 34, 56, MA["sheet"])
    s.ell(16, 26, 30, 42, MA["sheet"])
    s.line([(20, 42), (18, 56)], MA["sheet_lo"])
    s.line([(28, 40), (30, 55)], MA["sheet_lo"])
    s.line([(14, 50), (34, 50)], MA["sheet_lo"])
    return s.done()


def ma_bust():
    s = Spr(48, 72, 24, 64)
    s.box(4, 4, 16, MA["marble"], MA["marble"], MA["marble_lo"])
    s.ell(17, 38, 31, 46, MA["marble_lo"])
    s.ell(19, 28, 29, 40, MA["marble"])
    s.rect(22, 33, 23, 33, MA["marble_lo"])
    return s.done()


def period_footman(windup=False):
    s = Spr(32, 32, 16, 29)
    wig, wig_lo = hexc("e8e6f0"), hexc("b8b6c8")
    skin, skin_lo = hexc("f0cfb8"), hexc("cfa58a")
    coat, coat_lo = hexc("2b3f6e"), hexc("1f2d52")
    gold, cream, shoe = hexc("d4af37"), hexc("efe6d2"), hexc("1a1a22")
    s.rect(12, 23, 14, 27, hexc("ece8f0"))
    s.rect(17, 23, 19, 27, hexc("c9c4d2"))
    s.rect(11, 28, 14, 28, shoe)
    s.rect(17, 28, 20, 28, shoe)
    s.dot(13, 28, gold)
    s.dot(18, 28, gold)
    s.rect(11, 20, 20, 22, cream)
    s.rect(10, 11, 21, 20, coat)
    s.rect(9, 18, 11, 24, coat_lo)
    s.rect(20, 18, 22, 24, coat_lo)
    s.rect(14, 12, 17, 19, cream)
    for y in (14, 16, 18):
        s.dot(15, y, gold)
    for y in range(12, 21):
        s.dot(13, y, gold)
        s.dot(18, y, gold)
    s.rect(14, 10, 17, 12, hexc("f8f6f0"))
    s.rect(8, 12, 9, 18, coat_lo)
    s.rect(8, 19, 9, 19, gold)
    s.rect(8, 20, 9, 21, skin)
    if windup:  # the polite bow before the lunge: rapier drawn back
        s.rect(21, 12, 23, 15, coat)
        s.rect(23, 15, 24, 16, skin)
        s.line([(24, 15), (31, 9)], hexc("d8dce4"))
    else:
        s.rect(21, 12, 23, 16, coat)
        s.rect(22, 15, 26, 16, coat)
        s.rect(26, 15, 26, 15, gold)
        s.rect(27, 15, 28, 16, skin)
        s.rect(24, 13, 31, 13, hexc("c0c4cc"))
        disc(s.img, 28, 11, 2, hexc("c0c4cc"))
        s.dot(27, 10, hexc("eef0f4"))
    disc(s.img, 16, 5, 5, wig)
    disc(s.img, 11, 7, 1.8, wig)
    disc(s.img, 21, 7, 1.8, wig)
    s.dot(11, 8, wig_lo)
    s.dot(21, 8, wig_lo)
    disc(s.img, 16, 7.5, 3.4, skin)
    s.dot(14, 7, hexc("2a2030"))
    s.dot(18, 7, hexc("2a2030"))
    s.dot(17, 8, skin_lo)
    s.rect(15, 10, 17, 10, skin_lo)
    return s.done(rim=hexc("c08cff"))


# ==================================================================================================
# The Ossuary Set (Gravemark, layout caverns)
# ==================================================================================================

OS = hx({
    "earth": "3d342d", "earth_lo": "2f2822", "stone": "57504a", "stone_hi": "6a6259", "stone_lo": "45403a",
    "grout": "231e1a", "bone": "e8dcc0", "bone_mid": "c9bb9a", "bone_lo": "9c8e72", "socket": "1c1612",
    "rock": "4e4842", "rock_hi": "625b53", "rock_lo": "3a3530", "rock_dk": "26221f",
    "niche": "17120f", "violet": "9f8cff", "violet_lo": "5b4aa8", "pit": "160a0a", "pit_hi": "2e1414",
    "coffin": "3a2418", "coffin_hi": "553624", "coffin_lo": "2a1a12", "brass": "b8873a",
    "steel": "8a8f99", "steel_lo": "5a5e66", "black": "1f1f24", "fuzz": "6e6a66", "fuzz_hi": "8a8580",
    "canvas": "24232a", "pine": "a88458", "pine_lo": "7d6040", "tape": "b9a7ff", "tape2": "ffb347",
})


def os_floor(variant):
    def fn(x, y, u, v):
        if variant == 2:
            # A grave slab: one stone with an engraved border.
            c = OS["stone_hi"] if h32(x, y, 3) % 13 == 0 else OS["stone"]
            if u < 0.06 or v < 0.06 or u > 0.94 or v > 0.94:
                return OS["grout"]
            if abs(u - 0.18) < 0.03 or abs(u - 0.82) < 0.03 or abs(v - 0.18) < 0.035 or abs(v - 0.82) < 0.035:
                if 0.15 < u < 0.85 and 0.15 < v < 0.85:
                    return OS["stone_lo"]
            return c
        # Uneven flagstones with packed earth in the joints.
        U, V = u * 2 + (0.18 if int(v * 2) % 2 else 0), v * 2
        fu, fv = U % 1.0, V % 1.0
        if fu < 0.1 or fv < 0.1:
            return OS["earth"] if h32(x, y, 2) % 4 else OS["earth_lo"]
        c = OS["stone"]
        t = h32(int(U), int(V), 5) % 3
        c = (OS["stone"], OS["stone_lo"], mix(OS["stone"], OS["stone_hi"], 0.5))[t]
        if fu < 0.18 or fv > 0.9:
            c = scale(c, 1.12)
        if h32(x, y, 9) % 29 == 0:
            c = OS["stone_hi"]
        if variant == 1 and h32(x // 2, y, 4) % 17 == 0:
            c = OS["bone_mid"] if h32(x, y, 1) % 2 else OS["bone"]  # bone chips
        return c
    return diamond(fn)


def os_pit():
    def fn(x, y, u, v):
        c = OS["pit"]
        n = h32(x // 2, y, 13) % 31
        if n == 0:
            c = OS["pit_hi"]
        elif n == 1:
            c = OS["bone_lo"]
        return c
    return diamond(fn)


OS_WALLS = ("rock", "skulls", "candles", "femurs")


def os_rock(u, vy, salt=0):
    n = h32(int(u) // 3 + salt, int(vy) // 3, 17) % 7
    c = (OS["rock"], OS["rock_hi"], OS["rock_lo"], OS["rock"], OS["rock_lo"], OS["rock"], OS["rock_dk"])[n]
    if h32(int(u), int(vy), 23) % 19 == 0:
        c = OS["rock_dk"]
    return c


def skull_px(lu, lv):
    """A 4x4 skull seen from the front; returns a colour or None."""
    rows = (".bb.", "bbbb", "s.s.", ".bb.")
    lu, lv = int(lu), int(lv)
    if not (0 <= lu < 4 and 0 <= lv < 4):
        return None
    ch = rows[lv][lu]
    if ch == "b":
        return OS["bone"] if lu < 2 else OS["bone_mid"]
    if ch == "s":
        return OS["socket"]
    return OS["bone_lo"]


def os_face(variant, height):
    def face(u, vy, left):
        c = os_rock(u, vy)
        if height <= 10:
            return c
        if variant == "skulls":
            for top in (3, 12):
                if top <= vy < top + 6 and 1 <= u <= 14:
                    c = OS["niche"]
                    sk = skull_px((u - 1) % 5, vy - top - 1.5) if (u - 1) % 5 < 4 else None
                    if sk:
                        c = sk
        elif variant == "candles" and 3 <= u <= 12 and 6 <= vy < 15:
            arch = vy < 8 and abs(u - 7.5) > (vy - 5) * 2.2
            if not arch:
                c = OS["niche"]
                for (cu, top) in ((5, 10), (8, 9), (10, 11)):
                    if cu <= u <= cu + 1 and top <= vy < 15:
                        c = FLAME["wax"] if u == cu else FLAME["wax_lo"]
                    if cu <= u <= cu + 1 and top - 2 <= vy < top:
                        c = FLAME["flame"] if vy >= top - 1 else FLAME["flame_hi"]
        if variant == "candles" and u in (5, 9) and 15 <= vy < 15 + (u % 4) * 2:
            c = FLAME["wax_lo"]  # wax runs down the face
        elif variant == "femurs" and 2 <= vy < 20:
            k = (vy - 2) % 3
            if k < 2:
                c = OS["bone_mid"] if k < 1 else OS["bone_lo"]
                if (u + int((vy - 2) // 3) * 3) % 8 in (0, 7):
                    c = OS["bone"]  # the knobbly ends
            else:
                c = OS["niche"]
        return c
    return face


def os_cap(x, y):
    c = os_rock(x, y * 2, 40)
    if h32(x, y, 77) % 31 == 0:
        c = OS["bone_mid"]
    return c


def ossuary_tiles():
    return {
        "floor": [os_floor(0), os_floor(1), os_floor(2)],
        "pit": os_pit(),
        "wall": [block(WALL_H, os_cap, os_face(v, WALL_H)) for v in OS_WALLS],
        "low": block(LOW_H, os_cap, os_face("rock", LOW_H)),
    }


def os_candles():
    s = Spr()
    s.ell(12, 50, 36, 60, FLAME["wax_lo"])
    s.ell(14, 51, 34, 58, FLAME["wax"])
    for (dx, dy, hgt) in ((-8, 1, 6), (-3, -2, 11), (2, -1, 8), (7, 2, 4), (-1, 3, 5), (5, -3, 13)):
        x, y = 24 + dx, 56 + dy // 2 - 1
        s.rect(x, y - hgt, x + 1, y, FLAME["wax"])
        s.dot(x + 1, y - hgt + 1, FLAME["wax_lo"])
        s.flame(x, y - hgt, FLAME)
    s.lights.append((0, -10, 80, WARM, 0.95))
    return s.done()


def os_coffin():
    s = Spr()
    p = s.box(11, 4.5, 6, OS["coffin_hi"], OS["coffin"], OS["coffin_lo"])
    s.line([p(-11, 0, 6), p(11, 0, 6)], OS["coffin_lo"])
    for ix in (-6, 0, 6):
        x, y = p(ix, 4.5, 3)
        s.dot(int(x), int(y), OS["brass"])
    return s.done()


def os_sarcophagus():
    s = Spr()
    s.box(11, 6, 9, OS["stone_hi"], OS["stone"], OS["stone_lo"])
    p = s.box(12, 7, 2, OS["stone_hi"], OS["stone_hi"], OS["stone"], z0=9)
    s.line([p(-8, 0, 2), p(8, 0, 2)], OS["stone_lo"])
    s.line([p(-4, -4, 2), p(-4, 4, 2)], OS["stone_lo"])
    return s.done()


def os_skulls():
    s = Spr()
    for (x, y) in ((14, 52), (19, 53), (24, 54), (29, 53), (34, 52), (17, 48), (22, 49), (27, 49), (32, 48),
                   (20, 44), (25, 45), (30, 44), (24, 40)):
        disc(s.img, x, y, 2.6, OS["bone"] if (x + y) % 3 else OS["bone_mid"])
        s.dot(x - 1, y, OS["socket"])
        s.dot(x + 1, y, OS["socket"])
    return s.done()


def os_boom():
    s = Spr(64, 72, 40, 64)
    for dx in (-7, 0, 7):
        s.line([(40, 50), (40 + dx, 64 if dx else 62)], OS["steel_lo"])
    s.rect(39, 20, 40, 52, OS["steel"])
    s.line([(40, 22), (8, 10)], OS["steel"], 1)
    s.ell(2, 7, 13, 13, OS["fuzz"])
    s.rect(4, 8, 9, 9, OS["fuzz_hi"])
    s.line([(12, 12), (14, 30), (40, 45)], OS["black"])
    return s.done()


def os_chair():
    s = Spr()
    s.line([(17, 56), (31, 44)], OS["pine"], 2)
    s.line([(31, 56), (17, 44)], OS["pine_lo"], 2)
    s.box(8, 5, 1, OS["canvas"], OS["canvas"], OS["canvas"], z0=12)
    s.rect(16, 28, 17, 46, OS["pine"])
    s.rect(30, 30, 31, 47, OS["pine_lo"])
    s.poly([(16, 28), (31, 30), (31, 37), (16, 35)], OS["canvas"])
    s.line([(19, 32), (27, 33)], OS["violet"])  # the name stencil, illegible as intended
    return s.done()


def candle_acolyte(windup=False):
    s = Spr(32, 32, 16, 29)
    robe, robe_lo, robe_hi = hexc("3b2b24"), hexc("281d18"), hexc("4d3a30")
    s.poly([(11, 10), (21, 10), (24, 29), (8, 29)], robe)
    s.poly([(18, 10), (21, 10), (24, 29), (20, 29)], robe_lo)
    s.line([(13, 19), (12, 28)], robe_lo)
    s.line([(17, 21), (17, 28)], robe_lo)
    disc(s.img, 16, 9, 5, robe_hi)
    s.poly([(12, 7), (16, 2), (20, 7)], robe_hi)
    disc(s.img, 16, 10, 2.6, hexc("120c0a"))
    s.dot(15, 10, hexc("ffb84d"), True)
    s.dot(17, 10, hexc("ffb84d"), True)
    s.rect(11, 18, 21, 18, OS["brass"])
    s.rect(17, 19, 17, 21, OS["brass"])
    if windup:  # wax drawn back for the fling, flame flaring
        s.rect(20, 11, 23, 14, robe_hi)
        s.rect(22, 6, 23, 10, FLAME["wax"])
        s.rect(21, 2, 24, 5, FLAME["flame"], True)
        s.dot(22, 1, FLAME["flame_hi"], True)
    else:
        s.rect(13, 15, 19, 17, robe_hi)
        s.rect(15, 12, 16, 15, FLAME["wax"])
        s.flame(15, 12, FLAME)
    s.lights.append((0, -16, 48, WARM, 0.75))
    return s.done(rim=hexc("c08cff"))


# ==================================================================================================
# The Sewers (reference, real game tiles)
# ==================================================================================================

SE = hx({"cone": "ff7a1a", "cone_lo": "c25a10", "white": "f2f2ee", "crate": "8a6440", "crate_hi": "a27a52",
         "crate_lo": "6a4a2e", "barrel": "4f6b34", "barrel_hi": "6f8f3e", "barrel_lo": "3a5026"})


def sewer_tiles():
    sheet = Image.open(os.path.join(ms.TILES, "sewers.png")).convert("RGBA")
    t = [sheet.crop((i * TW, 0, i * TW + TW, TH + WALL_H)) for i in range(9)]
    return {
        "floor": [x.crop((0, 0, TW, TH)) for x in t[0:3]],
        "pit": t[3].crop((0, 0, TW, TH)),
        "wall": [t[4]] + t[6:9],
        "low": t[5].crop((0, 0, TW, TH + LOW_H)),
    }


def se_cone():
    s = Spr()
    s.box(4, 4, 1, SE["cone_lo"], SE["cone_lo"], SE["cone_lo"])
    s.poly([(24, 40), (20, 55), (28, 55)], SE["cone"])
    s.poly([(22, 47), (26, 47), (27, 50), (21, 50)], SE["white"])
    return s.done()


def se_crate():
    s = Spr()
    p = s.box(7, 7, 11, SE["crate_hi"], SE["crate"], SE["crate_lo"])
    s.line([p(-7, 7, 0), p(7, 7, 11)], SE["crate_lo"])
    return s.done()


def se_barrel():
    s = Spr()
    s.ell(16, 50, 32, 58, SE["barrel_lo"])
    s.rect(16, 38, 32, 54, SE["barrel"])
    s.rect(28, 38, 32, 54, SE["barrel_lo"])
    s.ell(16, 34, 32, 42, SE["barrel_hi"])
    s.ell(19, 36, 29, 40, hexc("7fbf3a"), True)
    s.rect(16, 44, 32, 45, SE["barrel_lo"])
    return s.done()


def se_lamp():
    s = Spr()
    for dx in (-5, 0, 5):
        s.line([(24, 42), (24 + dx, 56)], hexc("2a2f35"))
    s.rect(23, 20, 24, 44, hexc("2a2f35"))
    s.rect(20, 16, 28, 21, hexc("e8c547"))
    s.rect(21, 20, 27, 21, hexc("fff3b0"), True)
    s.lights.append((0, -36, 110, (1.0, 0.82, 0.55), 0.9))
    return s.done()


# ==================================================================================================
# Scene renderer
# ==================================================================================================

def iso(cx, cy, ox, oy):
    return ox + (cx - cy) * 16, oy + (cx + cy) * 8


def render_world(tiles, rows, props, actors, wall_var, ambient, void, decals=(), lights=(), inner=None,
                 player_light=None, actor_floor=0.6):
    """Draws a map (rows of '#' wall, 'P' inner wall, '~' pit, '.' floor, ' ' void) at 640x360 and lights it."""
    gw, gh = max(len(r) for r in rows), len(rows)
    rows = [r.ljust(gw) for r in rows]

    def at(x, y):
        return rows[y][x] if 0 <= x < gw and 0 <= y < gh else " "

    xs = [(cx - cy) * 16 for cy in range(gh) for cx in range(gw) if at(cx, cy) != " "]
    ys = [(cx + cy) * 8 for cy in range(gh) for cx in range(gw) if at(cx, cy) != " "]
    ox = W // 2 - (min(xs) + max(xs)) // 2
    oy = H // 2 - (min(ys) + max(ys)) // 2 + 14

    world = Image.new("RGBA", (W, H), A(void))
    kind = Image.new("L", (W, H), 0)
    cover = Image.new("L", (W, H), 0)
    em = Image.new("RGBA", (W, H), (0, 0, 0, 0))

    floorish = set(".~")
    for cy in range(gh):
        for cx in range(gw):
            ch = at(cx, cy)
            if ch in floorish or ch in "PO#":
                if ch in "P#O" and ch != "P":
                    continue
                sx, sy = iso(cx, cy, ox, oy)
                if ch == "~":
                    t = tiles["pit"]
                else:
                    n = h32(cx, cy, 99) % 10
                    t = tiles["floor"][0 if n < 5 else (1 if n < 8 else 2)]
                world.alpha_composite(t, (sx - 16, sy - 8))
                cover.paste(255, (sx - 16, sy - 8), t.getchannel("A"))

    # Floor decals: fn(gx, gy) -> colour or None, in grid space (cells centred on integers).
    for fn in decals:
        px = world.load()
        for y in range(H):
            for x in range(W):
                gx = ((x - ox) / 16 + (y - oy) / 8) / 2
                gy = ((y - oy) / 8 - (x - ox) / 16) / 2
                c = fn(gx, gy)
                if c is not None:
                    px[x, y] = A(c)

    items = []
    for cy in range(gh):
        for cx in range(gw):
            ch = at(cx, cy)
            if ch not in "#P":
                continue
            # Front edge: no floor further down-right (+x) or down-left (+y), so it would hide the room.
            front = not any(at(k, cy) in floorish for k in range(cx + 1, gw)) and \
                not any(at(cx, k) in floorish for k in range(cy + 1, gh))
            if ch == "P" and inner is not None:
                img, hgt = inner, inner.height - TH
            elif front:
                img, hgt = tiles["low"], LOW_H
            else:
                v = wall_var.get((cx, cy))
                if v is None:
                    n = h32(cx, cy, 7) % 10
                    v = 0 if n < 7 else 1 + n % 3
                img, hgt = tiles["wall"][v], WALL_H
            sx, sy = iso(cx, cy, ox, oy)
            items.append(((cx + cy, 0, cx), img, None, (sx - 16, sy - 8 - hgt), 0, [], None))
    for (cx, cy), spr in props:
        sx, sy = iso(cx, cy, ox, oy)
        items.append(((cx + cy, 1, cx), spr.img, spr.em, (round(sx - spr.ax), round(sy - spr.ay)), 0,
                      [(sx + l[0], sy + l[1]) + tuple(l[2:]) for l in spr.lights],
                      getattr(spr, "shadow", None) and (sx, sy) + tuple(spr.shadow)))
    for (cx, cy), spr in actors:
        sx, sy = iso(cx, cy, ox, oy)
        items.append(((cx + cy, 2, cx), spr.img, spr.em, (round(sx - spr.ax), round(sy - spr.ay)), 1,
                      [(sx + l[0], sy + l[1]) + tuple(l[2:]) for l in spr.lights], None))
    items.sort(key=lambda it: it[0])

    all_lights = list(lights)
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    for key, img, eimg, pos, k, ls, sh in items:
        if sh:  # an explicit shadow (x, y, half-width, alpha): tall props like trees
            sd.ellipse((sh[0] - sh[2], sh[1] - sh[2] / 2.4, sh[0] + sh[2], sh[1] + sh[2] / 2.4), fill=(0, 0, 0, sh[3]))
        elif key[1] > 0:  # a soft contact shadow under props and actors
            w = img.width * 0.32 if key[1] == 2 else img.width * 0.3
            cx, cy = pos[0] + img.width // 2, pos[1] + (29 if key[1] == 2 else 56)
            sd.ellipse((cx - w, cy - w / 3, cx + w, cy + w / 3), fill=(0, 0, 0, 90))
    world.alpha_composite(shadow)
    for key, img, eimg, pos, k, ls, sh in items:
        world.alpha_composite(img, pos)
        a = img.getchannel("A")
        kind.paste(k, pos, a)
        cover.paste(255, pos, a)
        em.paste((0, 0, 0, 0), pos, a)
        if eimg is not None:
            em.alpha_composite(eimg, pos)
            kind.paste(2, pos, eimg.getchannel("A"))
        all_lights += ls
    if player_light:
        all_lights.append(player_light)

    # Light map: ambient plus additive pools (iso-squashed). Actors take only ~30% of the tint and never
    # drop below actor_floor, so enemies read the same in every biome (ART_DIRECTION per-biome rules).
    n = W * H
    lr, lg, lb = [ambient[0]] * n, [ambient[1]] * n, [ambient[2]] * n
    for (lx, ly, r, col, inten) in all_lights:
        for y in range(max(0, int(ly - r / 2)), min(H, int(ly + r / 2) + 1)):
            dy = (y - ly) * 2
            for x in range(max(0, int(lx - r)), min(W, int(lx + r) + 1)):
                d2 = (x - lx) ** 2 + dy * dy
                if d2 < r * r:
                    f = (1 - math.sqrt(d2) / r) ** 2 * inten
                    i = y * W + x
                    lr[i] += col[0] * f
                    lg[i] += col[1] * f
                    lb[i] += col[2] * f
    px, kp = world.load(), kind.load()
    for y in range(H):
        for x in range(W):
            i = y * W + x
            k = kp[x, y]
            if k == 2:
                continue
            r, g, b = lr[i], lg[i], lb[i]
            if k == 1:
                m = max(actor_floor, min(1.15, (r + g + b) / 3))
                r, g, b = m + (r - m) * 0.3, m + (g - m) * 0.3, m + (b - m) * 0.3
            c = px[x, y]
            px[x, y] = (min(255, int(c[0] * r)), min(255, int(c[1] * g)), min(255, int(c[2] * b)), 255)

    # Emissive bloom.
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    glow.paste(em.convert("RGB"), (0, 0), em.getchannel("A"))
    glow = glow.filter(ImageFilter.GaussianBlur(3)).point(lambda v: int(v * 0.9))
    out = ImageChops.add(world.convert("RGB"), glow)
    return out, (ox, oy), all_lights, cover


def particles(img, cover, kind, seed, lights=()):
    """Ambient particles at game-pixel scale, only over the map (never in the void)."""
    rnd = random.Random(seed)
    px, cv = img.load(), cover.load()

    def put(img_, x, y, c):
        if 0 <= x < W and 0 <= y < H and cv[x, y]:
            img_.putpixel((x, y), tuple(c))
    if kind == "memos":
        d = ImageDraw.Draw(img)
        for _ in range(9):
            x, y = rnd.randint(140, 520), rnd.randint(70, 230)
            if not cv[x, min(H - 1, y + 19)]:
                continue
            d.polygon([(x, y), (x + 4, y - 1), (x + 5, y + 2), (x + 1, y + 3)], fill=(236, 236, 230))
            d.line([(x + 1, y + 1), (x + 3, y + 1)], fill=(150, 160, 190))
            d.ellipse((x - 1, y + 18, x + 5, y + 20), fill=scale(px[x, min(H - 1, y + 19)], 0.8))
    elif kind in ("dust", "moths", "sparks"):
        for (lx, ly, r, col, inten) in lights:
            if inten < 0.5:
                continue
            for _ in range(int(r / 6)):
                a, dist = rnd.random() * math.tau, rnd.random() * r * 0.6
                x, y = int(lx + math.cos(a) * dist), int(ly + math.sin(a) * dist * 0.5 - rnd.random() * 20)
                if 0 <= x < W and 0 <= y < H:
                    if kind == "moths" and rnd.random() < 0.25:
                        for dx in (-1, 1):
                            put(img, x + dx, y, (216, 208, 190))
                        put(img, x, y, (120, 110, 100))
                    else:
                        put(img, x, y, mix(px[x, y], (255, 214, 150), 0.7))
        if kind == "sparks":
            for _ in range(14):
                x, y = rnd.randint(120, 520), rnd.randint(60, 260)
                put(img, x, y, (190, 170, 255))
                if rnd.random() < 0.5:
                    put(img, x + 1, y - 1, (140, 120, 230))
    elif kind in ("leaves", "chaff"):
        cols = [(196, 120, 52), (160, 150, 60), (120, 140, 60)] if kind == "leaves" else [(240, 222, 160), (255, 240, 200)]
        for _ in range(34 if kind == "leaves" else 60):
            x, y = rnd.randint(10, W - 10), rnd.randint(10, H - 10)
            c = rnd.choice(cols)
            put(img, x, y, c)
            if kind == "leaves" and rnd.random() < 0.6:
                put(img, x + 1, y + (1 if rnd.random() < 0.5 else 0), scale(c, 0.8))
    elif kind == "fireflies":
        for _ in range(26):
            x, y = rnd.randint(20, W - 20), rnd.randint(40, H - 20)
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                put(img, x + dx, y + dy, mix(px[x + dx, y + dy], (200, 230, 120), 0.45))
            put(img, x, y, (236, 255, 170))
    elif kind == "rain":
        d = ImageDraw.Draw(img, "RGBA")
        for _ in range(170):
            x, y = rnd.randint(-20, W), rnd.randint(-10, H)
            d.line([(x, y), (x + 3, y + 7)], fill=(170, 190, 220, 90))
    elif kind == "flies":
        for _ in range(18):
            x, y = rnd.randint(150, 500), rnd.randint(100, 260)
            put(img, x, y, (20, 22, 18))


def telegraph(img, origin, cell, col):
    """A red wind-up ring on the floor under an enemy (every attack is telegraphed)."""
    sx, sy = iso(cell[0], cell[1], *origin)
    ring = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(ring)
    d.ellipse((sx - 13, sy - 6, sx + 13, sy + 6), outline=A(col, 200), width=1)
    d.ellipse((sx - 10, sy - 4, sx + 10, sy + 4), fill=A(col, 60))
    base = img.convert("RGBA")
    base.alpha_composite(ring)
    return base.convert("RGB")


# --- Broadcast overlay, HUD and chyrons (drawn at 3x, like the game's UI) ------------------------

def overlay(frame, strength, letterbox=False, vignette=0.0, seed=1):
    w, h = frame.size
    if strength > 0:
        rnd = random.Random(seed)
        g = Image.new("L", (W, H))
        g.putdata([max(0, min(255, int(128 + rnd.gauss(0, 34)))) for _ in range(W * H)])
        g = g.resize((w, h), Image.NEAREST).convert("RGB")
        frame = Image.blend(frame, ImageChops.overlay(frame, g), min(1.0, strength * 0.7))
        lines = Image.new("L", (w, h), 255)
        ld = ImageDraw.Draw(lines)
        dark = int(255 * (1 - 0.16 * strength))
        for y in range(UP - 1, h, UP):
            ld.line([(0, y), (w, y)], fill=dark)
        frame = ImageChops.multiply(frame, lines.convert("RGB"))
    if vignette:
        v = Image.new("L", (W // 4, H // 4), 0)
        vp = v.load()
        for y in range(v.height):
            for x in range(v.width):
                d = ((x / v.width - 0.5) ** 2 + (y / v.height - 0.5) ** 2 * 1.2) ** 0.5
                vp[x, y] = int(255 * (1 - vignette * max(0, d - 0.3) * 2.2))
        frame = ImageChops.multiply(frame, v.resize((w, h), Image.BILINEAR).convert("RGB"))
    if letterbox:
        d = ImageDraw.Draw(frame)
        d.rectangle((0, 0, w, 54), fill=(0, 0, 0))
        d.rectangle((0, h - 54, w, h), fill=(0, 0, 0))
    return frame


def hud(frame, title, sub, accent):
    d = ImageDraw.Draw(frame, "RGBA")
    f1, f2 = font("bahnschrift.ttf", 34), font("bahnschrift.ttf", 26)
    d.rectangle((24, 70, 540, 190), fill=(10, 10, 16, 170))
    d.rectangle((24, 70, 30, 190), fill=A(accent))
    d.text((44, 80), "P1", font=f1, fill=(63, 193, 201))
    d.text((44, 120), "L4", font=f2, fill=(63, 193, 201))
    d.rectangle((110, 84, 510, 112), fill=(217, 38, 48))
    d.text((122, 82), "84/100", font=f2, fill=(255, 255, 255))
    d.rectangle((110, 120, 430, 134), fill=(51, 102, 255))
    d.rectangle((110, 142, 290, 148), fill=(80, 220, 140))
    d.text((110, 152), "$212", font=f2, fill=(255, 211, 77))
    tw = d.textlength(title, font=f1)
    d.text(((1920 - tw) / 2, 66), title, font=f1, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))
    tw = d.textlength(sub, font=f1)
    d.text(((1920 - tw) / 2, 106), sub, font=f1, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))


def system_box(frame, text):
    d = ImageDraw.Draw(frame, "RGBA")
    f = font("segoeui.ttf", 26)
    lines = wrap(d, text, f, 560)
    h = 22 + 34 * len(lines)
    y0 = 1080 - 80 - h
    d.rectangle((24, y0, 640, y0 + h), fill=(14, 14, 22, 200))
    d.rectangle((24, y0, 29, y0 + h), fill=(170, 190, 210))
    for i, ln in enumerate(lines):
        d.text((44, y0 + 10 + 34 * i), ln, font=f, fill=(235, 235, 240))


def wrap(d, text, f, width):
    words, lines, cur = text.split(), [], ""
    for w_ in words:
        t = (cur + " " + w_).strip()
        if d.textlength(t, font=f) > width and cur:
            lines.append(cur)
            cur = w_
        else:
            cur = t
    lines.append(cur)
    return lines


def live_tab(d, x, y):
    f = font("segoeuib.ttf", 24)
    d.rectangle((x, y, x + 84, y + 34), fill=(200, 30, 40))
    d.ellipse((x + 10, y + 11, x + 22, y + 23), fill=(255, 255, 255))
    d.text((x + 30, y + 2), "LIVE", font=f, fill=(255, 255, 255))


def chyron_webcast(frame, speaker, line, slide):
    """Velocorp, Cubicle Farm: a slide-deck lower third."""
    d = ImageDraw.Draw(frame, "RGBA")
    x0, y0, x1, y1 = 700, 900, 1580, 1030
    d.rounded_rectangle((x0, y0, x1, y1), 8, fill=(244, 244, 240, 245))
    d.rounded_rectangle((x0, y0, x0 + 150, y1), 8, fill=(47, 107, 255))
    d.rectangle((x0 + 140, y0, x0 + 150, y1), fill=(47, 107, 255))
    fs, fb, fl = font("segoeuib.ttf", 22), font("segoeuib.ttf", 24), font("segoeui.ttf", 30)
    d.text((x0 + 18, y0 + 26), "SLIDE", font=fs, fill=(220, 230, 255))
    d.text((x0 + 18, y0 + 54), slide, font=font("bahnschrift.ttf", 40), fill=(255, 255, 255))
    d.text((x0 + 172, y0 + 14), speaker.upper(), font=fb, fill=(47, 107, 255))
    for i, ln in enumerate(wrap(d, line, fl, x1 - x0 - 200)[:2]):
        d.text((x0 + 172, y0 + 46 + 36 * i), ln, font=fl, fill=(40, 44, 52))
    d.rectangle((x0, y1 - 6, x1, y1), fill=(255, 138, 42))
    live_tab(d, x0, y0 - 40)
    d.text((x0 + 96, y0 - 38), "Q3 ALL-HANDS  •  MANDATORY VIEWING", font=fs, fill=(255, 255, 255),
           stroke_width=2, stroke_fill=(0, 0, 0))


def chyron_prestige(frame, speaker, line):
    """Gravemark, Hollowmere Manor: an ornate prestige-drama title card."""
    d = ImageDraw.Draw(frame, "RGBA")
    x0, y0, x1, y1 = 700, 870, 1560, 1040
    gold, gold_lo = (201, 162, 74), (143, 111, 44)
    d.rectangle((x0, y0, x1, y1), fill=(42, 10, 20, 235))
    d.rectangle((x0 + 6, y0 + 6, x1 - 6, y1 - 6), outline=gold, width=3)
    d.rectangle((x0 + 13, y0 + 13, x1 - 13, y1 - 13), outline=gold_lo, width=1)
    for (cx, cy) in ((x0 + 7, y0 + 7), (x1 - 7, y0 + 7), (x0 + 7, y1 - 7), (x1 - 7, y1 - 7)):
        d.polygon([(cx, cy - 12), (cx + 12, cy), (cx, cy + 12), (cx - 12, cy)], fill=gold)
    fs, fl = font("georgiai.ttf", 26), font("georgia.ttf", 27)
    tw = d.textlength(speaker, font=fs)
    d.text(((x0 + x1 - tw) / 2, y0 + 22), speaker, font=fs, fill=(234, 208, 122))
    d.line([((x0 + x1) / 2 - 120, y0 + 58), ((x0 + x1) / 2 + 120, y0 + 58)], fill=gold_lo, width=1)
    for i, ln in enumerate(wrap(d, line, fl, x1 - x0 - 80)[:2]):
        tw = d.textlength(ln, font=fl)
        d.text(((x0 + x1 - tw) / 2, y0 + 66 + 34 * i), ln, font=fl, fill=(239, 230, 210))
    live_tab(d, x0, y0 - 40)


def chyron_gothic(frame, speaker, line):
    """Gravemark, Ossuary Set: a black gothic serif card with a violet rule, plus a REC bug."""
    d = ImageDraw.Draw(frame, "RGBA")
    x0, y0, x1, y1 = 700, 880, 1540, 1010
    d.rectangle((x0, y0, x1, y1), fill=(6, 5, 10, 235))
    d.rectangle((x0, y0, x0 + 6, y1), fill=(159, 140, 255))
    d.line([(x0 + 30, y0 + 56), (x1 - 30, y0 + 56)], fill=(91, 74, 168), width=1)
    fs, fl = font("georgiab.ttf", 24), font("georgiai.ttf", 29)
    d.text((x0 + 30, y0 + 18), "  ".join(speaker.upper().split()), font=fs, fill=(185, 167, 255))
    for i, ln in enumerate(wrap(d, line, fl, x1 - x0 - 60)[:2]):
        d.text((x0 + 30, y0 + 64 + 34 * i), ln, font=fl, fill=(232, 220, 192))
    fr = font("consolab.ttf", 30)
    d.ellipse((1560, 76, 1580, 96), fill=(230, 40, 40))
    d.text((1592, 68), "REC 01:13:27:08", font=fr, fill=(235, 235, 235))


def chyron_live(frame, speaker, line, accent):
    """The current in-game chyron (Sewers reference)."""
    d = ImageDraw.Draw(frame, "RGBA")
    x0, y0 = 900, 940
    fs, fl = font("segoeui.ttf", 24), font("segoeui.ttf", 32)
    d.rectangle((x0, y0 - 2, x0 + 82, y0 + 30), fill=(200, 30, 40))
    d.ellipse((x0 + 8, y0 + 9, x0 + 20, y0 + 21), fill=(255, 255, 255))
    d.text((x0 + 28, y0 - 2), "LIVE", font=fs, fill=(255, 255, 255))
    d.text((x0 + 96, y0), speaker.upper(), font=fs, fill=A(accent))
    for i, ln in enumerate(wrap(d, line, fl, 740)[:2]):
        d.text((x0 + 14, y0 + 40 + 36 * i), ln, font=fl, fill=(255, 255, 255))
    d.rectangle((x0, y0 + 120, x0 + 760, y0 + 124), fill=A(accent))


def concept_tag(frame):
    d = ImageDraw.Draw(frame, "RGBA")
    f = font("segoeui.ttf", 22)
    t = "CONCEPT MOCKUP - not final art"
    tw = d.textlength(t, font=f)
    d.text((1920 - tw - 24, 14), t, font=f, fill=(255, 255, 255, 120))


# --- Impact FX (D's star bursts, recoloured per biome) -------------------------------------------

def impact(star, star_hi, debris):
    s = Spr(48, 48, 24, 24)
    pts = []
    for i in range(16):
        a = i * math.tau / 16 - math.pi / 2
        r = 15 if i % 2 == 0 else 6
        if i % 4 == 2:
            r = 11
        pts.append((24 + math.cos(a) * r, 24 + math.sin(a) * r * 0.85))
    s.poly(pts, star)
    s.poly([(24 + (x - 24) * 0.5, 24 + (y - 24) * 0.5) for x, y in pts], star_hi)
    rnd = random.Random(len(debris))
    for kind, col in debris:
        for _ in range(5):
            a = rnd.random() * math.tau
            r = 14 + rnd.random() * 8
            x, y = int(24 + math.cos(a) * r), int(24 + math.sin(a) * r * 0.85)
            if kind == "paper":
                s.poly([(x, y), (x + 3, y - 1), (x + 4, y + 2), (x + 1, y + 3)], col)
            elif kind == "staple":
                s.line([(x, y), (x + 2, y)], col)
                s.dot(x, y + 1, col)
                s.dot(x + 2, y + 1, col)
            elif kind == "splinter":
                s.line([(x, y), (x + int(math.cos(a) * 4), y + int(math.sin(a) * 3))], col)
            elif kind == "petal":
                s.rect(x, y, x + 1, y, col)
                s.dot(x + 1, y + 1, col)
            elif kind == "dust":
                s.dot(x, y, col)
                s.dot(x + 1, y + 1, scale(col, 0.8))
            elif kind == "spark":
                s.line([(x, y), (x + int(math.cos(a) * 3), y + int(math.sin(a) * 3))], col)
            elif kind == "splat":
                disc(s.img, x, y, 1.6, col)
    return s.done().img


# --- Biome definitions ---------------------------------------------------------------------------

def biome_cubicle():
    t = cubicle_tiles()
    rows = [
        "################",
        "#..............#",
        "#.PPP..PPP..~~.#",
        "#.P....P....~~.#",
        "#..............#",
        "#..............#",
        "#.PPP..PPP.....#",
        "#.P....P.......#",
        "#..............#",
        "#..............#",
        "################",
    ]
    props = [((3, 3), cu_desk()), ((8, 3), cu_desk()), ((3, 7), cu_desk()), ((8, 7), cu_desk()),
             ((4, 4), cu_chair()), ((9, 4), cu_chair()), ((4, 8), cu_chair()), ((1, 1), cu_plant()),
             ((14, 9), cu_plant()), ((1, 9), cu_cooler()), ((13, 7), cu_copier()), ((14, 4), cu_cabinet()),
             ((14, 5), cu_cabinet())]
    actors = [((10.5, 5.4), actor_spr(sheet_frame("contestant", 0, 0), flip=True)),
              ((6.2, 5.0), middle_manager()), ((11.2, 8.4), middle_manager(windup=True))]

    def evac_arrow(gx, gy):
        # Green evacuation-route arrows down the aisle: the only signage anyone reads.
        if 1.5 <= gx <= 13.5 and 4.38 <= gy <= 4.62:
            if int(gx * 2) % 3 != 2:
                return CU["green"]
        if 13.0 <= gx <= 13.8 and abs(gy - 4.5) < (13.8 - gx) * 0.5:
            return CU["green"]
        return None

    lights = []
    for (cx, cy) in ((4, 4.5), (9, 4.5), (4, 8.5), (9, 8.5), (13, 6), (6, 1.5), (11, 1.5)):
        lights.append(iso(cx, cy, 0, 0) + (95, (1.0, 1.0, 0.9), 0.22))
    return dict(
        id="cubicle_farm", name="THE CUBICLE FARM", org="Velocorp Productions",
        tiles=t, rows=rows, props=props, actors=actors, wall_var={(5, 0): 1, (10, 0): 2, (0, 4): 3, (0, 7): 2},
        ambient=(0.74, 0.79, 0.84), void=(6, 8, 14), decals=[evac_arrow], lights=lights,
        rel_lights=True, pit_glow=((12.5, 2.5), 60, (0.35, 0.7, 1.0), 0.7),
        particles="memos", overlay=0.2, letterbox=False, vignette=0.0, accent=(255, 138, 42),
        telegraph=(11.2, 8.4), player_light=None, actor_floor=0.75,
        chyron=lambda f: chyron_webcast(f, "Chad, Executive Producer",
                                        "Hit your KPIs, people. Ratings are a deliverable. Somebody synergise!", "14/96"),
        system="The Cubicle Farm, floor 1. Partitions block line of sight. So does morale.",
        title="THE CUBICLE FARM - FLOOR 1/5", sub="ENEMIES 31   STRIKE 4:12",
        ramps=[("Office beige (walls)", ["8c8268", "a99e82", "c6bb9e", "d6cdb3", "e8e1cc", "f2f2ee"]),
               ("Monitor blue (screens, server room)", ["0b0e18", "26304d", "2f6bff", "5fb4ff", "b8e2ff", "e8f6ff"]),
               ("Neutrals (carpet, partitions)", ["353b46", "424956", "4d5563", "56677d", "6d7890", "b3b8c0"])],
        dials=[("Ambient", "flat cool fluorescent (0.74, 0.79, 0.84): the brightest biome, so it is the 'easy to read' set"),
               ("Light", "soft rectangular pools under ceiling panels; cold blue glow from server pits and CRTs"),
               ("Overlay", "0.2, clean 'all-hands' corporate stream, barely any grain"),
               ("Chyron", "slide-deck lower third: white card, blue slide-number tab, orange rule, LIVE tab"),
               ("Impacts", "paper and staples burst, yellow D star"),
               ("Particles", "floating memos with shadows; flickering panel (later)")],
        notes=["Floor: carpet tiles, A and B are the same tile quarter-turned, so random placement gives the office checkerboard; C adds a coffee stain.",
               "Walls: drywall with a dark baseboard; variants whiteboard (with a rising chart), motivational poster and vent with a water stain.",
               "Interior walls are cubicle partitions (fabric + aluminium trim, pinned memo). Needs a small engine change: an 'inner wall' tile for walls with floor on both sides.",
               "Pit: the raised-floor void (Shredder Pits) with cable runs and blinking LEDs.",
               "Floor decal idea: green evacuation-route arrows down the aisles."],
        prop_list=[("Desk + CRT", cu_desk()), ("Chair", cu_chair()), ("Plant", cu_plant()), ("Cooler", cu_cooler()),
                   ("Copier", cu_copier()), ("Cabinet", cu_cabinet())],
        cast=[("Middle Manager", middle_manager()), ("wind-up", middle_manager(True))],
        impact=impact(hexc("ffd34d"), hexc("fff3b0"), [("paper", hexc("f2f2ee")), ("staple", hexc("b3b8c0"))]),
        tile_names=["Carpet A", "Carpet B", "Carpet stain", "Raised-floor pit", "Drywall", "Whiteboard", "Poster",
                    "Vent", "Front edge", "Partition"],
        blurb="Welcome to the Cubicle Farm, where the dungeon's administrative staff are cultivated in rows. "
              "Partitions block line of sight. So does morale.",
    )


def biome_manor():
    t = manor_tiles()
    rows = [
        "     #########",
        "     #.......#",
        "     #.......#",
        "######.......#",
        "#............#",
        "#............######",
        "#....~~...........#",
        "#....~~...........#",
        "######.......######",
        "     #.......#",
        "     #########",
    ]
    props = [((6, 2), ma_candelabra()), ((12, 2), ma_candelabra()), ((10, 1), ma_clock()),
             ((7, 1), ma_armchair()), ((1, 4), ma_sheet()), ((3, 4), ma_sheet()), ((17, 6), ma_bust()),
             ((12, 8), ma_candelabra())]
    actors = [((9.0, 5.0), actor_spr(sheet_frame("contestant", 7, 0))),
              ((4.0, 5.2), period_footman(windup=True)), ((15.0, 6.6), period_footman())]

    def rug(gx, gy):
        if not (6.6 <= gx <= 11.4 and 1.6 <= gy <= 9.4):
            return None
        e = min(gx - 6.6, 11.4 - gx, gy - 1.6, 9.4 - gy)
        if e < 0.12:
            return MA["gold_lo"]
        if e < 0.26:
            return MA["gold"] if int((gx + gy) * 6) % 2 else MA["gold_lo"]
        k = abs((gx - 9) % 1.2 - 0.6) + abs((gy - 5.5) % 1.2 - 0.6)
        return MA["burg_hi"] if k < 0.18 else (MA["burg"] if k < 0.5 else MA["burg_lo"])

    lights = [iso(8.5, 2.2, 0, 0) + (80, (0.62, 0.66, 1.0), 0.8), iso(10.5, 2.2, 0, 0) + (80, (0.62, 0.66, 1.0), 0.8),
              iso(5.4, 1.5, 0, 0) + (55, WARM, 0.6), iso(5.4, 6.5, 0, 0) + (45, WARM, 0.5)]
    return dict(
        id="hollowmere_manor", name="HOLLOWMERE MANOR", org="Gravemark Pictures",
        tiles=t, rows=rows, props=props, actors=actors,
        wall_var={(8, 0): 3, (10, 0): 3, (6, 0): 1, (12, 0): 1, (5, 1): 2, (5, 2): 1, (0, 6): 2, (2, 3): 1, (3, 3): 2,
                  (14, 5): 1, (16, 5): 2},
        ambient=(0.42, 0.38, 0.62), void=(5, 3, 9), decals=[rug], lights=lights, rel_lights=True, pit_glow=None,
        particles="moths", overlay=0.5, letterbox=False, vignette=0.5, accent=(158, 140, 255),
        telegraph=(4.0, 5.2), player_light=(0, 0, 70, (0.5, 0.5, 0.55), 0.35), actor_floor=0.6,
        chyron=lambda f: chyron_prestige(f, "Auteur Viktor Gravemark",
                                         "Slower. Let the dread breathe. And somebody tell sound we need more creaking."),
        system="Hollowmere Manor. No working light switches. The staff are alert and the corridors are short.",
        title="HOLLOWMERE MANOR - FLOOR 1/5", sub="ENEMIES 19   STRIKE 6:40",
        ramps=[("Burgundy (wallpaper, rugs, upholstery)", ["2a0a14", "4e1522", "6e1f2e", "8a2a3c", "b0455a", "d27a8a"]),
               ("Faded gold (frames, candelabra, trim)", ["4a3816", "8f6f2c", "c9a24a", "ead07a", "f5e6b0", "fff6d8"]),
               ("Neutrals (parquet, panelling, moonlight)", ["22150f", "4a2f20", "5a3a28", "6e4a33", "33416e", "c8c8ff"])],
        dials=[("Ambient", "moonlit violet (0.42, 0.38, 0.62), darkness 0.6 from Gravemark"),
               ("Light", "warm candelabra and sconce pockets; pale blue moonbeams from tall windows"),
               ("Overlay", "0.5, film grain + soft vignette"),
               ("Chyron", "ornate prestige-drama title card: burgundy panel, double gold border, Georgia italic"),
               ("Impacts", "splinters + rose petals on a gold star"),
               ("Particles", "moths around flames, dust in moonbeams")],
        notes=["Floor: staggered parquet; B is scuffed, C has a stray rose petal. Rugs are floor decals (a runner per long room), not tiles.",
               "Walls: damask wallpaper over wood wainscot under a dark crown moulding. Variants: portrait (eyes follow you), candle sconce, tall moonlit window with curtains.",
               "Front edge shows only the wainscot, so the room reads as panelled from every side.",
               "Pit: broken floorboards into the dark.",
               "Props: candelabra (a light source), grandfather clock, armchair, dust-sheeted furniture, marble bust."],
        prop_list=[("Candelabra", ma_candelabra()), ("Clock", ma_clock()), ("Armchair", ma_armchair()),
                   ("Dust sheet", ma_sheet()), ("Bust", ma_bust())],
        cast=[("Period-Accurate Footman", period_footman()), ("wind-up", period_footman(True))],
        impact=impact(hexc("c9a24a"), hexc("ead07a"), [("splinter", hexc("6e4a33")), ("petal", hexc("b0455a"))]),
        tile_names=["Parquet A", "Parquet scuffed", "Parquet petal", "Broken floor", "Wallpaper", "Portrait",
                    "Sconce", "Window", "Front edge"],
        blurb="You have entered Hollowmere Manor, a gothic estate with excellent production values and no working "
              "light switches.",
    )


def biome_ossuary():
    t = ossuary_tiles()
    rows = [
        "     #######",
        "   ###.....###",
        "  ##.........##",
        " ##....##.....##",
        " #.....##......#",
        "##.............##",
        "#.......~~~.....#",
        "#......~~~~~....#",
        "##......~~.....##",
        " ##...........##",
        "  ###.......###",
        "    #########",
    ]
    props = [((4, 2), os_candles()), ((12, 4), os_candles()), ((2, 7), os_candles()), ((10, 9), os_candles()),
             ((9, 2), os_coffin()), ((3, 4), os_sarcophagus()), ((13, 8), os_skulls()), ((14, 6), os_boom()),
             ((12, 6), os_chair())]
    actors = [((5.2, 5.6), actor_spr(sheet_frame("contestant", 1, 2))),
              ((10.0, 4.2), candle_acolyte()), ((11.0, 8.2), candle_acolyte(windup=True)),
              ((3.4, 8.4), candle_acolyte())]

    def tape_marks(gx, gy):
        # Gaffer-tape 'T' marks where the actors are meant to stand. Nobody does.
        for (mx, my, col) in ((7.0, 5.0, OS["tape"]), (9.0, 9.2, OS["tape2"]), (6.0, 2.4, OS["tape"])):
            if abs(gy - my) < 0.05 and abs(gx - mx) < 0.3:
                return col
            if abs(gx - mx) < 0.05 and 0 <= gy - my < 0.4:
                return col
        return None

    return dict(
        id="ossuary_set", name="THE OSSUARY SET", org="Gravemark Pictures",
        tiles=t, rows=rows, props=props, actors=actors,
        wall_var={(6, 1): 1, (7, 0): 2, (9, 0): 1, (11, 1): 3, (4, 2): 1, (2, 4): 2, (1, 5): 1, (13, 1): 1,
                  (14, 2): 2, (7, 3): 1, (8, 3): 2},
        ambient=(0.27, 0.23, 0.33), void=(3, 2, 5), decals=[tape_marks], lights=[], rel_lights=True, pit_glow=None,
        particles="sparks", overlay=0.6, letterbox=True, vignette=0.6, accent=(158, 140, 255),
        telegraph=(11.0, 8.2), player_light=(0, 0, 80, (0.55, 0.52, 0.6), 0.5), actor_floor=0.55,
        chyron=lambda f: chyron_gothic(f, "Auteur Viktor Gravemark",
                                       "Candles only. If the audience can see your face, they can't feel it."),
        system="The Ossuary Set. Lit exclusively by candles, for artistic reasons. Residents notice less in the dark.",
        title="THE OSSUARY SET - FLOOR 4/5", sub="ENEMIES 24   STRIKE 5:51",
        ramps=[("Bone ivory (skulls, femurs, slabs)", ["3a3226", "6b604c", "9c8e72", "c9bb9a", "e8dcc0", "f8f0dc"]),
               ("Candle amber (flames, wax, gels)", ["5a2a0c", "a04e14", "ff9a3c", "ffb347", "ffd36b", "fff6c4"]),
               ("Neutrals + Gravemark violet", ["17120f", "3a3530", "4e4842", "6a6259", "5b4aa8", "9f8cff"])],
        dials=[("Ambient", "very dark (0.27, 0.23, 0.33); the player keeps a dim neutral pool so they always read"),
               ("Light", "candle-lit amber pools: candle clusters, wall niches and every Acolyte carries one"),
               ("Overlay", "0.6, film grain + letterbox + REC timecode bug"),
               ("Chyron", "black gothic serif card with a violet rule"),
               ("Impacts", "bone dust + violet sparks on a bone-white star"),
               ("Particles", "dust motes in candle light, drifting violet sparks")],
        notes=["Floor: uneven flagstones with packed earth in the joints; B has bone chips, C is an engraved grave slab.",
               "Walls: rough-cut rock (caverns layout); variants are skull niches, a candle niche with wax runs, and stacked femurs.",
               "Pit: the Charnel Pit, red-black with the odd bone.",
               "It is a film set: boom mic, director's chair and gaffer-tape 'T' marks on the floor sell the show without any text.",
               "Every light is a candle, so light sources double as landmarks in the dark."],
        prop_list=[("Candles", os_candles()), ("Coffin", os_coffin()), ("Sarcophagus", os_sarcophagus()),
                   ("Skull pile", os_skulls()), ("Boom mic", os_boom()), ("Director's chair", os_chair())],
        cast=[("Candle-Lit Acolyte", candle_acolyte()), ("wind-up", candle_acolyte(True))],
        impact=impact(hexc("e8dcc0"), hexc("f8f0dc"), [("dust", hexc("c9bb9a")), ("spark", hexc("9f8cff"))]),
        tile_names=["Flagstone", "Bone chips", "Grave slab", "Charnel pit", "Rock", "Skull niches", "Candle niche",
                    "Femurs", "Front edge"],
        blurb="This is the Ossuary Set, the Hollowmere family crypt beneath the manor, lit exclusively by candles "
              "for artistic reasons.",
    )


def biome_sewers():
    t = sewer_tiles()
    rows = [
        "##############",
        "#............#",
        "#............#",
        "#..~~~~~~~...#",
        "#..~~~~~~~...#",
        "#............######",
        "#.................#",
        "#............######",
        "##############",
    ]
    props = [((2, 1), se_lamp()), ((11, 6), se_lamp()), ((12, 1), se_crate()), ((1, 6), se_barrel()),
             ((10, 2), se_cone()), ((11, 2), se_cone())]
    intern = sheet_frame("unpaid_intern", 0, 0)
    actors = [((6.5, 6.0), actor_spr(sheet_frame("contestant", 0, 0))), ((9.5, 5.5), actor_spr(intern, True)),
              ((4.0, 1.6), actor_spr(intern))]
    return dict(
        id="sewers", name="THE SEWERS", org="Velocorp Productions", tiles=t, rows=rows, props=props, actors=actors,
        wall_var={}, ambient=(0.42, 0.48, 0.5), void=(5, 6, 10), decals=[], lights=[], rel_lights=True,
        pit_glow=((6, 3.5), 70, (0.5, 0.9, 0.3), 0.35), particles="flies", overlay=0.3, letterbox=False,
        vignette=0.2, accent=(255, 89, 77), telegraph=None, player_light=(0, 0, 70, (0.5, 0.5, 0.5), 0.3),
        actor_floor=0.7,
        chyron=lambda f: chyron_live(f, "Chad, Executive Producer",
                                     "Episode 1, baby! Fast cuts, fat loot, no filler.", (255, 89, 77)),
        system="The Sewers, floor 1. Stairs exist. Finding them is your problem.",
        title="THE SEWERS - FLOOR 1/5", sub="ENEMIES 22   STRIKE 5:05",
    )


# --- Output --------------------------------------------------------------------------------------

def mockup(b):
    lights = list(b["lights"])
    # Biome lights were given as iso offsets from (0, 0); move them to the map origin once it is known.
    img, origin, _ = None, None, None
    rows = b["rows"]
    gw, gh = max(len(r) for r in rows), len(rows)
    xs = [(cx - cy) * 16 for cy in range(gh) for cx in range(gw) if cx < len(rows[cy]) and rows[cy][cx] != " "]
    ys = [(cx + cy) * 8 for cy in range(gh) for cx in range(gw) if cx < len(rows[cy]) and rows[cy][cx] != " "]
    ox = W // 2 - (min(xs) + max(xs)) // 2
    oy = H // 2 - (min(ys) + max(ys)) // 2 + 14
    lights = [(x + ox, y + oy, r, c, i) for (x, y, r, c, i) in lights]
    if b["pit_glow"]:
        (pc, r, c, i) = b["pit_glow"]
        lights.append(iso(pc[0], pc[1], ox, oy) + (r, c, i))
    pl = None
    if b["player_light"]:
        (px_, py_) = b["actors"][0][0]
        sx, sy = iso(px_, py_, ox, oy)
        pl = (sx, sy - 8) + b["player_light"][2:]
    img, origin, all_lights, cover = render_world(b["tiles"], rows, b["props"], b["actors"], b["wall_var"], b["ambient"],
                                           b["void"], b["decals"], lights, b["tiles"].get("inner"), pl,
                                           b["actor_floor"])
    if b["telegraph"]:
        img = telegraph(img, origin, b["telegraph"], (255, 60, 60))
    particles(img, cover, b["particles"], 7, all_lights)
    frame = img.resize((W * UP, H * UP), Image.NEAREST)
    frame = overlay(frame, b["overlay"], b["letterbox"], b["vignette"])
    hud(frame, b["title"], b["sub"], b["accent"])
    system_box(frame, b["system"])
    b["chyron"](frame)
    concept_tag(frame)
    return frame


def board(b, mock):
    img = Image.new("RGB", (1920, 1340), (16, 14, 20))
    d = ImageDraw.Draw(img, "RGBA")
    ft, fs, fh, fb, fx = (font("bahnschrift.ttf", 56), font("segoeui.ttf", 24), font("segoeuib.ttf", 24),
                          font("segoeui.ttf", 21), font("consola.ttf", 16))
    d.text((40, 24), b["name"], font=ft, fill=(240, 240, 240))
    d.text((44, 92), "%s  ·  concept board  ·  System AI: \"%s\"" % (b["org"], b["blurb"].split(". ")[0].rstrip(".") + "."),
           font=fs, fill=(170, 170, 185))

    # Mockup thumbnail, top right.
    th = mock.resize((640, 360), Image.LANCZOS)
    img.paste(th, (1240, 150))
    d.rectangle((1239, 149, 1880, 510), outline=(80, 80, 95))

    # Palette ramps.
    y = 150
    d.text((40, y), "PALETTE (biome ramps)", font=fh, fill=(255, 211, 77))
    y += 40
    for label, ramp in b["ramps"]:
        d.text((40, y), label, font=fb, fill=(200, 200, 210))
        for i, hx_ in enumerate(ramp):
            x = 40 + i * 92
            d.rectangle((x, y + 30, x + 84, y + 74), fill=hexc(hx_))
            d.text((x + 6, y + 78), "#" + hx_, font=fx, fill=(150, 150, 160))
        y += 112

    # Dials.
    x0, y = 640, 150
    d.text((x0, y), "DIALS", font=fh, fill=(255, 211, 77))
    y += 40
    for k, v in b["dials"]:
        d.text((x0, y), k, font=fh, fill=(230, 230, 235))
        for ln in wrap(d, v, fb, 440):
            d.text((x0 + 130, y + 2), ln, font=fb, fill=(185, 185, 195))
            y += 28
        y += 8

    # Tiles at 4x.
    y = 580
    d.text((40, y), "TILES (4x; floor A/B/C, pit, wall + 3 variants, front edge%s)" %
           (", inner wall" if "inner" in b["tiles"] else ""), font=fh, fill=(255, 211, 77))
    tl = b["tiles"]
    seq = tl["floor"] + [tl["pit"]] + tl["wall"] + [tl["low"]] + ([tl["inner"]] if "inner" in tl else [])
    x = 40
    for t, name in zip(seq, b["tile_names"]):
        big = t.resize((t.width * 4, t.height * 4), Image.NEAREST)
        img.paste(big, (x, 640 + (160 - big.height)), big)
        d.text((x, 810), name, font=font("segoeui.ttf", 18), fill=(170, 170, 185))
        x += 128 + 46

    # Props at 3x, cast at 4x, impact at 4x.
    y = 850
    d.text((40, y), "PROPS (3x)", font=fh, fill=(255, 211, 77))
    x = 40
    for name, s in b["prop_list"]:
        bb = s.img.getbbox()
        crop = s.img.crop(bb)
        big = crop.resize((crop.width * 3, crop.height * 3), Image.NEAREST)
        img.paste(big, (x, 1080 - big.height), big)
        d.text((x, 1086), name, font=font("segoeui.ttf", 18), fill=(170, 170, 185))
        x += max(big.width, 90) + 26
    x = max(x + 20, 1060)
    d.text((x, y), "CAST (4x, with the contestant for scale)", font=fh, fill=(255, 211, 77))
    cast = [("Contestant", sheet_frame("contestant", 0, 0))] + [(n, s.img) for n, s in b["cast"]]
    for name, fr in cast:
        big = fr.resize((128, 128), Image.NEAREST)
        img.paste(big, (x, 945), big)
        d.text((x, 1086), name, font=font("segoeui.ttf", 18), fill=(170, 170, 185))
        x += 150 if name in ("Contestant", "wind-up") else 250
    d.text((x, y), "IMPACT (4x)", font=fh, fill=(255, 211, 77))
    big = b["impact"].resize((192, 192), Image.NEAREST)
    img.paste(big, (x - 20, 900), big)

    # Tile and prop notes, two columns along the bottom.
    d.text((40, 1130), "NOTES", font=fh, fill=(255, 211, 77))
    cols, y = [40, 980], [1170, 1170]
    for k, n in enumerate(b["notes"]):
        c = 0 if y[0] <= y[1] else 1
        for i, ln in enumerate(wrap(d, n, fb, 880)):
            d.text((cols[c] + (0 if i == 0 else 20), y[c]), ("•  " if i == 0 else "") + ln, font=fb,
                   fill=(200, 200, 210))
            y[c] += 28
        y[c] += 8
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    mocks = []
    for make in (biome_sewers, biome_cubicle, biome_manor, biome_ossuary):
        b = make()
        m = mockup(b)
        m.save(os.path.join(OUT, b["id"] + "_mockup.png"), optimize=True)
        mocks.append((b, m))
        if "ramps" in b:
            board(b, m).save(os.path.join(OUT, b["id"] + "_board.png"), optimize=True)
        print("wrote", b["id"])
    ov = Image.new("RGB", (1920, 1080), (0, 0, 0))
    d = ImageDraw.Draw(ov)
    f = font("bahnschrift.ttf", 30)
    for i, (b, m) in enumerate(mocks):
        x, y = (i % 2) * 960, (i // 2) * 540
        ov.paste(m.resize((960, 540), Image.LANCZOS), (x, y))
        label = b["name"] + ("  (current, real tiles)" if b["id"] == "sewers" else "  (concept)")
        d.text((x + 16, y + 108), label, font=f, fill=(255, 255, 255), stroke_width=3, stroke_fill=(0, 0, 0))
    ov.save(os.path.join(OUT, "overview.png"), optimize=True)
    print("wrote overview")


if __name__ == "__main__":
    main()
