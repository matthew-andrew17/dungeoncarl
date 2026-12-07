#!/usr/bin/env python3
"""Painted tilesets and props for the biomes after the Sewers (M6): The Cubicle Farm, Hollowmere Manor and
The Ossuary Set, from the concepts in docs/art/biomes/ (art/concept_biomes.py).

make_slice.py calls build() from its main(); this module is not run on its own. It writes one tile sheet per
biome (game/assets/tiles/<biome>.png, in ArenaTiles source order: floor A/B/C, pit, wall, low wall, wall
B/C/D, wedges back/front/west/east, the same four low, wall-base clutter nw A/B, ne A/B, then an optional
inner wall) and the prop sheet (game/assets/sprites/props.png: biome skins for breakables and lamp stands).
"""
from __future__ import annotations

import os

from PIL import Image, ImageDraw

import make_slice as ms
from make_slice import LOW_H, TH, TW, WALL_H, blank, disc, h32, hexc, in_diamond, mix, put, scale

PROP_W, PROP_H = 48, 64
PROP_ANCHOR = (24, 56)


def A(c, a=255):
    return (c[0], c[1], c[2], a)


def hx(s):
    return {k: hexc(v) for k, v in s.items()}


FLAME = hx({"flame": "ffd36b", "flame_hi": "fff6c4", "flame_o": "ff9a3c", "wax": "f0e3c2", "wax_lo": "cbbb94"})


# --- Tile geometry (same as make_slice.floor_tile / block_tile / wedge_tile) ----------------------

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
    """cap(x, y) paints the top diamond; face(u, vy, left) a side face (u along it, vy down it)."""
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


WEDGES = ("back", "front", "west", "east")


