#!/usr/bin/env python3
"""Concept painters for the set-native fantasy creatures in docs/CONCEPTS.md and docs/CAMPAIGN.md
(the 2026-12-09 enemy rules: creatures come from the set, from the whole fantasy bestiary, at most two
people-shaped per set). Each painter returns a 32x32 Spr (anchor 16,29) in idle or wind-up pose, like
concept_season2_enemies.py. Promote one into enemy_art.py when its biome is built.

    py art\\fantasy_bestiary.py        # writes a contact sheet to %TEMP%\\bestiary_check.png
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import concept_biomes as cb  # noqa: E402
from make_slice import disc, hexc, mix  # noqa: E402

Spr = cb.Spr

RIM_DOCKS, RIM_SHOW = hexc("ffb35a"), hexc("ffd34d")
RIM_GROUNDS, RIM_GRAVE = hexc("9ad06a"), hexc("c8c8ff")
RIM_ARCHIVE, RIM_CONDEMNED = hexc("9ad0a0"), hexc("ffd34d")
RIM_WOODS, RIM_FIELDS, RIM_CITY = hexc("9ad06a"), hexc("ffd34d"), hexc("ffb347")


def _dk(c, f=0.35):
    return mix(c, (0, 0, 0), f)


def _lt(c, f=0.3):
    return mix(c, (255, 255, 255), f)


# --- shared bodies ----------------------------------------------------------------------------------

def _golem(s, body, windup, eye=None, texture=None):
    """A blocky biped: posts for legs, a big torso, a small head, arms down or raised for a slam."""
    hi, lo = _lt(body), _dk(body)
    s.rect(10, 22, 13, 28, lo)
    s.rect(18, 22, 21, 28, lo)
    s.rect(7, 11, 24, 22, body)
    s.rect(19, 11, 24, 22, lo)
    s.rect(7, 11, 24, 12, hi)
    s.rect(11, 3, 20, 10, body)
    s.rect(11, 3, 20, 4, hi)
    e = eye or hexc("ffd34d")
    s.dot(13, 6, e, True)
    s.dot(18, 6, e, True)
    if texture:
        texture()
    if windup:
        s.rect(2, 1, 6, 12, body)
        s.rect(25, 1, 29, 12, lo)
        s.rect(2, 0, 6, 2, hi)
        s.rect(25, 0, 29, 2, hi)
    else:
        s.rect(2, 12, 6, 23, body)
        s.rect(25, 12, 29, 23, lo)


def _ooze(s, body, windup, eye=None):
    """A blob that rises on the wind-up."""
    hi, lo = _lt(body, 0.35), _dk(body)
    h = 6 if windup else 0
    s.ell(4, 16 - h, 27, 29, lo)
    s.ell(5, 15 - h, 26, 27, body)
    s.ell(8, 16 - h, 16, 20 - h, hi)
    e = eye or hexc("f2f2ee")
    s.dot(13, 20 - h, e, True)
    s.dot(19, 20 - h, e, True)
    for x, y in ((3, 28), (28, 27), (26, 29)):
        s.dot(x, y, body)
    return h


def _gargoyle(s, stone, windup, perch):
    """A crouched stone gargoyle on a perch; the wind-up spreads its wings for the drop."""
    hi, lo = _lt(stone), _dk(stone)
    perch()
    ry = -4 if windup else 0
    if windup:
        s.poly([(10, 12 + ry), (0, 4 + ry), (2, 14 + ry), (9, 17 + ry)], lo)
        s.poly([(21, 12 + ry), (31, 4 + ry), (29, 14 + ry), (22, 17 + ry)], lo)
    else:
        s.poly([(10, 12), (5, 6), (6, 17), (10, 19)], lo)
        s.poly([(21, 12), (26, 6), (25, 17), (21, 19)], lo)
    s.ell(9, 11 + ry, 22, 22 + ry, stone)
    s.ell(10, 12 + ry, 16, 16 + ry, hi)
    disc(s.img, 16, 9 + ry, 4, stone)
    s.poly([(12, 7 + ry), (11, 2 + ry), (14, 6 + ry)], hi)
    s.poly([(19, 6 + ry), (21, 2 + ry), (20, 7 + ry)], hi)
    s.dot(14, 9 + ry, hexc("ff6a4a"), True)
    s.dot(18, 9 + ry, hexc("ff6a4a"), True)
    s.rect(14, 12 + ry, 18, 12 + ry, lo)
    s.rect(10, 21 + ry, 12, 23 + ry, lo)
    s.rect(19, 21 + ry, 21, 23 + ry, lo)


def _quad(s, body, windup, head_low=False):
    """A stocky four-legged beast facing right. Returns the head centre."""
    hi, lo = _lt(body), _dk(body)
    for x in (8, 12, 18, 22):
        s.rect(x, 23, x + 2, 28, lo)
    s.ell(5, 13, 25, 25, body)
    s.ell(7, 13, 19, 17, hi)
    hy = 19 if (windup or head_low) else 15
    disc(s.img, 25, hy, 4.5, body)
    return 25, hy


# --- Velocorp S2: the Loading Docks -------------------------------------------------------------------

def crate_mimic(windup=False):
    s = Spr(32, 32, 16, 29)
    wood, wl, wd = hexc("9a7448"), hexc("b8905e"), hexc("6b4e2e")
    top, bot = (12, 25) if windup else (15, 28)
    if windup:
        for x in (8, 13, 18, 23):
            s.rect(x, 25, x + 1, 28, hexc("4a3220"))
    s.rect(6, top, 25, bot, wood)
    s.rect(20, top, 25, bot, wd)
    for y in (top + 5, top + 9):
        s.rect(6, y, 25, y, wd)
    s.rect(9, top + 7, 16, top + 7, hexc("1c1c20"))
    if windup:
        s.poly([(5, top), (26, top), (28, top - 9), (7, top - 10)], wl)
        s.rect(7, top - 1, 24, top + 3, hexc("3a0e0e"))
        for x in range(8, 23, 3):
            s.poly([(x, top - 1), (x + 2, top - 1), (x + 1, top + 2)], hexc("f2f2ee"))
        s.rect(12, top + 2, 19, top + 3, hexc("d0506a"))
        s.dot(11, top - 5, hexc("ffd34d"), True)
        s.dot(21, top - 5, hexc("ffd34d"), True)
    else:
        s.rect(6, top - 3, 25, top - 1, wl)
        s.rect(6, top - 1, 25, top, hexc("140808"))
        s.dot(11, top, hexc("ffd34d"), True)
        s.dot(19, top, hexc("ffd34d"), True)
    return s.done(rim=RIM_DOCKS)


def pallet_golem(windup=False):
    s = Spr(32, 32, 16, 29)
    c, cd = hexc("b08a58"), hexc("6e5232")

    def slats():
        for x in range(8, 24, 4):
            s.rect(x, 13, x, 21, cd)
        s.rect(7, 16, 24, 16, hexc("2f6fd0"))
        for x in range(12, 20, 3):
            s.rect(x, 5, x, 10, cd)
    _golem(s, c, windup, hexc("ffd34d"), slats)
    return s.done(rim=RIM_DOCKS)


def kobold_dockhand(windup=False):
    s = Spr(32, 32, 16, 29)
    sc, sl, sd = hexc("b8643a"), hexc("d8864e"), hexc("7a3e22")
    s.poly([(18, 24), (27, 26), (26, 28), (17, 27)], sc)
    s.rect(12, 24, 14, 28, sd)
    s.rect(17, 24, 19, 28, sd)
    s.rect(11, 16, 20, 24, hexc("e8b52a"))
    s.rect(11, 19, 20, 19, hexc("f2f2ee"))
    disc(s.img, 15, 12, 4, sc)
    s.rect(17, 11, 22, 14, sc)
    s.rect(17, 14, 22, 14, sd)
    s.poly([(12, 9), (10, 4), (14, 8)], sl)
    s.poly([(16, 8), (17, 3), (18, 8)], sl)
    s.dot(16, 11, hexc("ffd34d"), True)
    if windup:
        s.rect(21, 9, 22, 16, sc)
        s.line([(22, 9), (26, 4)], hexc("c8c8d0"))
        s.dot(26, 4, hexc("ffffff"))
    else:
        s.rect(21, 17, 22, 22, sc)
        s.line([(22, 22), (27, 23)], hexc("c8c8d0"))
    return s.done(rim=RIM_DOCKS)


def rack_spider(windup=False):
    s = Spr(32, 32, 16, 29)
    b, bl = hexc("3a3440"), hexc("5a5266")
    ry = -3 if windup else 0
    for kx, ky, fx in ((6, 12, 2), (5, 16, 1), (7, 20, 4), (10, 23, 8)):
        s.line([(13, 19 + ry), (kx, ky + ry), (fx, 28)], b)
        s.line([(18, 19 + ry), (31 - kx, ky + ry), (31 - fx, 28)], b)
    s.ell(9, 7 + ry, 23, 20 + ry, b)
    s.ell(11, 8 + ry, 17, 12 + ry, bl)
    for y in (11, 15):
        s.rect(11, y + ry, 21, y + ry, hexc("c8dce8"))
    disc(s.img, 16, 21 + ry, 4, b)
    for x in (14, 16, 18):
        s.dot(x, 20 + ry, hexc("ff4a4a"), True)
    s.dot(15, 22 + ry, hexc("ff4a4a"), True)
    if windup:
        s.ell(13, 0, 19, 5, hexc("e8f0f6"), True)
        s.line([(16, 5), (16, 7 + ry)], hexc("e8f0f6"))
    else:
        s.line([(16, 0), (16, 7)], hexc("c8dce8"))
    return s.done(rim=RIM_DOCKS)


def hobgoblin_foreman(windup=False):
    s = Spr(32, 32, 16, 29)
    import concept_season2_enemies as ce
    skin = hexc("8a9a4a")
    ce._base(s, hexc("f07a2a"), hexc("b85618"), hexc("3a3d42"), hexc("2c2f34"), hexc("1c1c20"), skin=skin)
    s.rect(10, 15, 21, 15, hexc("f2f2ee"))
    disc(s.img, 16, 7, 5, skin)
    s.dot(14, 7, hexc("ffd34d"), True)
    s.dot(18, 7, hexc("ffd34d"), True)
    s.dot(14, 10, hexc("f2f2ee"))
    s.dot(18, 10, hexc("f2f2ee"))
    s.poly([(10, 6), (6, 4), (11, 8)], skin)
    s.poly([(22, 6), (26, 4), (21, 8)], skin)
    s.rect(11, 1, 21, 3, hexc("ffd34d"))
    s.rect(10, 3, 22, 4, hexc("e0b020"))
    if windup:
        s.rect(22, 5, 24, 12, skin)
        s.rect(23, 0, 25, 6, hexc("8a8e96"))
        s.rect(21, 0, 27, 2, hexc("8a8e96"))
    else:
        s.rect(22, 13, 24, 18, skin)
        s.rect(24, 16, 30, 18, hexc("8a8e96"))
        s.rect(28, 14, 30, 20, hexc("8a8e96"))
    return s.done(rim=RIM_DOCKS)


# --- Velocorp S2: the Showroom ------------------------------------------------------------------------

def flatpack_golem(windup=False):
    s = Spr(32, 32, 16, 29)
    birch, lo, blue = hexc("e2c896"), hexc("b8996a"), hexc("2f6fd0")
    s.rect(11, 20, 14, 28, lo)
    s.rect(17, 20, 20, 28, lo)
    s.rect(9, 9, 22, 20, birch)
    s.rect(19, 9, 22, 20, lo)
    for y in (11, 15, 19):
        s.dot(10, y, hexc("6b6b70"))
        s.dot(21, y, hexc("6b6b70"))
    s.rect(11, 2, 20, 8, birch)
    s.dot(13, 5, blue, True)
    s.dot(18, 5, blue, True)
    if windup:
        s.rect(0, 12, 9, 14, birch)
        s.rect(22, 12, 31, 14, lo)
        for x, y in ((1, 9), (4, 7), (27, 17), (30, 15)):
            s.dot(x, y, hexc("fff3b0"), True)
        s.line([(2, 17), (7, 18)], hexc("fff3b0"))
        s.line([(24, 8), (29, 9)], hexc("fff3b0"))
    else:
        s.rect(5, 10, 8, 22, birch)
        s.rect(23, 10, 26, 22, lo)
        s.rect(4, 22, 9, 23, blue)
    return s.done(rim=RIM_SHOW)


def rug_lurker(windup=False):
    s = Spr(32, 32, 16, 29)
    red, gold, lo = hexc("9a2e2e"), hexc("d8a84a"), hexc("5e1a1a")
    if windup:
        s.poly([(4, 28), (8, 8), (16, 3), (24, 8), (28, 28)], red)
        s.poly([(8, 28), (11, 12), (16, 8), (21, 12), (24, 28)], hexc("3a0e14"))
        for y in range(13, 27, 3):
            s.poly([(10, y), (13, y + 1), (10, y + 2)], hexc("f2f2ee"))
            s.poly([(22, y), (19, y + 1), (22, y + 2)], hexc("f2f2ee"))
        s.rect(6, 6, 26, 7, gold)
        s.dot(13, 10, hexc("ffd34d"), True)
        s.dot(19, 10, hexc("ffd34d"), True)
    else:
        s.poly([(2, 24), (16, 17), (30, 24), (16, 31)], lo)
        s.poly([(3, 23), (16, 17), (29, 23), (16, 29)], red)
        s.poly([(9, 23), (16, 20), (23, 23), (16, 26)], gold)
        s.poly([(13, 23), (16, 22), (19, 23), (16, 24)], red)
        for x, y in ((2, 25), (4, 26), (28, 25), (26, 26)):
            s.dot(x, y, gold)
        s.dot(14, 21, hexc("ffd34d"), True)
        s.dot(18, 21, hexc("ffd34d"), True)
    return s.done(rim=RIM_SHOW)


def display_moths(windup=False):
    s = Spr(32, 32, 16, 29)
    wing, wl, body = hexc("cfc4a8"), hexc("ece4cc"), hexc("6a5a44")
    spots = ((16, 12, 1.0), (7, 21, 0.7), (25, 22, 0.7))
    for cx, cy, k in spots:
        w = int((9 if windup else 6) * k)
        h = int(6 * k)
        s.poly([(cx, cy), (cx - w, cy - h), (cx - w + 1, cy + h // 2)], wing)
        s.poly([(cx, cy), (cx + w, cy - h), (cx + w - 1, cy + h // 2)], wing)
        s.dot(cx - w // 2, cy - h // 3, hexc("3a2e22"))
        s.dot(cx + w // 2, cy - h // 3, hexc("3a2e22"))
        s.rect(cx, cy - 2, cx, cy + 3, body)
        s.dot(cx - 1, cy - 3, wl)
        s.dot(cx + 1, cy - 3, wl)
    if windup:
        for x, y in ((10, 6), (22, 5), (12, 17), (20, 17), (16, 20), (4, 14), (28, 15)):
            s.dot(x, y, hexc("fff3b0"), True)
    s.ell(9, 27, 23, 29, hexc("2a2a30"))
    return s.done(rim=RIM_SHOW)


def meatball_jelly(windup=False):
    s = Spr(32, 32, 16, 29)
    h = _ooze(s, hexc("c87a3a"), windup, hexc("2a1408"))
    for x, y in ((10, 24), (19, 25), (14, 22 - h // 2)):
        disc(s.img, x, y, 2, hexc("6a3a1a"))
    if windup:
        s.rect(22, 6, 25, 14, hexc("c87a3a"))
        disc(s.img, 24, 5, 2.4, hexc("6a3a1a"))
    return s.done(rim=RIM_SHOW)


def assembly_imp(windup=False):
    s = Spr(32, 32, 16, 29)
    red, lo = hexc("c8443a"), hexc("8a2a24")
    s.poly([(11, 14), (3, 8), (5, 17)], hexc("5e1a1a"))
    s.poly([(20, 14), (28, 8), (26, 17)], hexc("5e1a1a"))
    s.rect(13, 23, 14, 28, lo)
    s.rect(17, 23, 18, 28, lo)
    s.ell(11, 14, 20, 24, red)
    s.line([(19, 24), (24, 27), (26, 25)], lo)
    disc(s.img, 16, 10, 4.5, red)
    s.poly([(13, 7), (11, 2), (15, 6)], hexc("f2e8d0"))
    s.poly([(18, 6), (21, 2), (19, 7)], hexc("f2e8d0"))
    s.dot(14, 10, hexc("ffd34d"), True)
    s.dot(18, 10, hexc("ffd34d"), True)
    s.rect(6, 17, 11, 22, hexc("f2f2ee"))
    s.rect(7, 18, 10, 18, hexc("2f6fd0"))
    s.rect(7, 20, 9, 20, hexc("8a8e96"))
    if windup:
        s.line([(21, 14), (25, 6)], hexc("8a8e96"), 2)
        s.rect(24, 5, 27, 6, hexc("8a8e96"))
    else:
        s.line([(20, 19), (25, 21)], hexc("8a8e96"), 2)
    return s.done(rim=RIM_SHOW)


# --- Gravemark S2: the Grounds and the Manor ----------------------------------------------------------

def lake_toad(windup=False):
    s = Spr(32, 32, 16, 29)
    g, gl, gd = hexc("3e5a3a"), hexc("5a7a4a"), hexc("22342a")
    top = 15 if windup else 11
    s.ell(4, top, 28, 29, g)
    s.ell(6, top + 1, 18, top + 6, gl)
    s.ell(2, 23, 10, 29, gd)
    s.ell(22, 23, 30, 29, gd)
    for cx in (10, 22):
        disc(s.img, cx, top + 1, 3, g)
        s.dot(cx, top + 1, hexc("ffd34d"), True)
        s.dot(cx, top + 2, hexc("1c1c20"))
    s.rect(8, top + 7, 24, top + 7, gd)
    for x, y in ((12, top + 10), (20, top + 12), (16, top + 14)):
        s.dot(x, y, gd)
    if windup:
        s.ell(11, top + 8, 21, top + 13, hexc("c8d0a0"))
    return s.done(rim=RIM_GROUNDS)


def marsh_wisp(windup=False):
    s = Spr(32, 32, 16, 29)
    core, glow = hexc("e8fff4"), hexc("7ae0c8")
    r = 6 if windup else 4.5
    s.poly([(12, 12), (20, 12), (17, 26), (16, 28), (15, 26)], mix(glow, (0, 0, 0), 0.4))
    disc(s.img, 16, 11, r + 2, mix(glow, (0, 0, 0), 0.25))
    s.ell(16 - r - 1, 11 - r - 1, 16 + r + 1, 11 + r + 1, glow, True)
    disc(s.img, 16, 11, r - 1.5, core)
    s.dot(14, 10, hexc("2a5a5a"))
    s.dot(18, 10, hexc("2a5a5a"))
    if windup:
        for x, y in ((6, 6), (26, 7), (8, 17), (24, 16)):
            s.dot(x, y, glow, True)
    s.ell(11, 27, 21, 29, hexc("1a2a2a"))
    return s.done(rim=hexc("7ae0c8"))


def chapel_bell(windup=False):
    s = Spr(32, 32, 16, 29)
    stone, lo, bronze = hexc("8a8478"), hexc("5e5a52"), hexc("b08a3a")
    s.rect(4, 6, 7, 28, stone)
    s.rect(24, 9, 27, 28, lo)
    s.poly([(4, 6), (16, 0), (22, 3), (7, 8)], stone)
    s.rect(22, 3, 25, 5, lo)
    s.rect(3, 26, 28, 28, lo)
    dx = 4 if windup else 0
    s.line([(16, 2), (16 + dx, 8)], hexc("3a3a3a"))
    s.poly([(12 + dx, 9), (20 + dx, 9), (22 + dx, 20), (10 + dx, 20)], bronze)
    s.rect(13 + dx, 10, 15 + dx, 18, _lt(bronze))
    s.rect(9 + dx, 20, 23 + dx, 21, _dk(bronze))
    s.dot(16 + dx, 22, hexc("3a3a3a"))
    if windup:
        for r in (11, 14):
            s.d.arc((16 - r, 15 - r, 16 + r, 15 + r), 200, 340, fill=cb.A(hexc("e8e0ff")))
            s.de.arc((16 - r, 15 - r, 16 + r, 15 + r), 200, 340, fill=cb.A(hexc("e8e0ff")))
    return s.done(rim=RIM_GROUNDS)


def animated_armour(windup=False):
    s = Spr(32, 32, 16, 29)
    steel, hi, lo = hexc("9aa4b0"), hexc("d0d8e0"), hexc("5e6672")
    s.rect(11, 21, 14, 28, steel)
    s.rect(17, 21, 20, 28, lo)
    s.rect(10, 27, 14, 28, lo)
    s.rect(17, 27, 21, 28, lo)
    s.rect(9, 11, 22, 21, steel)
    s.rect(18, 11, 22, 21, lo)
    s.rect(10, 12, 13, 18, hi)
    s.ell(6, 10, 11, 14, steel)
    s.ell(20, 10, 25, 14, lo)
    s.rect(12, 2, 19, 10, steel)
    s.rect(12, 2, 19, 3, hi)
    s.rect(13, 6, 18, 6, hexc("0c0c12"))
    s.dot(14, 6, hexc("9ad0ff"), True)
    s.dot(17, 6, hexc("9ad0ff"), True)
    s.rect(15, 0, 16, 2, hexc("8e2a20"))
    if windup:
        s.rect(22, 4, 24, 11, steel)
        s.line([(23, 4), (27, -1)], hexc("6a4e30"), 2)
        disc(s.img, 27, 1, 2.5, lo)
    else:
        s.rect(22, 13, 24, 19, steel)
        s.line([(23, 19), (27, 25)], hexc("6a4e30"), 2)
        disc(s.img, 27, 25, 2.5, lo)
    return s.done(rim=RIM_GRAVE)


def dust_sheet_phantom(windup=False):
    s = Spr(32, 32, 16, 29)
    sheet, lo = hexc("e4e0d4"), hexc("aaa496")
    w = 4 if windup else 0
    s.poly([(16, 1), (24 + w, 12), (27 + w, 27), (22, 25), (18, 28), (14, 25), (9, 28), (5 - w, 27), (8 - w, 12)], sheet)
    s.poly([(16, 1), (24 + w, 12), (27 + w, 27), (22, 25), (20, 14)], lo)
    s.ell(12, 8, 15, 12, hexc("1c1c22"))
    s.ell(17, 8, 20, 12, hexc("1c1c22"))
    s.dot(13, 10, hexc("ffd34d"), True)
    s.dot(18, 10, hexc("ffd34d"), True)
    if windup:
        for x, y in ((3, 10), (29, 9), (2, 18)):
            s.dot(x, y, hexc("e8e0ff"), True)
    return s.done(rim=RIM_GRAVE)


# --- Gravemark S2: the Kitchens -----------------------------------------------------------------------

def giant_cockroach(windup=False):
    s = Spr(32, 32, 16, 29)
    shell, hi, lo = hexc("6a3e1e"), hexc("9a6232"), hexc("3a200e")
    for y in (18, 22, 26):
        s.line([(10, y - 2), (5, y), (3, y + 2)], lo)
        s.line([(22, y - 2), (27, y), (29, y + 2)], lo)
    if windup:
        s.poly([(16, 12), (2, 6), (6, 22)], hexc("c8a878"))
        s.poly([(16, 12), (30, 6), (26, 22)], hexc("c8a878"))
    s.ell(9, 10, 23, 28, shell)
    s.line([(16, 12), (16, 27)], lo)
    s.ell(11, 12, 15, 20, hi)
    s.ell(11, 6, 21, 12, lo)
    s.line([(13, 7), (8, 1), (4, 0)], lo)
    s.line([(19, 7), (24, 1), (28, 0)], lo)
    s.dot(13, 8, hexc("ffd34d"), True)
    s.dot(19, 8, hexc("ffd34d"), True)
    return s.done(rim=RIM_GRAVE)


def sink_lamprey(windup=False):
    s = Spr(32, 32, 16, 29)
    eel, lo = hexc("5a5a4a"), hexc("34342a")
    s.ell(3, 22, 29, 29, hexc("2a3a3a"))
    s.ell(6, 23, 26, 27, hexc("4a6066"))
    if windup:
        pts = [(12, 25), (8, 16), (12, 8), (18, 4)]
    else:
        pts = [(14, 25), (15, 19), (19, 14), (21, 11)]
    s.line(pts, lo, 6)
    s.line(pts, eel, 4)
    hx_, hy = pts[-1]
    disc(s.img, hx_, hy, 4, eel)
    disc(s.img, hx_ + 1, hy, 2.5, hexc("3a0e14"))
    for dx, dy in ((-1, -2), (2, -2), (3, 1), (-1, 2), (2, 2)):
        s.dot(hx_ + dx, hy + dy, hexc("f2f2ee"))
    s.dot(hx_ - 3, hy - 2, hexc("e8f0a0"), True)
    return s.done(rim=RIM_GRAVE)


def range_salamander(windup=False):
    s = Spr(32, 32, 16, 29)
    body, lo, fire = hexc("8a3a1a"), hexc("5a2210"), hexc("ffa040")
    s.line([(4, 26), (9, 24), (16, 24), (22, 23)], lo, 5)
    s.line([(4, 26), (9, 24), (16, 24), (22, 23)], body, 3)
    for x in (9, 18):
        s.rect(x, 25, x + 1, 28, lo)
    hy = 15 if windup else 21
    s.line([(22, 23), (25, hy + 2)], body, 3)
    disc(s.img, 26, hy, 3.5, body)
    s.dot(27, hy - 1, hexc("ffd34d"), True)
    for x, y in ((8, 23), (13, 23), (18, 22)):
        s.dot(x, y, fire, True)
    if windup:
        s.ell(27, hy - 6, 31, hy - 2, fire, True)
        s.dot(29, hy - 4, hexc("fff3b0"), True)
    return s.done(rim=hexc("ffa040"))


def ogre_cook(windup=False):
    s = Spr(32, 32, 16, 29)
    skin, lo, apron = hexc("9a8a5a"), hexc("6a5e3a"), hexc("e8e0cc")
    s.rect(8, 22, 13, 28, hexc("3a3a44"))
    s.rect(18, 22, 23, 28, hexc("2c2c34"))
    s.ell(4, 9, 27, 25, skin)
    s.rect(9, 12, 22, 25, apron)
    s.rect(9, 18, 22, 18, hexc("c8c0a8"))
    disc(s.img, 16, 7, 5, skin)
    s.dot(14, 7, hexc("2a2a30"))
    s.dot(18, 7, hexc("2a2a30"))
    s.dot(13, 10, hexc("f2f2ee"))
    s.dot(19, 10, hexc("f2f2ee"))
    s.rect(11, 0, 21, 3, hexc("f2f2ee"))
    s.ell(10, -2, 22, 2, hexc("f2f2ee"))
    s.rect(1, 12, 5, 21, lo)
    if windup:
        s.rect(25, 3, 29, 12, skin)
        s.rect(23, -1, 30, 3, hexc("c8c8c0"))
        s.rect(26, 3, 27, 5, hexc("5a3a20"))
    else:
        s.rect(25, 12, 29, 21, skin)
        s.rect(26, 21, 31, 25, hexc("c8c8c0"))
        s.rect(27, 19, 28, 21, hexc("5a3a20"))
    return s.done(rim=RIM_GRAVE)


# --- The Bureau S1: the Archive -----------------------------------------------------------------------

def silverfish_swarm(windup=False):
    s = Spr(32, 32, 16, 29)
    body, hi = hexc("a8b0b8"), hexc("dce4ea")
    spots = ((9, 16), (21, 19), (12, 25)) if not windup else ((13, 14), (25, 17), (17, 23))
    for x, y in spots:
        s.poly([(x - 5, y), (x, y - 3), (x + 6, y), (x, y + 3)], body)
        s.line([(x - 4, y), (x + 4, y)], hi)
        for k in (-2, 0, 2):
            s.dot(x + k, y - 3, _dk(body))
        s.line([(x + 6, y), (x + 9, y - 3)], body)
        s.line([(x - 5, y), (x - 8, y - 2)], body)
        s.line([(x - 5, y), (x - 8, y + 2)], body)
        s.dot(x + 4, y - 1, hexc("1c1c22"))
    return s.done(rim=RIM_ARCHIVE)


def paper_golem(windup=False):
    s = Spr(32, 32, 16, 29)
    paper = hexc("e8e2d0")

    def text():
        for y in range(14, 21, 2):
            s.rect(9, y, 17, y, hexc("8a8478"))
        s.rect(9, 12, 13, 12, hexc("b0302a"))
        s.poly([(11, 3), (16, 0), (20, 3)], hexc("f6f2e6"))
    _golem(s, paper, windup, hexc("2a5a8a"), text)
    return s.done(rim=RIM_ARCHIVE)


def bookend_gargoyle(windup=False):
    s = Spr(32, 32, 16, 29)

    def perch():
        s.rect(7, 23, 25, 28, hexc("6a2a24"))
        s.rect(7, 23, 25, 24, hexc("e8e2d0"))
        s.rect(22, 23, 25, 28, hexc("4a1e1a"))
        s.rect(10, 26, 21, 26, hexc("c9a24a"))
    _gargoyle(s, hexc("7a7468"), windup, perch)
    return s.done(rim=RIM_ARCHIVE)


def inkblot_ooze(windup=False):
    s = Spr(32, 32, 16, 29)
    h = _ooze(s, hexc("1e2a4a"), windup, hexc("9ad0ff"))
    s.line([(22, 16 - h), (27, 7 - h)], hexc("e8e2d0"), 2)
    s.dot(27, 6 - h, hexc("f6f2e6"))
    if windup:
        disc(s.img, 9, 4, 2.4, hexc("1e2a4a"))
        s.dot(9, 3, hexc("5a6a9a"))
    return s.done(rim=RIM_ARCHIVE)


def red_tape_mummy(windup=False):
    s = Spr(32, 32, 16, 29)
    import concept_season2_enemies as ce
    wrap, tape = hexc("cfc4a4"), hexc("c0302a")
    ce._base(s, wrap, hexc("a89e80"), wrap, hexc("a89e80"), hexc("8a8068"), skin=wrap)
    disc(s.img, 16, 7, 4.5, wrap)
    for y in (4, 13, 17, 21, 25):
        s.line([(10, y), (22, y + 2)], tape)
    s.rect(13, 6, 19, 7, hexc("1c1c22"))
    s.dot(14, 6, hexc("ff6a4a"), True)
    s.dot(18, 6, hexc("ff6a4a"), True)
    if windup:
        s.rect(22, 5, 24, 12, wrap)
        s.line([(23, 5), (29, 1)], tape, 2)
        s.rect(26, 0, 30, 3, hexc("b08a3a"))
    else:
        s.rect(22, 13, 24, 18, wrap)
        s.line([(23, 18), (28, 26)], tape, 2)
    return s.done(rim=RIM_ARCHIVE)


# --- The Bureau S1: the Condemned Wing ----------------------------------------------------------------

def cement_golem(windup=False):
    s = Spr(32, 32, 16, 29)
    grey = hexc("9a988e")

    def drips():
        for x, y in ((9, 22), (15, 22), (22, 21), (12, 10)):
            s.rect(x, y, x, y + 3, hexc("c8c6bc"))
        s.dot(17, 15, hexc("6a685e"))
        s.dot(11, 17, hexc("6a685e"))
    _golem(s, grey, windup, hexc("ffb347"), drips)
    s.rect(4, 26, 27, 28, hexc("c8c6bc"))
    return s.done(rim=RIM_CONDEMNED)


def dust_devil(windup=False):
    s = Spr(32, 32, 16, 29)
    dust, lo = hexc("d8ccb0"), hexc("a8987a")
    w = 3 if windup else 0
    s.poly([(4 - w, 2), (28 + w, 2), (20, 18), (17, 28), (15, 28), (12, 18)], lo)
    for i, y in enumerate(range(3, 26, 4)):
        half = max(2, 12 + w - i * 2)
        s.rect(16 - half, y, 16 + half, y + 1, dust)
    for x, y in ((6, 6), (25, 10), (9, 14), (22, 4)):
        s.rect(x, y, x + 1, y + 1, hexc("6a4e30"))
    s.dot(13, 8, hexc("ffd34d"), True)
    s.dot(19, 8, hexc("ffd34d"), True)
    return s.done(rim=RIM_CONDEMNED)


def loose_nail_gun(windup=False):
    s = Spr(32, 32, 16, 29)
    yel, lo, steel = hexc("e8b52a"), hexc("a87f16"), hexc("8a8e96")
    s.line([(6, 28), (3, 22), (7, 18), (11, 21)], hexc("2a2a30"), 2)
    by = 10 if windup else 14
    s.rect(8, by + 4, 12, by + 13, lo)
    s.rect(8, by, 24, by + 5, yel)
    s.rect(8, by, 24, by + 1, _lt(yel))
    s.rect(20, by + 5, 23, by + 9, steel)
    s.rect(24, by + 1, 27, by + 4, steel)
    s.rect(14, by + 6, 17, by + 9, steel)
    s.dot(12, by + 2, hexc("ff5a4f"), True)
    if windup:
        for x in (28, 29, 30):
            s.dot(x, by + 2, hexc("fff3b0"), True)
    s.ell(7, 27, 25, 29, hexc("2a2a30"))
    return s.done(rim=RIM_CONDEMNED)


def live_wire_serpent(windup=False):
    s = Spr(32, 32, 16, 29)
    cable, stripe, copper = hexc("2a2a30"), hexc("e8b52a"), hexc("d08a4a")
    s.ell(5, 21, 27, 29, cable)
    s.ell(9, 22, 23, 27, hexc("3a3a44"))
    s.d.arc((5, 21, 27, 29), 0, 180, fill=cb.A(stripe))
    pts = [(22, 24), (24, 16), (20, 10), (23, 4)] if windup else [(20, 24), (22, 18), (19, 14), (21, 11)]
    s.line(pts, cable, 4)
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        s.dot((ax + bx) // 2, (ay + by) // 2, stripe)
    hx_, hy = pts[-1]
    s.rect(hx_ - 2, hy - 2, hx_ + 2, hy + 1, copper)
    s.dot(hx_ - 1, hy - 1, hexc("1c1c22"))
    for dx, dy in ((3, -3), (4, 0), (2, -5), (5, -2)):
        s.dot(hx_ + dx, hy + dy, hexc("bfe8ff"), True)
    if windup:
        s.line([(hx_ + 3, hy - 2), (hx_ + 6, hy - 6), (hx_ + 8, hy - 3)], hexc("e8f8ff"))
    return s.done(rim=hexc("bfe8ff"))


# --- Last Call: Wychwood ------------------------------------------------------------------------------

def tusked_boar(windup=False):
    s = Spr(32, 32, 16, 29)
    body = hexc("5a4030")
    hx_, hy = _quad(s, body, windup)
    for x in range(8, 20, 3):
        s.rect(x, 12, x, 14, _dk(body))
    s.rect(28, hy, 30, hy + 2, hexc("c89880"))
    s.poly([(27, hy + 2), (30, hy - 2), (28, hy + 3)], hexc("f2ecd8"))
    s.dot(25, hy - 2, hexc("ff6a4a"), True)
    s.poly([(22, hy - 3), (21, hy - 7), (24, hy - 4)], body)
    return s.done(rim=RIM_WOODS)


def bramble_shambler(windup=False):
    s = Spr(32, 32, 16, 29)
    vine, lo, thorn = hexc("3e5a2a"), hexc("26381a"), hexc("c8b080")
    s.ell(6, 12, 25, 29, lo)
    s.ell(8, 10, 23, 26, vine)
    for pts in (((8, 14), (14, 20), (10, 26)), ((22, 13), (17, 19), (21, 27)), ((12, 10), (19, 16))):
        s.line(list(pts), lo, 2)
    for x, y in ((7, 15), (24, 17), (11, 23), (20, 11), (15, 26), (25, 24)):
        s.dot(x, y, thorn)
    s.dot(13, 15, hexc("ffd34d"), True)
    s.dot(18, 15, hexc("ffd34d"), True)
    if windup:
        s.line([(8, 13), (4, 4), (7, 0)], vine, 3)
        s.line([(23, 13), (27, 4), (24, 0)], vine, 3)
    else:
        s.line([(8, 16), (3, 22), (4, 27)], vine, 3)
        s.line([(23, 16), (28, 22), (27, 27)], vine, 3)
    for x, y in ((4, 23), (28, 23), (6, 4), (26, 5)):
        s.dot(x, y, thorn)
    return s.done(rim=RIM_WOODS)


def spriggan(windup=False):
    s = Spr(32, 32, 16, 29)
    bark, lo, leaf = hexc("7a5a3a"), hexc("4e3a24"), hexc("6aa04a")
    s.rect(13, 22, 14, 28, lo)
    s.rect(17, 22, 18, 28, lo)
    s.rect(12, 14, 19, 22, bark)
    s.rect(17, 14, 19, 22, lo)
    disc(s.img, 15, 10, 4, bark)
    for x, y in ((11, 6), (15, 4), (19, 6), (13, 5), (18, 4)):
        disc(s.img, x, y, 2, leaf)
    s.dot(13, 10, hexc("d0ff8a"), True)
    s.dot(17, 10, hexc("d0ff8a"), True)
    if windup:
        s.line([(18, 11), (27, 8)], hexc("c8b080"), 1)
        s.dot(28, 8, hexc("d0ff8a"), True)
    else:
        s.line([(19, 16), (24, 22)], hexc("c8b080"), 1)
    return s.done(rim=RIM_WOODS)


# --- Last Call: Lowfield ------------------------------------------------------------------------------

def giant_mole(windup=False):
    s = Spr(32, 32, 16, 29)
    dirt, lo, fur, pink = hexc("6a4a2a"), hexc("4a3220"), hexc("3a3438"), hexc("e8a0a8")
    s.ell(3, 20, 29, 29, lo)
    s.ell(5, 19, 27, 26, dirt)
    top = 4 if windup else 12
    s.ell(9, top, 23, 25, fur)
    s.ell(11, top + 1, 17, top + 5, _lt(fur))
    disc(s.img, 16, top + 3, 2, pink)
    s.dot(13, top + 6, hexc("1c1c22"))
    s.dot(19, top + 6, hexc("1c1c22"))
    for side in (-1, 1):
        cx = 16 + side * (9 if windup else 8)
        cy = top + (6 if windup else 9)
        s.ell(cx - 3, cy - 2, cx + 3, cy + 2, pink)
        for k in (-2, 0, 2):
            s.dot(cx + k, cy - 3, hexc("f2ecd8"))
    for x, y in ((4, 18), (27, 17), (8, 17)):
        s.rect(x, y, x + 1, y + 1, dirt)
    return s.done(rim=RIM_FIELDS)


def gnoll_reaper(windup=False):
    s = Spr(32, 32, 16, 29)
    import concept_season2_enemies as ce
    fur, lo = hexc("b8925a"), hexc("8a6a3a")
    ce._base(s, hexc("5a4a3a"), hexc("463a2c"), hexc("4a3e30"), hexc("3a3024"), hexc("241e18"), skin=fur)
    disc(s.img, 15, 7, 4.5, fur)
    s.rect(17, 7, 23, 10, fur)
    s.dot(22, 8, hexc("1c1c22"))
    s.poly([(12, 4), (11, -1), (14, 3)], lo)
    s.poly([(16, 3), (17, -1), (18, 4)], lo)
    for x in (13, 15, 17):
        s.dot(x, 5, hexc("2a2220"))
    s.dot(17, 6, hexc("ffd34d"), True)
    if windup:
        s.line([(4, 22), (8, 2)], hexc("6a4e30"), 2)
        s.poly([(8, 2), (0, 4), (6, 5)], hexc("c8c8d0"))
    else:
        s.line([(22, 26), (25, 6)], hexc("6a4e30"), 2)
        s.poly([(25, 6), (31, 11), (26, 9)], hexc("c8c8d0"))
    return s.done(rim=RIM_FIELDS)


def sinkhole_ooze(windup=False):
    s = Spr(32, 32, 16, 29)
    s.ell(3, 22, 29, 30, hexc("1c140c"))
    h = _ooze(s, hexc("5a6a2a"), windup, hexc("e8f0a0"))
    for x, y in ((9, 22), (21, 24), (15, 19 - h // 2)):
        s.dot(x, y, hexc("8a7a4a"))
    return s.done(rim=RIM_FIELDS)


# --- Last Call: Ashgate streets -----------------------------------------------------------------------

def cobble_golem(windup=False):
    s = Spr(32, 32, 16, 29)
    stone = hexc("7a7470")

    def cobbles():
        for x, y in ((9, 14), (14, 13), (19, 15), (10, 18), (16, 19), (13, 5), (17, 7)):
            s.ell(x - 2, y - 1, x + 2, y + 1, _lt(stone, 0.2))
        s.line([(10, 21), (12, 26), (11, 28)], hexc("4a6a2a"))
    _golem(s, stone, windup, hexc("ffb347"), cobbles)
    return s.done(rim=RIM_CITY)


def rooftop_gargoyle(windup=False):
    s = Spr(32, 32, 16, 29)

    def perch():
        s.rect(9, 22, 22, 28, hexc("8a4a30"))
        s.rect(8, 21, 23, 23, hexc("a85e3a"))
        s.rect(19, 22, 22, 28, hexc("6a3622"))
    _gargoyle(s, hexc("5a5e62"), windup, perch)
    return s.done(rim=RIM_CITY)


def canal_naga(windup=False):
    s = Spr(32, 32, 16, 29)
    scale, lo, fin = hexc("2a7a7a"), hexc("1a4e50"), hexc("e8b05a")
    s.ell(3, 21, 29, 29, lo)
    s.ell(6, 22, 26, 27, scale)
    s.line([(16, 24), (14, 17), (16, 11)], scale, 6)
    s.line([(13, 23), (12, 17)], _lt(scale), 1)
    disc(s.img, 16, 8, 4.5, scale)
    s.poly([(13, 4), (16, 0), (19, 4)], fin)
    s.poly([(11, 7), (8, 4), (11, 10)], fin)
    s.poly([(21, 7), (24, 4), (21, 10)], fin)
    s.dot(14, 8, hexc("ffd34d"), True)
    s.dot(18, 8, hexc("ffd34d"), True)
    if windup:
        s.line([(20, 14), (25, 6)], scale, 2)
        for x, y in ((25, 4), (28, 6), (27, 2)):
            s.dot(x, y, hexc("bfe8ff"), True)
    else:
        s.line([(20, 15), (26, 22)], scale, 2)
    return s.done(rim=RIM_CITY)


def the_breach(windup=False):
    s = Spr(32, 32, 16, 29)
    cob, lo, root = hexc("7a7470"), hexc("4a4642"), hexc("5a4030")
    for x, y in ((5, 22), (11, 25), (20, 25), (26, 22), (8, 28), (23, 28), (15, 20)):
        s.ell(x - 3, y - 2, x + 3, y + 2, cob)
    s.poly([(6, 24), (14, 21), (18, 24), (26, 23), (20, 27), (12, 27)], hexc("0c0806"))
    s.line([(10, 25), (16, 24), (22, 25)], hexc("ff7a3a"))
    s.de.line([(10, 25), (16, 24), (22, 25)], fill=cb.A(hexc("ff7a3a")))
    if windup:
        s.line([(12, 24), (9, 14), (12, 6)], root, 2)
        s.line([(19, 24), (22, 12), (19, 4)], root, 2)
        s.line([(16, 24), (16, 10)], root, 2)
        for x, y in ((12, 6), (19, 4), (16, 10)):
            s.dot(x, y, hexc("ff7a3a"), True)
    else:
        s.line([(12, 24), (10, 19)], root, 2)
        s.line([(20, 24), (22, 20)], root, 2)
    return s.done(rim=RIM_CITY)


ALL = [crate_mimic, pallet_golem, kobold_dockhand, rack_spider, hobgoblin_foreman,
       flatpack_golem, rug_lurker, display_moths, meatball_jelly, assembly_imp,
       lake_toad, marsh_wisp, chapel_bell, animated_armour, dust_sheet_phantom,
       giant_cockroach, sink_lamprey, range_salamander, ogre_cook,
       silverfish_swarm, paper_golem, bookend_gargoyle, inkblot_ooze, red_tape_mummy,
       cement_golem, dust_devil, loose_nail_gun, live_wire_serpent,
       tusked_boar, bramble_shambler, spriggan, giant_mole, gnoll_reaper, sinkhole_ooze,
       cobble_golem, rooftop_gargoyle, canal_naga, the_breach]


def contact_sheet(path):
    from PIL import Image, ImageDraw
    k, cols = 4, 8
    cell = 32 * k * 2 + 24
    rows = (len(ALL) + cols - 1) // cols
    img = Image.new("RGBA", (cols * cell, rows * (32 * k + 30)), (24, 26, 34, 255))
    d = ImageDraw.Draw(img)
    for i, fn in enumerate(ALL):
        x, y = (i % cols) * cell, (i // cols) * (32 * k + 30)
        for j, w in enumerate((False, True)):
            spr = fn(w).img.resize((32 * k, 32 * k), Image.NEAREST)
            img.alpha_composite(spr, (x + j * 32 * k, y))
        d.text((x + 4, y + 32 * k + 4), fn.__name__, fill=(230, 230, 240))
    img.save(path)
    return path


if __name__ == "__main__":
    print(contact_sheet(os.path.join(os.environ.get("TEMP", "."), "bestiary_check.png")))