def wedge(height, kind, cap, face, lip, shade=0.8):
    """Half a block cut along a diagonal of the diamond (ArenaTiles.wedge_kind), like make_slice.wedge_tile."""
    w, h = TW, TH + height
    img = blank(w, h)
    px = img.load()
    half = TH // 2
    for y in range(h):
        for x in range(w):
            if in_diamond(x, y, cy=half) <= 1.0:
                keep = {"back": y < half, "front": y >= half, "west": x < w // 2, "east": x >= w // 2}[kind]
                if keep:
                    c = cap(x, y)
                    if (kind == "back" and y == half - 1) or (kind == "west" and x == w // 2 - 1) \
                            or (kind == "east" and x == w // 2):
                        c = lip
                    px[x, y] = A(c)
                continue
            if kind == "back":
                if not (half <= y + 0.5 < half + height):
                    continue
                px[x, y] = A(scale(face(x % 16, y + 0.5 - half, True), 0.93))
                continue
            left = x < w // 2
            if (kind == "west" and not left) or (kind == "east" and left):
                continue
            edge = half + (x * 0.5 if left else (w - x) * 0.5)
            if not (edge <= y + 0.5 < edge + height):
                continue
            u = x if left else w - 1 - x
            c = face(u, y + 0.5 - edge, left)
            px[x, y] = A(c if left else scale(c, shade))
    return img


def noise_cap(base, hi, lo, salt=21):
    def cap(x, y):
        n = h32(x // 3, y // 2, salt) % 9
        return hi if n == 0 else (lo if n == 1 else base)
    return cap


class Decal:
    """A floor-sized overlay that piles along the edge a back wall stands on (nw: up-left, ne: up-right)."""

    def __init__(self, side, salt):
        self.img = blank(TW, TH)
        self.side = side
        self.salt = (0 if side == "nw" else 50) + salt

    def edge(self, t, inset):
        if self.side == "nw":
            return 0.5 + t * 15 + inset * 0.9, 8 - t * 8 + inset * 0.6
        return 31.5 - t * 15 - inset * 0.9, 8 - t * 8 + inset * 0.6

    def blob(self, cx, cy, r, col, hi=None, squash=1.8):
        for y in range(TH):
            for x in range(TW):
                if in_diamond(x, y) > 0.98:
                    continue
                if (x + 0.5 - cx) ** 2 + ((y + 0.5 - cy) * squash) ** 2 <= r * r:
                    c = hi if hi and y + 0.5 < cy - r * 0.2 else col
                    self.img.putpixel((x, y), A(c))

    def px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < TW and 0 <= y < TH and in_diamond(x, y) <= 0.98:
            self.img.putpixel((x, y), A(c))

    def h(self, i):
        return h32(self.salt, i)


# ==================================================================================================
# The Cubicle Farm
# ==================================================================================================

CU = hx({
    "carpet": "4d5563", "carpet_hi": "5a6372", "carpet_lo": "424956", "fleck": "6d7890", "seam": "353b46",
    "coffee": "5e4632", "coffee_lo": "45321f",
    "dry": "c6bb9e", "dry_hi": "d6cdb3", "dry_lo": "a99e82", "dry_dk": "8c8268", "base": "3d3a36",
    "cap": "5e5a54", "cap_hi": "6c6861", "cap_lo": "4d4a45",
    "fabric": "56677d", "fabric_lo": "47566a", "trim": "b3b8c0", "trim_lo": "858b94",
    "white": "f2f2ee", "red": "d9493e", "blue": "3b6fd1", "green": "3f9a5c",
    "poster": "1f3557", "poster_y": "f2c14e", "vent": "8e9096", "vent_dk": "55575d",
    "void": "0b0e18", "cable": "26304d", "cable_hi": "36436b", "led_g": "63f08a", "led_r": "ff5a4f",
    "case": "d8d2c0", "case_hi": "e8e3d4", "case_lo": "aca592", "screen": "5fb4ff", "screen_hi": "b8e2ff",
    "desk": "9a7b55", "desk_hi": "b39168", "desk_lo": "7a5f40", "metal": "4a4d55", "metal_hi": "6a6e78",
    "pot": "c46a3c", "pot_lo": "9a4e2a", "leaf": "3f8a4a", "leaf_hi": "6cbf5a", "leaf_lo": "2c6436",
    "water": "8fd0ff", "water_hi": "d0eeff", "copier": "dcd8ce", "copier_hi": "ecebe4", "copier_lo": "a8a49a",
    "copier_dk": "5e5c58", "vblue": "2f6bff", "card": "b08a5a", "card_hi": "c9a271", "card_lo": "8a6a42",
})
PART_H = 16  # partitions are shoulder height, lower than the 24 px walls


def cu_floor(variant):
    def fn(x, y, u, v):
        if u < 0.045 or v < 0.045:
            return CU["seam"]
        # Carpet tiles quarter-turned: A and B have the pile at right angles, so random placement makes
        # the office checkerboard.
        pile = v if variant != 1 else u
        c = CU["carpet"] if int(pile * 11) % 2 else mix(CU["carpet"], CU["carpet_lo"], 0.6)
        n = h32(x, y, 5 + variant) % 17
        if n == 0:
            c = CU["fleck"]
        elif n == 1:
            c = CU["carpet_hi"]
        if variant == 2:
            d = ((u - 0.6) ** 2 + (v - 0.38) ** 2) ** 0.5
            if d < 0.13:
                c = mix(c, CU["coffee"], 0.45 if d > 0.1 else 0.25)  # a faint ring, not a dropping
        return c
    return diamond(fn)


def cu_pit():
    def fn(x, y, u, v):
        c = CU["void"]
        k = v * 5 + 0.08 * (((u * 13 + v * 3) % 6.283) - 3.14) / 3.14
        if abs(k - round(k)) < 0.07:
            c = CU["cable_hi"] if h32(x, y, 2) % 3 == 0 else CU["cable"]
        n = h32(x, y, 9) % 71
        if n == 0:
            c = CU["led_g"]
        elif n == 1:
            c = CU["led_r"]
        return c
    return diamond(fn)


def cu_face(variant, height):
    def face(u, vy, left):
        c = CU["dry"] if h32(int(u), int(vy), 3) % 11 else CU["dry_lo"]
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
            if row in (1, 3) and 4 <= u <= 11 and h32(int(u), row, 7) % 4:
                c = (CU["blue"], CU["red"])[row == 3]
            if row in (5, 6, 7) and u in (5, 7, 9, 11) and row >= 8 - (u - 3) // 2:
                c = CU["green"]  # a chart that only goes up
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
        if variant == "vent" and 11 <= u <= 14 and 9 <= vy < 15:
            d = ((u - 12.5) ** 2 + (vy - 12) ** 2) ** 0.5
            if d < 3:
                c = mix(c, CU["coffee"], 0.35 if d < 2.2 else 0.6)
        return c
    return face


def cu_part_face(u, vy, left):
    """The cubicle partition: fabric panels in aluminium trim, with a pinned memo."""
    if vy < 2 or u in (0, 15) or u == 8:
        return CU["trim"] if vy < 1 or u != 8 else CU["trim_lo"]
    if vy > PART_H - 2:
        return CU["metal"]
    c = CU["fabric"] if (u + int(vy)) % 2 else CU["fabric_lo"]
    if 3 <= u <= 6 and 4 <= vy < 9:
        c = CU["white"] if not (u == 5 and vy < 5) else CU["red"]
    return c


def cu_part_cap(x, y):
    return CU["trim"] if in_diamond(x, y, cy=TH // 2) > 0.72 else CU["fabric_lo"]


def cu_decal(side, variant):
    d = Decal(side, 3 + variant * 7)
    if variant == 0:
        # A drift of paperwork: a stack and loose sheets.
        for i in range(5):
            x, y = d.edge(0.15 + i * 0.17, 1.5 + d.h(i) % 3)
            for dx in range(3):
                for dy in range(2):
                    d.px(x + dx, y + dy, CU["white"] if (dx + dy + i) % 4 else CU["trim"])
        x, y = d.edge(0.5, 1.2)
        d.blob(x, y + 0.5, 2.6, CU["trim_lo"], CU["white"])
    else:
        # A tangle of cables and a power strip with a green light.
        for i in range(6):
            x, y = d.edge(0.1 + i * 0.15, 1.0 + (i % 3))
            d.blob(x, y, 1.1, CU["cable"] if i % 2 else CU["metal"])
        x, y = d.edge(0.55, 2.5)
        for dx in range(5):
            d.px(x + dx - 2, y, CU["white"])
            d.px(x + dx - 2, y + 1, CU["trim_lo"])
        d.px(x + 2, y, CU["led_g"])
    return d.img


def cracked_cap(cap, dark, salt):
    """A cap with a zigzag crack across it (cracked walls: ArenaTiles.CRACKED_WALL)."""
    def fn(x, y):
        k = 8 + (3 if (x // 4) % 2 else -1) * 0.6 + (h32(x // 3, salt) % 3 - 1) * 0.7
        if abs(y - k + (x - 16) * 0.12) < 0.6 and 5 < x < 27:
            return dark
        return cap(x, y)
    return fn


def jag(u, vy, salt):
    """A little roughness for torn and broken edges."""
    return (h32(int(u), int(vy), salt) % 5) * 0.06


CU_PINK, CU_PINK_HI, CU_TAPE = hexc("d98ea3"), hexc("f3c4d0"), hexc("f2c14e")


def cu_caution(u, vy, u0, v0):
    """A small yellow-and-black 'out of order' sticker with its top-left at (u0, v0); None outside it."""
    if u0 <= u < u0 + 4 and v0 <= vy < v0 + 3:
        return CU["base"] if (int(u) + int(vy)) % 3 == 0 else CU_TAPE
    return None


def cu_cracked_face(u, vy, left):
    """Drywall with a fist-shaped hole: studs and insulation behind it, and a sticker that says so."""
    c = cu_face("plain", WALL_H)(u, vy, left)
    d = ((u - 8) / 4.2) ** 2 + ((vy - 12) / 5.5) ** 2 - jag(u, vy, 41)
    if d < 1:
        c = CU["void"] if u not in (5, 10) else CU["desk_lo"]
        if u not in (5, 10) and h32(int(u), int(vy), 43) % 3 == 0:
            c = CU_PINK if vy > 12 else CU_PINK_HI
    elif d < 1.35:
        c = CU["dry_dk"] if d < 1.15 else CU["dry_lo"]
    s = cu_caution(u, vy, 1, 3)
    return s if s else c


def cu_part_cracked_face(u, vy, left):
    """A partition that has had a bad quarter: a rip down the fabric with the stuffing showing, and a bent
    top rail. Shoulder height, like the rest of the cubicles."""
    c = cu_part_face(u, vy, left)
    width = 2.4 - abs(vy - 8) * 0.18
    if 2 <= vy < PART_H - 2 and abs(u - (5.5 + vy * 0.35)) < width + jag(u, vy, 47):
        n = h32(int(u), int(vy), 31) % 5
        c = CU["void"] if n < 2 else (CU_PINK if n < 4 else CU_PINK_HI)
    if vy < 2 and 7 <= u <= 10:
        c = CU["void"] if vy >= 1 else CU["trim_lo"]
    s = cu_caution(u, vy, 11, 9)
    return s if s else c


def cubicle_tiles():
    cap = noise_cap(CU["cap"], CU["cap_hi"], CU["cap_lo"])
    face = cu_face("plain", WALL_H)
    low_face = cu_face("plain", LOW_H)
    return [cu_floor(0), cu_floor(1), cu_floor(2), cu_pit(), block(WALL_H, cap, face), block(LOW_H, cap, low_face),
            block(WALL_H, cap, cu_face("whiteboard", WALL_H)), block(WALL_H, cap, cu_face("poster", WALL_H)),
            block(WALL_H, cap, cu_face("vent", WALL_H))] \
        + [wedge(WALL_H, k, cap, face, CU["cap_hi"]) for k in WEDGES] \
        + [wedge(LOW_H, k, cap, low_face, CU["cap_hi"]) for k in WEDGES] \
        + [cu_decal(s, v) for s in ("nw", "ne") for v in (0, 1)] \
        + [block(PART_H, cu_part_cap, cu_part_face),
           block(WALL_H, cracked_cap(cap, CU["base"], 3), cu_cracked_face),
           block(PART_H, cracked_cap(cu_part_cap, CU["void"], 5), cu_part_cracked_face)]


# ==================================================================================================
# Hollowmere Manor
# ==================================================================================================

MA = hx({
    "wood": "5a3a28", "wood_hi": "6e4a33", "wood_lo": "4a2f20", "wood_dk": "33201a", "gap": "22150f",
    "burg": "6e1f2e", "burg_hi": "8a2a3c", "burg_lo": "4e1522", "gold": "c9a24a", "gold_hi": "ead07a",
    "gold_lo": "8f6f2c", "paper": "4f1a27", "paper_hi": "65243a", "panel": "4a2c20", "panel_hi": "6a4030",
    "panel_lo": "38211a", "crown": "2f1d18", "cap": "3b2722", "cap_hi": "4a332c", "cap_lo": "2e1e1a",
    "glass": "33416e", "glass_hi": "7d8fd0", "ivory": "efe6d2", "ivory_lo": "c9bea4",
    "void": "0a0610", "dust": "1d1428", "sheet": "d8d4ca", "sheet_lo": "aaa499", "skin": "e6d3c0",
    "paint": "1e1a2a", "navy": "2b3f6e",
})


def ma_floor(variant):
    def fn(x, y, u, v):
        j = int(v * 6)
        if v * 6 - j < 0.14:
            return MA["gap"]
        k = (u + (j % 2) * 0.25 + (h32(j, 0, 3) % 3) * 0.08) / 0.5
        i = int(k)
        if k - i < 0.05:
            return MA["gap"]
        c = (MA["wood"], MA["wood_hi"], MA["wood_lo"], MA["wood"], MA["wood_lo"])[h32(i, j, 11 + variant) % 5]
        if h32(x, y, 4) % 23 == 0:
            c = MA["wood_dk"]
        if variant == 1 and ((u - 0.5) ** 2 + (v - 0.5) ** 2) < 0.06 and h32(x, y, 8) % 3:
            c = mix(c, MA["ivory_lo"], 0.18)  # scuffed by a century of pacing
        if variant == 2 and h32(x // 2, y, 6) % 19 == 0:
            c = MA["burg_hi"]  # a rose petal; the props department buys them by the sack
        return c
    return diamond(fn)


def ma_pit():
    return diamond(lambda x, y, u, v: MA["dust"] if h32(x // 2, y, 7) % 19 == 0 else MA["void"])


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
            if u in (4, 11) or vy >= 13 or (vy < 4 and abs(u - 7.5) > (vy - 1) * 1.8) or u in (7, 8) or int(vy) == 8:
                c = MA["crown"]
            else:
                c = MA["glass_hi"] if (u + int(vy)) % 5 == 0 or (u < 7 and vy < 7) else MA["glass"]
        if variant == "window" and u in (2, 3, 12, 13) and 2 <= vy < 14:
            c = MA["burg"] if u in (3, 12) else MA["burg_lo"]  # curtains
        return c
    return face


def ma_decal(side, variant):
    d = Decal(side, 11 + variant * 7)
    if variant == 0:
        # Fallen plaster and a curl of torn wallpaper.
        for i in range(6):
            x, y = d.edge(0.12 + i * 0.14, 1.2 + d.h(i) % 4)
            d.blob(x, y, 1.3 + (d.h(i + 4) % 2) * 0.6, MA["ivory_lo"], MA["ivory"])
        x, y = d.edge(0.6, 1.0)
        d.blob(x, y, 2.0, MA["burg_lo"], MA["paper_hi"])
    else:
        # A stack of unread scripts and a stray one.
        x, y = d.edge(0.45, 2.0)
        for k, col in enumerate((MA["navy"], MA["burg"], MA["gold_lo"], MA["burg_hi"])):
            for dx in range(5):
                d.px(x + dx - 2, y - k, col if dx not in (0,) else scale(col, 0.7))
        x, y = d.edge(0.8, 3.0)
        for dx in range(3):
            d.px(x + dx, y, MA["ivory"])
    return d.img


def ma_cracked_face(u, vy, left):
    """The wallpaper has given up: a big curl peeled back from cracked plaster and lath, and the wainscot
    panel below split open on a draught."""
    c = ma_face("plain", WALL_H)(u, vy, left)
    if 2 <= vy < 14:
        d = ((u - 7.5) / 5.2) ** 2 + ((vy - 8) / 4.8) ** 2 - jag(u, vy, 51)
        if d < 1:
            c = MA["ivory_lo"] if h32(int(u), int(vy), 53) % 6 else MA["ivory"]
            if int(vy) % 3 == 0 and d > 0.25:
                c = MA["wood_lo"]  # lath showing through
            if abs((vy - 4) - (u - 4) * 0.8) < 0.6 or abs((vy - 11) + (u - 10) * 0.7) < 0.6:
                c = MA["gap"]  # the cracks
        elif d < 1.3 and vy > 8:
            c = MA["paper_hi"] if u < 7.5 else MA["burg_hi"]  # the curl, catching the light
    if vy >= 15 and abs(u - (8 + (vy - 15) * 0.4)) < 0.8 + jag(u, vy, 55):
        c = MA["void"]
    return c


def manor_tiles():
    cap = noise_cap(MA["cap"], MA["cap_hi"], MA["cap_lo"])
    face = ma_face("plain", WALL_H)
    low_face = ma_face("plain", LOW_H)
    return [ma_floor(0), ma_floor(1), ma_floor(2), ma_pit(), block(WALL_H, cap, face), block(LOW_H, cap, low_face),
            block(WALL_H, cap, ma_face("portrait", WALL_H)), block(WALL_H, cap, ma_face("sconce", WALL_H)),
            block(WALL_H, cap, ma_face("window", WALL_H))] \
        + [wedge(WALL_H, k, cap, face, MA["cap_hi"]) for k in WEDGES] \
        + [wedge(LOW_H, k, cap, low_face, MA["cap_hi"]) for k in WEDGES] \
        + [ma_decal(s, v) for s in ("nw", "ne") for v in (0, 1)] \
        + [None, block(WALL_H, cracked_cap(cap, MA["gap"], 7), ma_cracked_face)]


# ==================================================================================================
# The Ossuary Set
# ==================================================================================================

OS = hx({
    "earth": "3d342d", "earth_lo": "2f2822", "stone": "57504a", "stone_hi": "6a6259", "stone_lo": "45403a",
    "grout": "231e1a", "bone": "e8dcc0", "bone_mid": "c9bb9a", "bone_lo": "9c8e72", "socket": "1c1612",
    "rock": "4e4842", "rock_hi": "625b53", "rock_lo": "3a3530", "rock_dk": "26221f", "niche": "17120f",
    "pit": "160a0a", "pit_hi": "2e1414", "violet": "9f8cff",
})


def os_floor(variant):
    def fn(x, y, u, v):
        if variant == 2:
            # A grave slab: one stone with an engraved border.
            if u < 0.06 or v < 0.06 or u > 0.94 or v > 0.94:
                return OS["grout"]
            if (abs(u - 0.18) < 0.03 or abs(u - 0.82) < 0.03 or abs(v - 0.18) < 0.035 or abs(v - 0.82) < 0.035) \
                    and 0.15 < u < 0.85 and 0.15 < v < 0.85:
                return OS["stone_lo"]
            return OS["stone_hi"] if h32(x, y, 3) % 13 == 0 else OS["stone"]
        U, V = u * 2 + (0.18 if int(v * 2) % 2 else 0), v * 2
        fu, fv = U % 1.0, V % 1.0
        if fu < 0.1 or fv < 0.1:
            return OS["earth"] if h32(x, y, 2) % 4 else OS["earth_lo"]
        c = (OS["stone"], OS["stone_lo"], mix(OS["stone"], OS["stone_hi"], 0.5))[h32(int(U), int(V), 5) % 3]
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
        n = h32(x // 2, y, 13) % 31
        return OS["pit_hi"] if n == 0 else (OS["bone_lo"] if n == 1 else OS["pit"])
    return diamond(fn)


def os_rock(u, vy, salt=0):
    n = h32(int(u) // 3 + salt, int(vy) // 3, 17) % 7
    c = (OS["rock"], OS["rock_hi"], OS["rock_lo"], OS["rock"], OS["rock_lo"], OS["rock"], OS["rock_dk"])[n]
    if h32(int(u), int(vy), 23) % 19 == 0:
        c = OS["rock_dk"]
    return c


def skull_px(lu, lv):
    rows = (".bb.", "bbbb", "s.s.", ".bb.")
    lu, lv = int(lu), int(lv)
    if not (0 <= lu < 4 and 0 <= lv < 4):
        return None
    ch = rows[lv][lu]
    if ch == "b":
        return OS["bone"] if lu < 2 else OS["bone_mid"]
    return OS["socket"] if ch == "s" else OS["bone_lo"]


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
            if not (vy < 8 and abs(u - 7.5) > (vy - 5) * 2.2):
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


def os_decal(side, variant):
    d = Decal(side, 23 + variant * 7)
    if variant == 0:
        # Bones swept against the wall, and a skull keeping an eye on them.
        for i in range(6):
            x, y = d.edge(0.1 + i * 0.15, 1.2 + d.h(i) % 3)
            for k in range(4):
                d.px(x + k, y + (k * (1 if i % 2 else -1)) * 0.4, OS["bone_mid"] if k % 3 else OS["bone"])
        x, y = d.edge(0.55, 2.5)
        d.blob(x, y, 2.2, OS["bone_mid"], OS["bone"])
        d.px(x - 1, y, OS["socket"])
        d.px(x + 1, y, OS["socket"])
    else:
        # A pool of old wax with two guttered stubs.
        for i in range(4):
            x, y = d.edge(0.2 + i * 0.18, 2 + (i % 2))
            d.blob(x, y, 2.6 - (i % 2) * 0.5, FLAME["wax_lo"], FLAME["wax"])
        for t in (0.35, 0.65):
            x, y = d.edge(t, 2.0)
            d.px(x, y - 1, FLAME["wax"])
            d.px(x, y - 2, FLAME["wax"])
            d.px(x, y - 3, OS["socket"])
    return d.img


def os_cracked_face(u, vy, left):
    """A bricked-up arch: newer, paler stones in crumbling mortar, a few already gone, one skull used as
    filler. It says 'there was a doorway here' without saying it."""
    c = os_face("rock", WALL_H)(u, vy, left)
    top = 4 + ((u - 7.5) / 5.5) ** 2 * 4  # the arch
    if not (1.5 <= u <= 13.5 and top <= vy < WALL_H - 1):
        return c
    if u < 2.5 or u > 12.5 or vy < top + 1:
        return OS["bone_lo"]  # the arch's rim
    course = int((vy - 4) // 3)
    su = u + (2 if course % 2 else 0)
    if (vy - 4) % 3 < 1 or su % 4 < 1:
        return OS["grout"] if h32(int(u), int(vy), 61) % 4 else OS["earth_lo"]
    stone = h32(int(su // 4), course, 63)
    if stone % 7 == 0:
        return OS["niche"]  # a stone already gone
    if course == 3 and int(su // 4) == 2:
        sk = skull_px(su % 4, (vy - 4) % 3 + 0.5)
        if sk:
            return sk
    return (OS["stone_hi"], OS["stone"], mix(OS["stone_hi"], OS["bone_lo"], 0.4))[stone % 3]


def ossuary_tiles():
    face = os_face("rock", WALL_H)
    low_face = os_face("rock", LOW_H)
    return [os_floor(0), os_floor(1), os_floor(2), os_pit(), block(WALL_H, os_cap, face),
            block(LOW_H, os_cap, low_face),
            block(WALL_H, os_cap, os_face("skulls", WALL_H)), block(WALL_H, os_cap, os_face("candles", WALL_H)),
            block(WALL_H, os_cap, os_face("femurs", WALL_H))] \
        + [wedge(WALL_H, k, os_cap, face, OS["rock_hi"]) for k in WEDGES] \
        + [wedge(LOW_H, k, os_cap, low_face, OS["rock_hi"]) for k in WEDGES] \
        + [os_decal(s, v) for s in ("nw", "ne") for v in (0, 1)] \
        + [None, block(WALL_H, cracked_cap(os_cap, OS["niche"], 9), os_cracked_face)]


# ==================================================================================================
# Props: breakable skins and lamp stands, one 48x64 frame each, feet at PROP_ANCHOR
# ==================================================================================================

def P(cx, cy, ix, iy, z=0.0):
    """Iso point: ix runs down-right, iy down-left, z up. A full tile is ix, iy in -8..8."""
    return (cx + ix - iy, cy + (ix + iy) / 2 - z)


class Prop:
    def __init__(self):
        self.img = blank(PROP_W, PROP_H)
        self.ax, self.ay = PROP_ANCHOR
        self.d = ImageDraw.Draw(self.img)
        self.flames: list[tuple[int, int]] = []  # flame tips relative to the feet, for the glow in game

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

    def ell(self, x0, y0, x1, y1, c):
        self.d.ellipse((x0, y0, x1, y1), fill=A(c))

    def line(self, pts, c, width=1):
        self.d.line(pts, fill=A(c), width=width)

    def dot(self, x, y, c):
        put(self.img, x, y, c)

    def flame(self, x, y):
        self.rect(x, y - 2, x + 1, y - 1, FLAME["flame"])
        self.dot(x, y - 3, FLAME["flame_hi"])
        self.dot(x + 1, y - 1, FLAME["flame_o"])
        self.flames.append((x - self.ax, y - 2 - self.ay))

    def done(self):
        self.img = ms.outline(self.img)
        return self


def desk(back=False):
    """A cubicle desk. The monitor sits against the partition and faces the chair: `back` turns it
    round (screen towards -iy, away from the camera), for desks on the far side of a spine."""
    s = Prop()
    s.box(9, 6, 8, CU["desk_hi"], CU["desk"], CU["desk_lo"])
    if back:
        s.box(3, 1.5, 1, CU["metal_hi"], CU["metal"], CU["metal"], z0=8, ox=3, oy=-4)
        p = s.box(4, 3.5, 8, CU["case_hi"], CU["case"], CU["case_lo"], z0=8, ox=-2, oy=1)
        for z in (2.5, 4, 5.5):  # vents on the case's back
            s.line([p(-2.5, 3.5, z), p(2.5, 3.5, z)], CU["case_lo"])
        s.box(1, 1, 3, CU["white"], CU["red"], CU["red"], z0=8, ox=6, oy=2)  # mug
        return s.done()
    p = s.box(4, 3.5, 8, CU["case_hi"], CU["case"], CU["case_lo"], z0=8, ox=-2, oy=-1)
    s.poly([p(-3, 3.5, 1.5), p(3, 3.5, 1.5), p(3, 3.5, 6.5), p(-3, 3.5, 6.5)], CU["screen"])
    s.poly([p(-2, 3.5, 4.5), p(0.5, 3.5, 4.5), p(0.5, 3.5, 5.5), p(-2, 3.5, 5.5)], CU["screen_hi"])
    s.box(3, 1.5, 1, CU["metal_hi"], CU["metal"], CU["metal"], z0=8, ox=3, oy=4)
    s.box(1, 1, 3, CU["white"], CU["red"], CU["red"], z0=8, ox=6, oy=-1)  # mug
    return s.done()


def desk_back():
    return desk(back=True)


def plant():
    s = Prop()
    s.box(3.5, 3.5, 6, CU["pot"], CU["pot"], CU["pot_lo"])
    for (x, y, r, c) in ((24, 42, 5, CU["leaf_lo"]), (20, 45, 4, CU["leaf"]), (28, 44, 4, CU["leaf"]),
                         (24, 37, 4, CU["leaf"]), (21, 40, 3, CU["leaf_hi"]), (27, 39, 2.5, CU["leaf_hi"])):
        disc(s.img, x, y, r, c)
    return s.done()


def cooler():
    s = Prop()
    p = s.box(4, 4, 13, CU["copier_hi"], CU["copier"], CU["copier_lo"])
    s.poly([p(-1, 4, 6), p(1, 4, 6), p(1, 4, 8), p(-1, 4, 8)], CU["vblue"])
    disc(s.img, 24, 37, 4.5, CU["water"])
    s.rect(22, 34, 23, 36, CU["water_hi"])
    s.rect(23, 40, 25, 42, CU["water"])
    return s.done()


def copier():
    s = Prop()
    p = s.box(9, 6, 10, CU["copier_hi"], CU["copier"], CU["copier_lo"])
    s.box(8, 5, 2, CU["copier_dk"], CU["copier_lo"], CU["copier_dk"], z0=10)
    s.poly([p(-6, 6, 4), p(6, 6, 4), p(6, 6, 5), p(-6, 6, 5)], CU["copier_lo"])
    s.poly([p(9, -4, 3), p(9, 2, 3), p(9, 2, 6), p(9, -4, 6)], CU["white"])  # paper tray
    x, y = p(5, 6, 8)
    s.dot(int(x), int(y), CU["led_g"])
    return s.done()


def archive_box():
    """The Cubicle Farm's crate: an archive box of documents nobody will read."""
    s = Prop()
    p = s.box(6, 5, 8, CU["card_hi"], CU["card"], CU["card_lo"])
    s.box(6.5, 5.5, 2, CU["card_hi"], CU["card"], CU["card_lo"], z0=8)
    s.poly([p(-2, 5, 3), p(2, 5, 3), p(2, 5, 6), p(-2, 5, 6)], CU["white"])
    return s.done()


def dust_sheet():
    """Hollowmere's crate: furniture under a dust sheet."""
    s = Prop()
    s.ell(14, 42, 34, 58, MA["sheet_lo"])
    s.ell(14, 39, 32, 55, MA["sheet"])
    s.ell(18, 33, 30, 46, MA["sheet"])
    s.line([(21, 45), (19, 56)], MA["sheet_lo"])
    s.line([(28, 43), (30, 55)], MA["sheet_lo"])
    s.rect(17, 56, 18, 57, MA["wood_dk"])
    s.rect(30, 56, 31, 57, MA["wood_dk"])
    return s.done()


def skull_pile():
    """The Ossuary's crate: a pile of skulls, stacked for the establishing shot."""
    s = Prop()
    for (x, y) in ((16, 53), (21, 54), (26, 54), (31, 53), (18, 49), (23, 50), (28, 49), (21, 45), (26, 45),
                   (24, 41)):
        disc(s.img, x, y, 2.6, OS["bone"] if (x + y) % 3 else OS["bone_mid"])
        s.dot(x - 1, y, OS["socket"])
        s.dot(x + 1, y, OS["socket"])
    return s.done()


def candelabra():
    s = Prop()
    s.box(3, 3, 2, MA["gold_hi"], MA["gold"], MA["gold_lo"])
    s.rect(23, 32, 24, 54, MA["gold"])
    s.dot(24, 40, MA["gold_lo"])
    s.rect(17, 34, 30, 34, MA["gold"])
    s.rect(17, 33, 18, 33, MA["gold_lo"])
    s.rect(29, 33, 30, 33, MA["gold_lo"])
    for (x, top, bottom) in ((17, 28, 32), (23, 25, 31), (29, 28, 32)):
        s.rect(x, top, x + 1, bottom, FLAME["wax"])
        s.flame(x, top)
    return s.done()


def candles():
    s = Prop()
    s.ell(13, 51, 35, 60, FLAME["wax_lo"])
    s.ell(15, 52, 33, 58, FLAME["wax"])
    for (dx, dy, hgt) in ((-8, 1, 6), (-3, -2, 11), (2, -1, 8), (7, 2, 4), (-1, 3, 5), (5, -3, 13)):
        x, y = 24 + dx, 56 + dy // 2 - 1
        s.rect(x, y - hgt, x + 1, y, FLAME["wax"])
        s.dot(x + 1, y - hgt + 1, FLAME["wax_lo"])
        s.flame(x, y - hgt)
    return s.done()


STAFF = hx({
    "burg": "7e2438", "burg_hi": "a03650", "burg_lo": "561626", "marble": "e8e2d6", "marble_lo": "c4bcae",
    "gold": "d4af37", "gold_hi": "f6dc7a", "gold_lo": "9c7c22", "plaque": "1c1a22", "screen": "0b2228",
    "cyan": "5ff0ff", "cyan_lo": "2a8a98",
    "oak": "8a5a32", "oak_hi": "a8743f", "oak_lo": "623e22", "paper": "f2ece0", "paper_lo": "cfc6b4",
    "ink": "3a2a20", "pennant": "ff9e4d", "pennant_lo": "d06a24", "pole": "4a3a2c", "rope": "c8a868",
})


def concierge_desk():
    """The Green Room concierge's counter: burgundy panelling, a marble top with a gold lip, a brass
    service bell, a little cyan till and a plaque. The concierge (a sprite) stands behind it."""
    s = Prop()
    p = s.box(10, 4, 9, STAFF["marble"], STAFF["burg"], STAFF["burg_lo"])
    for ix in (-6, -2, 2, 6):                                                    # panelling
        s.line([p(ix, 4, 1.5), p(ix, 4, 7.5)], STAFF["burg_lo"])
    s.line([p(-10, 4, 8), p(10, 4, 8)], STAFF["burg_hi"])
    s.box(10.5, 4.5, 1, STAFF["marble"], STAFF["gold"], STAFF["gold_lo"], z0=9)  # the top, gold lip
    s.poly([p(-3.5, 4, 3), p(3.5, 4, 3), p(3.5, 4, 6.5), p(-3.5, 4, 6.5)], STAFF["gold"])
    s.poly([p(-2.8, 4, 3.6), p(2.8, 4, 3.6), p(2.8, 4, 5.9), p(-2.8, 4, 5.9)], STAFF["plaque"])
    s.line([p(-2, 4, 4.8), p(2, 4, 4.8)], STAFF["gold_hi"])                      # "CONCIERGE", in brass
    t = s.box(2.5, 1.5, 3, STAFF["cyan_lo"], STAFF["plaque"], STAFF["plaque"], z0=10, ox=-5, oy=-1)  # the till
    s.poly([t(-2, 1.5, 0.8), t(2, 1.5, 0.8), t(2, 1.5, 2.6), t(-2, 1.5, 2.6)], STAFF["screen"])
    x, y = t(0, 1.5, 1.8)
    s.rect(round(x) - 1, round(y), round(x) + 1, round(y), STAFF["cyan"])
    bx, by = P(s.ax, s.ay, 5, 0, 10)                                             # service bell
    s.ell(bx - 3, by - 1, bx + 3, by + 1, STAFF["gold_lo"])
    s.ell(bx - 2.5, by - 4, bx + 2.5, by + 0.5, STAFF["gold"])
    s.dot(round(bx) - 1, round(by) - 3, STAFF["gold_hi"])
    s.rect(round(bx), round(by) - 5, round(bx), round(by) - 4, STAFF["gold_lo"])
    return s.done()


def guild_lectern():
    """A Guild Hall coach's stand: an oak lectern with the guild's ledger open on it and the guild
    pennant on a pole behind."""
    s = Prop()
    px, py = P(s.ax, s.ay, -5, -4, 0)                                            # the pennant pole
    s.rect(round(px), round(py) - 44, round(px) + 1, round(py), STAFF["pole"])
    s.ell(round(px) - 1, round(py) - 46, round(px) + 2, round(py) - 43, STAFF["gold"])
    top = round(py) - 41
    s.poly([(px + 2, top), (px + 15, top + 4), (px + 2, top + 10)], STAFF["pennant"])
    s.poly([(px + 2, top + 6), (px + 15, top + 4), (px + 2, top + 10)], STAFF["pennant_lo"])
    s.ell(px + 4, top + 3, px + 8, top + 7, STAFF["gold"])                         # the guild seal
    s.dot(round(px) + 6, top + 5, STAFF["gold_lo"])
    s.box(5, 4, 2, STAFF["oak_hi"], STAFF["oak"], STAFF["oak_lo"])               # foot
    s.box(1.8, 1.8, 10, STAFF["oak_hi"], STAFF["oak"], STAFF["oak_lo"], z0=2)    # stem
    p = s.box(6, 4.5, 2, STAFF["oak_hi"], STAFF["oak"], STAFF["oak_lo"], z0=12)  # desk
    s.poly([p(-5, -3.5, 2), p(0, -3.5, 2.6), p(0, 3.5, 2.6), p(-5, 3.5, 2)], STAFF["paper"])   # the ledger, open
    s.poly([p(0, -3.5, 2.6), p(5, -3.5, 2), p(5, 3.5, 2), p(0, 3.5, 2.6)], STAFF["paper_lo"])
    for iy in (-1.5, 1.5):
        s.line([p(-4, iy, 2.2), p(-1, iy, 2.5)], STAFF["ink"])
    s.line([p(0, -3.5, 2.6), p(0, 3.5, 2.6)], STAFF["oak_lo"])
    rx, ry = p(2.5, 3.6, 2.3)
    s.rect(round(rx), round(ry), round(rx), round(ry) + 4, STAFF["pennant"])     # bookmark ribbon
    return s.done()


# --- Safe-room furniture: the Green Room is a TV green room (a lounge backstage), the Guild Hall a gym ---

FURN = hx({
    "velvet": "3f7a4e", "velvet_hi": "5a9a68", "velvet_lo": "2b5838", "velvet_dk": "1f4229",
    "wood": "6b4a3a", "wood_hi": "8a6450", "wood_lo": "4c3226", "mirror": "a9d8e6", "mirror_hi": "e4f6fb",
    "bulb": "fff2b0", "bulb_lo": "e8c860", "cloth": "eeeae0", "cloth_lo": "c9c3b4", "cloth_dk": "a8a192",
    "chrome": "c8ccd4", "chrome_lo": "8a8f9a", "chrome_dk": "5a5f6a", "urn": "9aa0aa",
    "donut_box": "f29ab8", "donut_box_lo": "c86e90", "donut": "d9a05b", "icing": "ff7fb0",
    "apple": "d9493e", "lemon": "f2d34e", "grape": "7a4fb0", "bowl": "e0d8c8",
    "sequin": "f2c14e", "sequin_lo": "b8862a", "cape": "c23f3f", "cape_lo": "8a2626", "suit": "6a4fa8",
    "suit_lo": "4a3478", "denim": "3b6fd1", "denim_lo": "2a4f99",
    "tv": "23252e", "tv_lo": "15161c", "screen": "1d5a6e", "screen_hi": "5ff0ff", "onair": "ff4f4f",
    "oak": "8a5a32", "oak_hi": "a8743f", "oak_lo": "623e22", "steel": "d0d6de", "steel_lo": "8c949e",
    "iron": "3a3d45", "iron_hi": "5a5e68", "straw": "d8b86a", "straw_lo": "a88a42", "straw_dk": "86692e",
    "red": "d9493e", "white": "f2f2ee", "yellow": "f2c14e", "blue": "3b6fd1", "board": "f4f4f0",
    "board_lo": "c8c8c2", "marker_r": "d9493e", "marker_b": "2f5fc0", "towel": "f2f2ee", "towel_s": "3b6fd1",
    "bottle": "7fd0ff",
})


def gr_sofa():
    """A green-room couch in tired green velvet, cushions dented by every contestant who sat in it once."""
    s = Prop()
    s.box(7, 1.4, 11, FURN["velvet_hi"], FURN["velvet"], FURN["velvet_lo"], oy=-3.6)          # backrest
    s.box(1.4, 4.5, 7, FURN["velvet_hi"], FURN["velvet"], FURN["velvet_lo"], ox=-7)           # arms
    p = s.box(5.6, 3.6, 5, FURN["velvet_hi"], FURN["velvet"], FURN["velvet_lo"], oy=0.8)      # seat
    s.line([p(0, -3.6, 5), p(0, 3.6, 5)], FURN["velvet_dk"])                                   # two cushions
    s.box(1.4, 4.5, 7, FURN["velvet_hi"], FURN["velvet"], FURN["velvet_lo"], ox=7)
    s.box(1.5, 1, 3.5, FURN["donut_box"], FURN["donut_box_lo"], FURN["donut_box_lo"], z0=5, ox=-3, oy=0)  # a pillow
    for ix in (-7, 7):
        for iy in (-4, 4):
            x, y = P(s.ax, s.ay, ix, iy)
            s.rect(round(x), round(y), round(x), round(y) + 1, FURN["wood_lo"])                   # stubby feet
    return s.done()


def gr_vanity():
    """A make-up mirror ringed with bulbs, on a little table of powder, brushes and lanyards."""
    s = Prop()
    p = s.box(6.5, 3.2, 8, FURN["wood_hi"], FURN["wood"], FURN["wood_lo"], oy=0.5)
    s.line([p(-6.5, 3.2, 4), p(6.5, 3.2, 4)], FURN["wood_lo"])                                 # drawer line
    q = lambda ix, z: P(s.ax, s.ay, ix, -2.5, z)  # the mirror stands at the table's back
    s.poly([q(-6, 8), q(6, 8), q(6, 23), q(-6, 23)], FURN["wood_lo"])
    s.poly([q(-4.8, 9.5), q(4.8, 9.5), q(4.8, 21.5), q(-4.8, 21.5)], FURN["mirror"])
    s.poly([q(-3.5, 13), q(-1.5, 13), q(1, 20), q(-1, 20)], FURN["mirror_hi"])                # a glint
    for ix in (-5.4, -1.8, 1.8, 5.4):
        x, y = q(ix, 22.4)
        disc(s.img, x, y, 1.1, FURN["bulb"])
    for z in (11, 14.5, 18):
        for ix in (-5.4, 5.4):
            x, y = q(ix, z)
            disc(s.img, x, y, 1.1, FURN["bulb"])
    s.box(1, 1, 2, FURN["cape"], FURN["cape_lo"], FURN["cape_lo"], z0=8, ox=3, oy=1.5)       # lipstick, powder
    s.box(1.6, 1.6, 1, FURN["cloth"], FURN["cloth_lo"], FURN["cloth_lo"], z0=8, ox=-3, oy=1)
    return s.done()


def gr_snacks():
    """Craft services: a cloth-draped table, a coffee urn, a box of donuts and a fruit bowl for show."""
    s = Prop()
    p = s.box(8, 5, 8, FURN["cloth"], FURN["cloth_lo"], FURN["cloth_dk"])
    for ix in (-4, 0, 4):                                                                      # cloth folds
        s.line([p(ix, 5, 1), p(ix, 5, 6)], FURN["cloth_dk"])
    for iy in (-2, 2):
        s.line([p(8, iy, 1), p(8, iy, 6)], FURN["cloth_lo"])
    u = s.box(1.8, 1.8, 7, FURN["chrome"], FURN["urn"], FURN["chrome_lo"], z0=8, ox=-5, oy=-2.5)  # coffee urn
    s.box(2.1, 2.1, 1, FURN["chrome_dk"], FURN["chrome_dk"], FURN["chrome_dk"], z0=15, ox=-5, oy=-2.5)
    x, y = u(0, 1.8, 2)
    s.rect(round(x), round(y), round(x), round(y) + 1, FURN["iron"])                            # tap
    d = s.box(3.5, 2.6, 1.6, FURN["donut_box"], FURN["donut_box_lo"], FURN["donut_box_lo"], z0=8, ox=1.5, oy=1.5)
    for (ix, iy) in ((-1.8, -1.2), (0, -1.2), (1.8, -1.2), (-1.8, 1.2), (1.8, 1.2)):
        x, y = d(ix, iy, 1.6)
        disc(s.img, x, y, 1.1, FURN["donut"])
        s.dot(round(x), round(y) - 1, FURN["icing"])
    bx, by = P(s.ax, s.ay, 5, -2.5, 9)                                                         # fruit bowl
    s.ell(bx - 4, by - 1, bx + 4, by + 2, FURN["bowl"])
    for (dx, dy, c) in ((-2, -1, "apple"), (0, -2, "lemon"), (2, -1, "grape"), (1, 0, "apple")):
        disc(s.img, bx + dx, by + dy, 1.3, FURN[c])
    return s.done()


def gr_rack():
    """A wardrobe rail of costumes: sequins, a cape, a purple suit and somebody's own jeans."""
    s = Prop()
    for ix in (-7, 7):
        s.box(1.6, 3, 0.8, FURN["chrome"], FURN["chrome_lo"], FURN["chrome_dk"], ox=ix)        # feet
        x0, y0 = P(s.ax, s.ay, ix, 0, 0)
        s.rect(round(x0), round(y0) - 24, round(x0), round(y0), FURN["chrome_lo"])
    a = P(s.ax, s.ay, -7, 0, 24)
    b = P(s.ax, s.ay, 7, 0, 24)
    s.line([a, b], FURN["chrome"])
    for (ix, col, lo, long) in ((-4.8, "sequin", "sequin_lo", 13), (-1.6, "cape", "cape_lo", 17),
                                (1.6, "suit", "suit_lo", 14), (4.8, "denim", "denim_lo", 11)):
        hx_, hy = P(s.ax, s.ay, ix, 0, 24)
        s.line([(hx_, hy), (hx_, hy + 2)], FURN["chrome_dk"])                                 # hanger
        top, bot = hy + 2, hy + 2 + long
        s.poly([(hx_ - 3, top), (hx_ + 3, top), (hx_ + 4, bot), (hx_ - 4, bot)], FURN[col])
        s.line([(hx_ + 3, top), (hx_ + 4, bot)], FURN[lo])
        if col == "sequin":
            for k in range(3):
                s.dot(round(hx_) - 2 + 2 * k, round(top) + 3 + 3 * k, FURN["white"])
    return s.done()


def gr_tv():
    """The green-room monitor, showing the live feed, so contestants can watch themselves not be there."""
    s = Prop()
    s.box(3, 3, 1, FURN["iron_hi"], FURN["iron"], FURN["iron"])                               # base
    s.box(0.8, 0.8, 12, FURN["iron_hi"], FURN["iron"], FURN["iron"], z0=1)                     # pole
    p = s.box(8, 1.2, 11, FURN["tv"], FURN["tv"], FURN["tv_lo"], z0=12)
    s.poly([p(-7, 1.2, 1.2), p(7, 1.2, 1.2), p(7, 1.2, 9.8), p(-7, 1.2, 9.8)], FURN["screen"])
    for (ix, z, w, c) in ((-5, 7.5, 4, "screen_hi"), (-5, 5.5, 7, "screen_hi"), (-5, 3.5, 5, "screen_hi")):
        s.line([p(ix, 1.2, z), p(ix + w, 1.2, z)], FURN[c])
    x, y = p(5.2, 1.2, 8)
    disc(s.img, x, y, 1.2, FURN["onair"])                                                      # ON AIR dot
    return s.done()


def gh_weapon_rack():
    """A practice-weapon rack: a wooden sword, a blunted spear and an axe someone sharpened anyway."""
    s = Prop()
    s.box(8, 2, 1.5, FURN["oak_hi"], FURN["oak"], FURN["oak_lo"])                             # base
    for ix in (-7, 7):
        s.box(1, 1, 18, FURN["oak_hi"], FURN["oak"], FURN["oak_lo"], ox=ix, oy=-1)
    for z in (8, 16):
        s.box(7, 0.6, 1.2, FURN["oak_hi"], FURN["oak"], FURN["oak_lo"], z0=z, oy=-1)
    # Weapons leaning on the bars (screen space, from the base up).
    for (ix, lean, top, col, lo) in ((-4.5, -2, 24, "steel", "steel_lo"), (-0.5, 1, 30, "oak_lo", "oak_lo"),
                                     (3.5, 2, 21, "oak", "oak_lo")):
        bx, by = P(s.ax, s.ay, ix, 0.5, 1.5)
        tx, ty = bx + lean, by - top
        s.line([(bx, by), (tx, ty)], FURN[col], 2 if col == "steel" else 1)
        if col == "steel":                                                                     # sword guard + grip
            s.line([(bx + lean * 0.3 - 3, by - 7), (bx + lean * 0.3 + 3, by - 7)], FURN["iron"])
            s.line([(bx, by), (bx + lean * 0.2, by - 6)], FURN["wood_lo"])
        elif lean == 1:                                                                        # spear tip
            s.poly([(tx - 1.5, ty + 3), (tx + 1.5, ty + 3), (tx, ty - 2)], FURN["steel"])
        else:                                                                                  # axe head
            s.poly([(tx, ty + 1), (tx + 5, ty - 1), (tx + 5, ty + 6), (tx, ty + 4)], FURN["steel"])
            s.line([(tx + 5, ty - 1), (tx + 5, ty + 6)], FURN["steel_lo"])
    return s.done()


def gh_dummy():
    """A straw training dummy on a post, a target painted on its chest, its arms out for the hug it won't get."""
    s = Prop()
    s.box(4, 4, 2, FURN["oak_hi"], FURN["oak"], FURN["oak_lo"])                               # stand
    x0, y0 = P(s.ax, s.ay, 0, 0, 2)
    x0, y0 = round(x0), round(y0)
    s.rect(x0 - 1, y0 - 12, x0, y0, FURN["oak_lo"])                                            # post
    s.ell(x0 - 6, y0 - 27, x0 + 5, y0 - 10, FURN["straw_lo"])                                  # body
    s.ell(x0 - 5, y0 - 27, x0 + 4, y0 - 11, FURN["straw"])
    s.line([(x0 - 11, y0 - 23), (x0 + 10, y0 - 23)], FURN["oak"], 2)                           # arms
    s.rect(x0 - 12, y0 - 24, x0 - 11, y0 - 21, FURN["straw_dk"])
    s.rect(x0 + 10, y0 - 24, x0 + 11, y0 - 21, FURN["straw_dk"])
    disc(s.img, x0, y0 - 31, 4, FURN["straw"])                                                 # head
    s.line([(x0 - 2, y0 - 32), (x0 - 1, y0 - 32)], FURN["straw_dk"])
    s.line([(x0 + 1, y0 - 32), (x0 + 2, y0 - 32)], FURN["straw_dk"])
    disc(s.img, x0, y0 - 19, 3.5, FURN["white"])                                               # target
    disc(s.img, x0, y0 - 19, 2.3, FURN["red"])
    disc(s.img, x0, y0 - 19, 1, FURN["white"])
    for (dx, dy) in ((-4, -14), (3, -25), (-3, -24)):                                          # loose straw
        s.dot(x0 + dx, y0 + dy, FURN["straw_dk"])
    return s.done()


def gh_weights():
    """A two-tier dumbbell rack, chrome bars and black plates, and a red kettlebell on the floor beside it."""
    s = Prop()
    for ix in (-7, 7):                                                                         # side frames
        s.box(0.7, 3, 9, FURN["steel"], FURN["steel_lo"], FURN["chrome_dk"], ox=ix, oy=-0.5)
    s.box(7, 1.2, 0.8, FURN["steel"], FURN["steel_lo"], FURN["chrome_dk"], z0=4, oy=1)        # low shelf (front)
    s.box(7, 1.2, 0.8, FURN["steel"], FURN["steel_lo"], FURN["chrome_dk"], z0=8.5, oy=-1.8)   # high shelf (back)
    for (z, oy, ixs) in ((9.3, -1.8, (-4.5, 0, 4.5)), (4.8, 1, (-4.5, 0, 4.5))):
        for ix in ixs:
            a = P(s.ax, s.ay, ix - 1.8, oy, z + 1.4)
            b = P(s.ax, s.ay, ix + 1.8, oy, z + 1.4)
            s.line([a, b], FURN["chrome"])
            for e in (a, b):
                disc(s.img, e[0], e[1], 1.7, FURN["iron"])
                s.dot(round(e[0]) - 1, round(e[1]) - 1, FURN["iron_hi"])
    kx, ky = P(s.ax, s.ay, 3, 5.5, 0)                                                          # kettlebell
    s.d.arc((kx - 2.5, ky - 10, kx + 2.5, ky - 5), 180, 360, fill=A(FURN["cape_lo"]), width=1)
    disc(s.img, kx, ky - 3, 3.2, FURN["cape"])
    s.dot(round(kx) - 1, round(ky) - 5, FURN["apple"])
    return s.done()


def gh_bench():
    """A wooden gym bench, a towel slung over one end and a water bottle nobody will refill."""
    s = Prop()
    for ix in (-6, 6):
        s.box(0.8, 2.4, 5, FURN["oak_lo"], FURN["oak_lo"], FURN["oak_lo"], ox=ix)
    s.box(8, 2.8, 1.6, FURN["oak_hi"], FURN["oak"], FURN["oak_lo"], z0=5)
    t = s.box(2.2, 3, 0.5, FURN["towel"], FURN["towel"], FURN["cloth_lo"], z0=6.6, ox=4)      # towel
    s.line([t(-1, -3, 0.5), t(-1, 3, 0.5)], FURN["towel_s"])
    s.poly([t(-2.2, 3, 0), t(2.2, 3, 0), t(2.2, 3.2, -4), t(-2.2, 3.2, -4)], FURN["towel"])   # hanging over
    s.box(0.9, 0.9, 4, FURN["bottle"], FURN["denim"], FURN["denim_lo"], z0=6.6, ox=-4)        # bottle
    return s.done()


def gh_target():
    """An archery target on an easel, three arrows in it, none near the middle."""
    s = Prop()
    for (ix, iy) in ((-5, 2), (5, 2), (0, -4)):
        a = P(s.ax, s.ay, ix, iy, 0)
        s.line([a, P(s.ax, s.ay, 0, 0, 26)], FURN["oak_lo"])
    cx, cy = P(s.ax, s.ay, 0, 1, 15)
    for (r, c) in ((9, "straw_lo"), (8, "white"), (6, "red"), (4, "white"), (2.2, "yellow")):
        s.ell(cx - r * 0.85, cy - r, cx + r * 0.85, cy + r, FURN[c])
    for (dx, dy) in ((-5, -5), (4, 3), (-2, 6)):                                              # arrows
        x, y = cx + dx, cy + dy
        s.line([(x, y), (x + 4, y + 2)], FURN["oak"])
        s.dot(round(x) + 4, round(y) + 2, FURN["cape"])
    return s.done()


def gh_playbook():
    """A whiteboard on a stand with today's plan: Xs, Os and an arrow that ends in a skull."""
    s = Prop()
    for ix in (-6, 6):
        s.box(0.7, 2.5, 1, FURN["chrome"], FURN["chrome_lo"], FURN["chrome_dk"], ox=ix)
        a = P(s.ax, s.ay, ix, 0, 1)
        s.line([a, P(s.ax, s.ay, ix, 0, 12)], FURN["chrome_lo"])
    q = lambda ix, z: P(s.ax, s.ay, ix, 0.3, z)
    s.poly([q(-7.5, 10), q(7.5, 10), q(7.5, 26), q(-7.5, 26)], FURN["chrome_lo"])
    s.poly([q(-7, 10.6), q(7, 10.6), q(7, 25.4), q(-7, 25.4)], FURN["board"])
    for (ix, z) in ((-5, 22), (-2, 15)):                                                       # Xs
        x, y = q(ix, z)
        s.line([(x - 1, y - 1), (x + 1, y + 1)], FURN["marker_r"])
        s.line([(x - 1, y + 1), (x + 1, y - 1)], FURN["marker_r"])
    for (ix, z) in ((2, 21), (4.5, 14)):                                                       # Os
        x, y = q(ix, z)
        s.d.ellipse((x - 1.5, y - 1.5, x + 1.5, y + 1.5), outline=A(FURN["marker_b"]))
    a, b, c = q(-4.5, 20), q(0, 18), q(3.5, 17)
    s.line([a, b, c], FURN["marker_b"])
    s.dot(round(c[0]) - 1, round(c[1]) - 1, FURN["marker_b"])
    s.dot(round(c[0]) - 1, round(c[1]) + 1, FURN["marker_b"])
    x, y = q(5.5, 23)                                                                          # the skull
    s.rect(round(x) - 1, round(y) - 1, round(x) + 1, round(y), FURN["iron"])
    s.rect(round(x) - 1, round(y) + 1, round(x) + 1, round(y) + 1, FURN["board_lo"])
    s.line([q(-7, 10.6), q(7, 10.6)], FURN["board_lo"])                                        # marker tray
    s.box(1, 0.5, 0.6, FURN["marker_r"], FURN["marker_r"], FURN["marker_r"], z0=10.6, ox=-3, oy=0.8)
    return s.done()


SAFE_ROOM_PROPS = {"gr_sofa": gr_sofa, "gr_vanity": gr_vanity, "gr_snacks": gr_snacks, "gr_rack": gr_rack, "gr_tv": gr_tv,
                   "gh_weapon_rack": gh_weapon_rack, "gh_dummy": gh_dummy, "gh_weights": gh_weights, "gh_bench": gh_bench,
                   "gh_target": gh_target, "gh_playbook": gh_playbook}


PROPS = {"concierge_desk": concierge_desk, "guild_lectern": guild_lectern, "desk": desk, "desk_back": desk_back, "plant": plant, "cooler": cooler, "copier": copier, "archive_box": archive_box,
         "dust_sheet": dust_sheet, "skull_pile": skull_pile, "candelabra": candelabra, "candles": candles,
         **SAFE_ROOM_PROPS}

TILESETS = {"cubicle_farm": cubicle_tiles, "hollowmere_manor": manor_tiles, "ossuary_set": ossuary_tiles}


# ==================================================================================================
# Loot boxes: five game-show prize boxes (LootBox tiers), closed and open, 48x48 each
# ==================================================================================================

LOOT_SIZE = 48
LB = hx({
    "card": "b08a5a", "card_hi": "c9a271", "card_lo": "8a6a42", "tape": "d9c08f", "bronze": "c87f45",
    "bronze_hi": "e8a86a", "bronze_lo": "8e5428",
    "silver": "b9c0cc", "silver_hi": "e2e7ef", "silver_lo": "8a92a0", "ribbon": "5a6b8c", "ribbon_hi": "7d90b5",
    "wood": "7a5230", "wood_hi": "94683f", "wood_lo": "5a3a20", "gold": "f2c14e", "gold_hi": "fff0a0",
    "gold_lo": "b8862a", "ink": "2a1c10",
    "plat": "9fdff0", "plat_hi": "e4fbff", "plat_lo": "5f9fb4", "plat_dk": "3a6878", "gem": "5ff0ff",
    "leg": "c23fa8", "leg_hi": "ff7fe0", "leg_lo": "7e1f6c", "bulb": "fff6c4", "bulb_off": "8a6a2a",
    "inside": "1a1020", "glow": "fff2b0", "out": "1a1220",
})
QMARK = (".###.", "#...#", "...#.", "..#..", "..#..", ".....", "..#..")


def _iso(cx, cy, a, b, z):
    return cx + (a - b), cy + (a + b) * 0.5 - z


def _cuboid(px, cx, cy, w, d, h, z0, top, right, left):
    """Paints a box standing at z0 on a w x d footprint, h tall. Faces get (u, v) in 0..1: top (along a,
    along b), right face a = w (along b, down from the top), left face b = d (along a, down)."""
    steps = 4
    for i in range(w * steps + 1):
        for k in range(h * steps + 1):
            a, z = i / steps, z0 + h - k / steps
            x, y = _iso(cx, cy, a, d, z)
            if 0 <= x < LOOT_SIZE and 0 <= y < LOOT_SIZE:
                px[int(x), int(y)] = A(left(a / w, k / (h * steps) * 1.0 if h else 0))
    for j in range(d * steps + 1):
        for k in range(h * steps + 1):
            b, z = j / steps, z0 + h - k / steps
            x, y = _iso(cx, cy, w, b, z)
            if 0 <= x < LOOT_SIZE and 0 <= y < LOOT_SIZE:
                px[int(x), int(y)] = A(scale(right(b / d, k / (h * steps)), 0.82))
    for i in range(w * steps + 1):
        for j in range(d * steps + 1):
            x, y = _iso(cx, cy, i / steps, j / steps, z0 + h)
            if 0 <= x < LOOT_SIZE and 0 <= y < LOOT_SIZE:
                px[int(x), int(y)] = A(top(i / (w * steps), j / (d * steps)))


def _qmark(u, v):
    col, row = int((u - 0.3) / 0.4 * 5), int((v - 0.15) / 0.65 * 7)
    return 0 <= col < 5 and 0 <= row < 7 and QMARK[row][col] == "#"


def _lb_faces(tier):
    """(top, side) colour functions for a tier; side is used for both visible faces."""
    if tier == 0:  # Bronze Participation Box: a cardboard box, taped shut, with a participation rosette
        def top(u, v):
            return LB["tape"] if abs(u - 0.5) < 0.12 else (LB["card_hi"] if h32(int(u * 20), int(v * 20), 3) % 9 else LB["card"])
        def side(u, v):
            if abs(u - 0.5) < 0.12 and v < 0.35:
                return LB["tape"]
            r = ((u - 0.5) ** 2 + ((v - 0.55) * 1.1) ** 2) ** 0.5
            if r < 0.16:
                return LB["bronze_hi"] if r < 0.07 else LB["bronze"]
            if 0.62 < v < 0.95 and abs(u - 0.5 - (v - 0.62) * (0.4 if u > 0.5 else -0.4)) < 0.05:
                return LB["bronze_lo"]  # the rosette's tails
            return LB["card"] if v < 0.92 else LB["card_lo"]
        return top, side
    if tier == 1:  # Silver Mediocrity Box: gift wrap and a ribbon that has seen better parties
        def top(u, v):
            if abs(u - 0.5) < 0.08 or abs(v - 0.5) < 0.08:
                return LB["ribbon_hi"]
            return LB["silver_hi"] if int((u + v) * 8) % 2 else LB["silver"]
        def side(u, v):
            if abs(u - 0.5) < 0.08:
                return LB["ribbon"]
            return LB["silver"] if int((u + v) * 7) % 2 else LB["silver_lo"]
        return top, side
    if tier == 2:  # Gold Sponsor Crate: a slatted crate with gold corners and a sponsor's star
        def top(u, v):
            if u < 0.1 or u > 0.9 or v < 0.1 or v > 0.9:
                return LB["gold"]
            return LB["wood_hi"] if int(v * 5) % 2 else LB["wood"]
        def side(u, v):
            if u < 0.1 or u > 0.9:
                return LB["gold"] if v < 0.2 or v > 0.8 else LB["gold_lo"]
            if int(v * 4.5) % 2 == 0 and (v * 4.5) % 1 < 0.15:
                return LB["wood_lo"]
            cu, cv = u - 0.5, v - 0.5
            ang = 0.0 if cu == 0 and cv == 0 else __import__("math").atan2(cv, cu)
            star = 0.2 + 0.09 * __import__("math").cos(ang * 5)
            if (cu * cu + cv * cv) ** 0.5 < star:
                return LB["gold"] if (cu * cu + cv * cv) ** 0.5 < star - 0.05 else LB["ink"]
            return LB["wood"] if int(v * 4.5) % 2 else LB["wood_hi"]
        return top, side
    if tier == 3:  # Platinum Prestige Chest: riveted plates and a lock with a glowing gem
        def top(u, v):
            return LB["plat_hi"] if (u + v) < 0.9 else LB["plat"]
        def side(u, v):
            if (u < 0.08 or u > 0.92) or v < 0.1 or v > 0.9:
                return LB["plat_dk"] if (int(u * 12) + int(v * 10)) % 3 else LB["plat_hi"]  # rivets on the rim
            if abs(u - 0.5) < 0.13 and 0.25 < v < 0.65:
                return LB["gem"] if abs(u - 0.5) < 0.06 and 0.35 < v < 0.5 else LB["plat_lo"]
            return LB["plat"] if v < 0.5 else LB["plat_lo"]
        return top, side
    # Legendary Lootbox: magenta with gold trim, marquee bulbs and a question it won't answer
    def top(u, v):
        if u < 0.1 or u > 0.9 or v < 0.1 or v > 0.9:
            return LB["bulb"] if (int(u * 10) + int(v * 10)) % 2 == 0 else LB["gold"]
        return LB["leg_hi"] if (u + v) < 0.8 else LB["leg"]
    def side(u, v):
        if u < 0.08 or u > 0.92 or v < 0.1 or v > 0.9:
            return LB["bulb"] if (int(u * 9) + int(v * 8)) % 2 == 0 else LB["gold_lo"]
        if _qmark(u, v):
            return LB["gold_hi"]
        return LB["leg"] if v < 0.55 else LB["leg_lo"]
    return top, side


def _outline(img, col):
    src = img.copy()
    sp, px = src.load(), img.load()
    for y in range(img.height):
        for x in range(img.width):
            if sp[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < img.width and 0 <= ny < img.height and sp[nx, ny][3]:
                    px[x, y] = A(col)
                    break


def loot_box(tier, opened):
    """opened: False (row 0, closed), True (row 1, the open body with nothing over it) or "lid" (row 2,
    the lid alone, centred). The opening ceremony (ui/loot_box_reveal.gd) flings the lid and draws the
    light and confetti in code."""
    img = blank(LOOT_SIZE, LOOT_SIZE)
    px = img.load()
    top, side = _lb_faces(tier)
    cx, cy, w, h = 24, 26, 15, 13 + tier
    lid = 4
    body = h - lid
    if opened == "lid":
        _cuboid(px, cx, cy - 4, w, w, lid, 0, top, side, side)
        if tier == 1:
            for dx, dy in ((-3, -1), (3, -1), (-2, 0), (2, 0), (0, 0)):
                x, y = _iso(cx, cy - 4, w / 2, w / 2, lid)
                px[int(x + dx), int(y + dy - 1)] = A(LB["ribbon_hi"] if dx else LB["ribbon"])
    elif not opened:
        _cuboid(px, cx, cy, w, w, h, 0, top, side, side)
        if tier == 1:  # the bow
            for dx, dy in ((-3, -1), (3, -1), (-2, 0), (2, 0), (0, 0)):
                x, y = _iso(cx, cy, w / 2, w / 2, h)
                px[int(x + dx), int(y + dy - 1)] = A(LB["ribbon_hi"] if dx else LB["ribbon"])
    else:
        # The open body: the dark inside, lit a little from whatever is in there.
        def inside(u, v):
            # The far inner walls (in shadow), then the floor of the box with a glow coming off the prize.
            if u < 0.22:
                return scale(side(v, 0.5), 0.45)
            if v < 0.22:
                return scale(side(u, 0.5), 0.35)
            r = ((u - 0.6) ** 2 + (v - 0.6) ** 2) ** 0.5
            return LB["glow"] if r < 0.12 else (LB["gold"] if r < 0.2 else LB["inside"])
        _cuboid(px, cx, cy, w, w, body, 0, inside, side, side)
    _outline(img, LB["out"])
    return img


def build_loot_boxes(path):
    sheet = blank(LOOT_SIZE * 5, LOOT_SIZE * 3)
    for tier in range(5):
        for row, opened in enumerate((False, True, "lid")):
            sheet.alpha_composite(loot_box(tier, opened), (tier * LOOT_SIZE, row * LOOT_SIZE))
    sheet.save(path)
    return {"size": (LOOT_SIZE, LOOT_SIZE), "tiers": 5}


def save_sheet(tiles, path):
    sheet = blank(TW * len(tiles), TH + WALL_H)
    rects = []
    for i, t in enumerate(tiles):
        if t is None:  # a source this biome doesn't have (e.g. no inner wall): an empty region
            rects.append((i * TW, 0, 0, 0))
            continue
        sheet.alpha_composite(t, (i * TW, 0))
        rects.append((i * TW, 0, t.width, t.height))
    sheet.save(path)
    return rects


def build(tiles_dir: str, sprites_dir: str) -> tuple[dict, dict]:
    """Writes the biome tile sheets and the prop sheet. Returns ({tileset: regions}, {prop: meta})."""
    tilesets = {}
    for name, make in TILESETS.items():
        tilesets[name] = save_sheet(make(), os.path.join(tiles_dir, name + ".png"))
    props = {}
    sheet = blank(PROP_W * len(PROPS), PROP_H)
    for i, (name, make) in enumerate(PROPS.items()):
        p = make()
        sheet.alpha_composite(p.img, (i * PROP_W, 0))
        props[name] = {"rect": (i * PROP_W, 0, PROP_W, PROP_H), "anchor": PROP_ANCHOR, "flames": p.flames}
    sheet.save(os.path.join(sprites_dir, "props.png"))
    loot = build_loot_boxes(os.path.join(sprites_dir, "loot_boxes.png"))
    return tilesets, props, loot
