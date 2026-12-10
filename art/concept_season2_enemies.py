#!/usr/bin/env python3
"""Concept enemy costumes + biome boards for the Season 2 content run (docs/CONCEPTS.md): Velocorp S2
"Asset Recovery" (Loading Docks, Showroom), Gravemark S2 "The Reading of the Will" (The Grounds,
Kitchens) and the Bureau of Spectacle S1 "The Annual Inspection" (Archive, Condemned Wing). Costumes are painted on the same parametric rig as concept_biomes.py's cast;
promote one into enemy_art.py (with its real palette) when its biome is made for real.

    py art\\concept_season2_enemies.py        # writes docs/art/season2/*.png
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

import concept_biomes as cb
from make_slice import hexc, LOW_H, WALL_H, disc
from PIL import Image, ImageDraw
import fantasy_bestiary as fb

OUT = os.path.join(cb.ms.ROOT, "docs", "art", "season2")
os.makedirs(OUT, exist_ok=True)

Spr = cb.Spr
impact = cb.impact
A = cb.A


def _base(s, shirt, shirt_lo, pants, pants_lo, shoe, skin=None, rim=None):
    sk = skin if skin else hexc("e0b089")
    s.rect(12, 22, 14, 27, pants)
    s.rect(17, 22, 19, 27, pants_lo)
    s.rect(11, 28, 14, 28, shoe)
    s.rect(17, 28, 20, 28, shoe)
    s.rect(10, 12, 21, 21, shirt)
    s.rect(9, 16, 22, 20, shirt)
    s.rect(19, 12, 22, 20, shirt_lo)
    s.rect(10, 21, 21, 21, hexc("2a2a30"))
    s.rect(7, 13, 8, 19, shirt_lo)
    s.rect(7, 20, 8, 21, sk)
    return sk


def pallet_pusher(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("e8b52a"), hexc("a87f16"), hexc("3a3d42"), hexc("2c2f34"), hexc("1c1c20"))
    # hi-vis stripes and a pallet-jack fork frame for a head
    s.rect(10, 15, 21, 15, hexc("f2f2ee"))
    s.rect(10, 19, 21, 19, hexc("f2f2ee"))
    s.rect(12, 2, 20, 9, hexc("565b64"))
    s.rect(13, 3, 19, 8, hexc("767c88"))
    s.rect(11, 1, 12, 10, hexc("3e424a"))
    s.rect(20, 1, 21, 10, hexc("3e424a"))
    s.dot(14, 5, hexc("9ad0ff"))
    s.dot(18, 5, hexc("9ad0ff"))
    if windup:
        s.rect(22, 6, 24, 12, hexc("e8b52a"))
        s.rect(22, 1, 28, 5, hexc("9a7448"))
        s.rect(23, 7, 24, 8, sk)
    else:
        s.rect(22, 13, 24, 17, hexc("e8b52a"))
        s.rect(22, 17, 26, 18, hexc("e8b52a"))
        s.rect(25, 12, 29, 19, hexc("9a7448"))
    return s.done(rim=hexc("ffb45e"))


def shrink_wrap_spectre(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("b8ccd8"), hexc("8aa4b4"), hexc("6a7c88"), hexc("55646e"), hexc("3a444c"))
    # cling-film sheen: pale bands over everything
    for y in (3, 8, 13, 18, 23):
        s.rect(10, y, 21, y, hexc("d8e8f0"))
    disc = cb.disc
    disc(s.img, 16, 7, 4.5, hexc("c8dce8"))
    s.dot(14, 7, hexc("2a3a44"))
    s.dot(18, 7, hexc("2a3a44"))
    if windup:
        s.rect(22, 4, 25, 10, hexc("d8e8f0"))
        s.dot(24, 3, hexc("f2f8ff"))
    else:
        s.rect(22, 13, 25, 18, hexc("d8e8f0"))
    return s.done(rim=hexc("b8e2ff"))


def filing_clerk(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("3f6a52"), hexc("2c4c3a"), hexc("3a3e48"), hexc("2c3038"), hexc("1c1c20"))
    s.rect(15, 12, 16, 19, hexc("8f6f2c"))
    # ledger-green visor head
    s.rect(12, 2, 20, 9, hexc("2c4c3a"))
    s.rect(13, 4, 19, 6, hexc("0b2228"))
    s.dot(14, 5, hexc("63f08a"))
    s.dot(18, 5, hexc("63f08a"))
    if windup:
        s.rect(22, 6, 25, 12, hexc("3f6a52"))
        s.rect(23, 2, 27, 6, hexc("e8e0cc"))
    else:
        s.rect(22, 13, 24, 18, hexc("3f6a52"))
        s.rect(25, 12, 29, 19, hexc("b08f66"))
    return s.done(rim=hexc("3f9a5c"))


def notary(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("8e2a20"), hexc("6a1e16"), hexc("2f3440"), hexc("262a34"), hexc("1a1c22"))
    s.rect(10, 16, 21, 16, hexc("c9a24a"))
    disc(s.img, 16, 7, 4.5, hexc("e0b089"))
    s.dot(14, 7, hexc("2a2a30"))
    s.dot(18, 7, hexc("2a2a30"))
    s.rect(12, 1, 20, 2, hexc("6b5a48"))
    if windup:
        s.rect(22, 5, 25, 12, hexc("8e2a20"))
        s.rect(23, 1, 26, 5, hexc("c9a24a"))
        s.dot(24, 3, hexc("8e2a20"))
    else:
        s.rect(22, 13, 24, 18, hexc("8e2a20"))
        s.rect(25, 12, 29, 19, hexc("e8e0cc"))
    return s.done(rim=hexc("d9493e"))


# --- shared bits ------------------------------------------------------------------------------------

def _head(s, skin, eyes=None, cx=16, cy=7, r=4.5):
    disc(s.img, cx, cy, r, skin)
    e = eyes if eyes else hexc("2a2a30")
    s.dot(cx - 2, cy, e)
    s.dot(cx + 2, cy, e)


def _arm(s, windup, col, item=None, item_up=None):
    """The swing arm: raised on the wind-up (holding item_up), low otherwise (holding item)."""
    if windup:
        s.rect(22, 5, 24, 12, col)
        if item_up:
            item_up()
    else:
        s.rect(22, 13, 24, 18, col)
        if item:
            item()


# --- Velocorp S2: The Loading Docks --------------------------------------------------------------------

def dock_foreman(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("f07a2a"), hexc("b85618"), hexc("3a3d42"), hexc("2c2f34"), hexc("1c1c20"))
    s.rect(10, 15, 21, 15, hexc("f2f2ee"))
    _head(s, sk)
    s.rect(11, 1, 21, 3, hexc("ffd34d"))
    s.rect(10, 3, 22, 4, hexc("e0b020"))
    s.dot(16, 11, hexc("c9c9c9"))
    _arm(s, windup, hexc("f07a2a"),
         lambda: s.rect(25, 12, 29, 19, hexc("b08f66")),
         lambda: (s.rect(23, 0, 28, 5, hexc("b08f66")), s.rect(24, 1, 27, 4, hexc("f2f2ee"))))
    return s.done(rim=hexc("ffb35a"))


def packing_station(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(6, 14, 25, 28, hexc("9a7448"))
    s.rect(6, 14, 25, 16, hexc("b8905e"))
    s.rect(15, 14, 16, 28, hexc("c8b060"))
    s.rect(4, 26, 27, 28, hexc("3a3d42"))
    for x in (6, 11, 16, 21, 26):
        s.dot(x, 27, hexc("767c88"))
    if windup:
        s.rect(5, 8, 15, 13, hexc("b8905e"))
        s.rect(16, 8, 26, 13, hexc("b8905e"))
        s.rect(9, 15, 22, 18, hexc("ffd34d"), True)
        s.dot(13, 16, hexc("2a2a30"))
        s.dot(18, 16, hexc("2a2a30"))
    else:
        s.rect(26, 10, 29, 16, hexc("e8b52a"))
        s.rect(27, 8, 28, 10, hexc("c8c0b0"))
    return s.done(rim=hexc("e8b52a"))


# --- Velocorp S2: The Showroom -------------------------------------------------------------------------

def flatpack_brute(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(11, 20, 14, 27, hexc("c8a878"))
    s.rect(17, 20, 20, 27, hexc("a88a5e"))
    s.rect(9, 9, 22, 20, hexc("e2c896"))
    s.rect(19, 9, 22, 20, hexc("c0a474"))
    for y in (11, 15, 19):
        s.dot(10, y, hexc("6b6b70"))
        s.dot(21, y, hexc("6b6b70"))
    s.rect(11, 2, 20, 8, hexc("e2c896"))
    s.dot(13, 5, hexc("2a2a30"))
    s.dot(18, 5, hexc("2a2a30"))
    s.rect(5, 10, 8, 16, hexc("e2c896"))
    s.rect(5, 17, 8, 22, hexc("c0a474"))
    if windup:
        s.rect(22, 3, 24, 10, hexc("e2c896"))
        s.rect(21, 0, 30, 2, hexc("2f6fd0"))
    else:
        s.rect(22, 12, 24, 18, hexc("e2c896"))
        s.rect(24, 18, 28, 19, hexc("8a8e96"))
    return s.done(rim=hexc("ffd34d"))


def canteen_server(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("f2f2ee"), hexc("cfcfc8"), hexc("2f6fd0"), hexc("24589f"), hexc("1c1c20"))
    s.rect(11, 14, 20, 21, hexc("ffffff"))
    _head(s, sk)
    s.rect(11, 1, 21, 4, hexc("d8dce4"))
    _arm(s, windup, hexc("f2f2ee"),
         lambda: (s.rect(24, 16, 30, 17, hexc("8a8e96")), s.dot(26, 15, hexc("8a4a2a")), s.dot(28, 15, hexc("8a4a2a"))),
         lambda: disc(s.img, 25, 3, 2.2, hexc("8a4a2a")))
    return s.done(rim=hexc("ffd34d"))


def showroom_guide(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("2f6fd0"), hexc("24589f"), hexc("3a3e48"), hexc("2c3038"), hexc("1c1c20"))
    s.rect(15, 12, 16, 20, hexc("ffd34d"))
    _head(s, sk)
    s.rect(11, 1, 21, 3, hexc("5a3a20"))
    _arm(s, windup, hexc("2f6fd0"),
         lambda: (s.rect(25, 8, 25, 20, hexc("8a8e96")), s.rect(23, 6, 30, 10, hexc("ffd34d")), s.dot(29, 8, hexc("2f6fd0"))),
         lambda: (s.rect(23, 0, 30, 4, hexc("ffd34d")), s.rect(26, 1, 29, 3, hexc("2f6fd0"))))
    return s.done(rim=hexc("ffd34d"))


def returns_desk(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(4, 15, 27, 28, hexc("e2c896"))
    s.rect(4, 13, 27, 15, hexc("2f6fd0"))
    s.rect(8, 18, 23, 21, hexc("ffd34d"))
    s.dot(10, 12, hexc("c9a24a"))
    s.rect(9, 11, 11, 11, hexc("c9a24a"))
    if windup:
        s.rect(17, 2, 19, 13, hexc("8a8e96"))
        s.rect(15, 0, 21, 2, hexc("8a8e96"))
    else:
        s.rect(17, 8, 19, 13, hexc("8a8e96"))
        s.rect(15, 7, 21, 8, hexc("8a8e96"))
    return s.done(rim=hexc("2f6fd0"))


def gordon_reach_truck(windup=False):
    s = Spr(48, 48, 24, 44)
    # the truck body, cab and mast
    s.rect(10, 26, 34, 40, hexc("e8b52a"))
    s.rect(10, 26, 34, 28, hexc("ffd34d"))
    s.rect(28, 28, 34, 40, hexc("b88a16"))
    for cx in (14, 30):
        disc(s.img, cx, 42, 3, hexc("1c1c20"))
    s.rect(12, 12, 13, 26, hexc("3a3d42"))
    s.rect(26, 12, 27, 26, hexc("3a3d42"))
    s.rect(12, 11, 27, 12, hexc("3a3d42"))
    # Gordon in the cab: hi-vis, tie, lanyard
    disc(s.img, 20, 18, 3.5, hexc("e0b089"))
    s.dot(19, 18, hexc("2a2a30"))
    s.dot(21, 18, hexc("2a2a30"))
    s.rect(17, 21, 23, 26, hexc("d8e030"))
    s.rect(20, 21, 20, 25, hexc("8e2a20"))
    # the forks and the boardroom table
    fy = 18 if windup else 34
    s.rect(34, fy + 6, 46, fy + 7, hexc("767c88"))
    s.rect(33, fy - 2, 47, fy + 3, hexc("5a3a20"))
    s.rect(33, fy - 2, 47, fy - 1, hexc("7a5230"))
    s.rect(35, fy + 3, 36, fy + 5, hexc("5a3a20"))
    s.rect(44, fy + 3, 45, fy + 5, hexc("5a3a20"))
    if windup:
        s.dot(8, 24, hexc("ff5a4f"), True)
    return s.done(rim=hexc("ffb35a"))


# --- Gravemark S2: The Grounds ------------------------------------------------------------------------

def topiary_hound(windup=False):
    s = Spr(32, 32, 16, 29)
    g, gl, gd = hexc("3c7a3a"), hexc("56a04a"), hexc("2a5628")
    ry = -3 if windup else 0
    s.ell(7, 14 + ry, 24, 23 + ry, g)
    s.ell(8, 14 + ry, 18, 18 + ry, gl)
    disc(s.img, 24, 12 + ry, 4.5, g)
    s.rect(26, 13 + ry, 30, 15 + ry, gd)
    s.dot(24, 11 + ry, hexc("ffd34d"), True)
    for x in (9, 13, 19, 22):
        s.rect(x, 22, x + 1, 28, gd)
    s.rect(3, 13 + ry, 6, 15 + ry, g)
    return s.done(rim=hexc("9ad06a"))


def scarecrow(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(15, 20, 16, 28, hexc("6b4a2a"))
    s.rect(9, 11, 22, 21, hexc("5a5a3a"))
    s.rect(12, 14, 14, 16, hexc("8e2a20"))
    s.rect(4, 12, 27, 13, hexc("6b4a2a"))
    s.dot(4, 14, hexc("d8c060"))
    s.dot(27, 14, hexc("d8c060"))
    disc(s.img, 16, 7, 4.5, hexc("c8b088"))
    s.dot(14, 7, hexc("2a2a30"))
    s.dot(18, 7, hexc("2a2a30"))
    s.rect(14, 9, 18, 9, hexc("2a2a30"))
    s.rect(10, 2, 22, 3, hexc("a88a48"))
    s.rect(13, 0, 19, 2, hexc("a88a48"))
    if windup:
        s.rect(24, 4, 26, 12, hexc("5a5a3a"))
        disc(s.img, 25, 3, 2.2, hexc("a03a2a"))
    return s.done(rim=hexc("9ad06a"))


def groundskeeper(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("4a5a3a"), hexc("36442a"), hexc("5a4a3a"), hexc("463a2c"), hexc("2a2220"))
    _head(s, sk)
    s.rect(12, 9, 20, 12, hexc("b8b8b0"))
    s.rect(11, 1, 21, 4, hexc("6b6b58"))
    _arm(s, windup, hexc("4a5a3a"),
         lambda: (s.rect(25, 14, 26, 24, hexc("c8c8c0")), s.rect(27, 14, 28, 24, hexc("a8a8a0"))),
         lambda: (s.line([(23, 4), (30, 0)], hexc("c8c8c0")), s.line([(23, 6), (30, 6)], hexc("a8a8a0"))))
    return s.done(rim=hexc("9ad06a"))


def ornamental_fountain(windup=False):
    s = Spr(32, 32, 16, 29)
    s.ell(3, 20, 28, 29, hexc("8a8a80"))
    s.ell(5, 21, 26, 26, hexc("2a3a44"))
    s.rect(14, 10, 17, 22, hexc("8a8a80"))
    disc(s.img, 16, 8, 3.5, hexc("a0a098"))
    s.dot(15, 8, hexc("2a2a30"))
    s.dot(17, 8, hexc("2a2a30"))
    water = hexc("b8e2ff") if windup else hexc("5a7a8a")
    s.rect(10, 22, 21, 24, water, windup)
    if windup:
        for x in (8, 23):
            s.rect(x, 16, x, 21, hexc("b8e2ff"), True)
    return s.done(rim=hexc("c8c8ff"))


# --- Gravemark S2: The Kitchens ------------------------------------------------------------------------

def scullery_ghoul(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("6a6a5a"), hexc("54544a"), hexc("3a3a34"), hexc("2c2c28"), hexc("1c1c18"), skin=hexc("a8b8a0"))
    s.rect(11, 14, 20, 21, hexc("c8c0a8"))
    _head(s, hexc("a8b8a0"), hexc("e8f0a0"))
    s.rect(11, 2, 21, 4, hexc("e8e0cc"))
    _arm(s, windup, hexc("a8b8a0"),
         lambda: s.rect(23, 18, 26, 23, hexc("d8d0c0")),
         lambda: s.rect(22, 0, 26, 5, hexc("d8d0c0")))
    return s.done(rim=hexc("c8c8ff"))


def pan_poltergeist(windup=False):
    s = Spr(32, 32, 16, 29)
    s.ell(9, 8, 22, 22, hexc("c8d8e8"))
    s.poly([(10, 18), (21, 18), (19, 27), (16, 24), (13, 27)], hexc("c8d8e8"))
    s.dot(13, 13, hexc("2a3a44"))
    s.dot(18, 13, hexc("2a3a44"))
    s.ell(14, 16, 17, 19, hexc("2a3a44"))
    pans = [(4, 6), (26, 10), (5, 22)] if not windup else [(4, 6), (24, 1), (5, 22)]
    for x, y in pans:
        disc(s.img, x, y, 2.6, hexc("c87a3a"))
        s.dot(x - 1, y - 1, hexc("f0b070"))
    return s.done(rim=hexc("c8c8ff"))


def head_cook(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("3a3a44"), hexc("2c2c34"), hexc("2c2c34"), hexc("222228"), hexc("1a1a1e"))
    s.rect(10, 13, 21, 24, hexc("e8e0cc"))
    _head(s, sk)
    s.rect(11, 0, 21, 4, hexc("f2f2ee"))
    _arm(s, windup, hexc("3a3a44"),
         lambda: (s.rect(25, 13, 28, 18, hexc("c8c8c0")), s.rect(25, 18, 26, 21, hexc("5a3a20"))),
         lambda: (s.rect(23, 0, 28, 4, hexc("c8c8c0")), s.rect(23, 4, 24, 7, hexc("5a3a20"))))
    return s.done(rim=hexc("c8c8ff"))


def dumbwaiter(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(7, 2, 24, 28, hexc("3a2a1c"))
    s.rect(15, 0, 16, 6, hexc("a88a48"))
    s.rect(9, 8, 22, 26, hexc("6b4a2a"))
    if windup:
        s.rect(10, 9, 21, 25, hexc("0c0a08"))
        s.dot(13, 15, hexc("e8f0a0"), True)
        s.dot(18, 15, hexc("e8f0a0"), True)
        s.rect(12, 20, 19, 21, hexc("c8c0a8"))
    else:
        s.rect(15, 9, 16, 25, hexc("4a3220"))
        s.dot(13, 17, hexc("c9a24a"))
        s.dot(18, 17, hexc("c9a24a"))
    return s.done(rim=hexc("c8c8ff"))


def the_gravy(windup=False):
    s = Spr(48, 48, 24, 44)
    h = 6 if windup else 0
    s.ell(4, 22 - h, 44, 46, hexc("6a3a1a"))
    s.ell(8, 20 - h, 40, 36 - h, hexc("8a4e22"))
    s.ell(12, 22 - h, 26, 28 - h, hexc("b07034"))
    # Percival's hunting cap
    s.rect(18, 14 - h, 32, 19 - h, hexc("8a7a5a"))
    s.rect(16, 18 - h, 34, 20 - h, hexc("6b5e44"))
    # eyes, mouth, and a relative's hand sticking out
    s.dot(20, 26 - h, hexc("ffd34d"), True)
    s.dot(29, 26 - h, hexc("ffd34d"), True)
    s.ell(19, 31 - h, 30, 35 - h, hexc("2a1408"))
    s.rect(38, 30, 40, 36, hexc("e0b089"))
    s.rect(37, 28, 41, 30, hexc("e0b089"))
    for x, y in ((6, 44), (42, 43), (2, 40)):
        s.dot(x, y, hexc("8a4e22"))
    if windup:
        s.rect(40, 8, 44, 24, hexc("8a4e22"))
        disc(s.img, 42, 8, 3, hexc("8a4e22"))
    return s.done(rim=hexc("c8c8ff"))


# --- The Bureau S1: The Archive ------------------------------------------------------------------------

def records_supervisor(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("7a5a8a"), hexc("5e4470"), hexc("3a3e48"), hexc("2c3038"), hexc("1c1c20"))
    _head(s, sk)
    disc(s.img, 16, 2, 2.5, hexc("8a8a90"))
    s.rect(13, 6, 19, 7, hexc("c9a24a"))
    _arm(s, windup, hexc("7a5a8a"),
         lambda: s.rect(25, 13, 29, 17, hexc("f2f2ee")),
         lambda: (s.rect(23, 0, 28, 3, hexc("f2f2ee")), s.rect(24, 1, 27, 1, hexc("d9493e"))))
    return s.done(rim=hexc("3f9a5c"))


def shredder(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(7, 12, 24, 28, hexc("3a3e48"))
    s.rect(7, 8, 24, 12, hexc("565b64"))
    s.rect(9, 11, 22, 12, hexc("0a0a0c"))
    for x in range(10, 22, 2):
        s.dot(x, 11, hexc("c8c8c0"))
    s.dot(21, 9, hexc("63f08a") if not windup else hexc("ff5a4f"), True)
    for x in (9, 13, 17, 21):
        s.rect(x, 14, x, 22 if windup else 18, hexc("f2f2ee"))
    if windup:
        s.rect(12, 2, 19, 8, hexc("f2f2ee"))
    return s.done(rim=hexc("3f9a5c"))


# --- The Bureau S1: The Condemned Wing -----------------------------------------------------------------

def wet_floor_sign(windup=False):
    s = Spr(32, 32, 16, 29)
    s.poly([(16, 2), (24, 22), (8, 22)], hexc("ffd34d"))
    s.poly([(16, 2), (24, 22), (20, 22)], hexc("d9b020"))
    s.rect(15, 9, 16, 13, hexc("1c1c20"))
    s.rect(13, 15, 18, 16, hexc("1c1c20"))
    s.dot(13, 7, hexc("1c1c20"))
    s.dot(18, 7, hexc("1c1c20"))
    s.rect(10, 22, 11, 28, hexc("1c1c20"))
    s.rect(20, 22, 21, 28, hexc("1c1c20"))
    if windup:
        s.rect(23, 4, 25, 12, hexc("ffd34d"))
    s.ell(3, 26, 13, 29, hexc("7ab0d0"))
    return s.done(rim=hexc("ffd34d"))


def exposed_wiring(windup=False):
    s = Spr(32, 32, 16, 29)
    s.ell(6, 20, 25, 28, hexc("1c1c20"))
    s.ell(9, 21, 22, 26, hexc("2a2a30"))
    s.line([(16, 22), (14, 14), (19, 8), (16, 3)], hexc("d9493e"), 2)
    s.line([(18, 23), (22, 15), (20, 9)], hexc("3b6fd1"), 2)
    s.rect(15, 2, 17, 3, hexc("c9a24a"))
    if windup:
        for x, y in ((12, 1), (20, 0), (22, 5), (10, 5)):
            s.dot(x, y, hexc("b8e2ff"), True)
        s.line([(16, 2), (24, 0)], hexc("ffffff"))
    return s.done(rim=hexc("b8e2ff"))


def foreman_1712(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("8aa0b8"), hexc("6e84a0"), hexc("6e7c90"), hexc("5a6878"), hexc("44505e"), skin=hexc("c8d8e8"))
    s.rect(10, 13, 21, 24, hexc("a89070"))
    _head(s, hexc("c8d8e8"), hexc("2a3a44"))
    s.rect(11, 1, 21, 3, hexc("5a4a3a"))
    _arm(s, windup, hexc("8aa0b8"),
         lambda: (s.rect(25, 14, 26, 22, hexc("8a6a4a")), s.rect(24, 13, 28, 15, hexc("8a8e96"))),
         lambda: (s.rect(25, 0, 26, 8, hexc("8a6a4a")), s.rect(23, 0, 29, 2, hexc("8a8e96"))))
    return s.done(rim=hexc("c8c8ff"))


def scaffold(windup=False):
    s = Spr(32, 32, 16, 29)
    for x in (6, 25):
        s.rect(x, 4, x + 1, 28, hexc("8a8e96"))
    s.line([(7, 26), (25, 6)], hexc("6b6f78"))
    s.rect(4, 14, 28, 15, hexc("b08f66"))
    s.rect(4, 4, 28, 5, hexc("b08f66"))
    s.rect(4, 26, 28, 27, hexc("b08f66"))
    by = 6 if windup else 0
    s.rect(18, 0 + by, 23, 4 + by, hexc("6b6f78"))
    s.rect(14, 11, 18, 13, hexc("ffd34d"))
    if windup:
        s.dot(20, 12, hexc("ff5a4f"), True)
    return s.done(rim=hexc("ffd34d"))


def clerk_of_records(windup=False):
    s = Spr(48, 48, 24, 44)
    # a tall clerk: black coat, sleeve garters, ink-stained
    s.rect(18, 34, 22, 44, hexc("1c1c22"))
    s.rect(26, 34, 30, 44, hexc("14141a"))
    s.rect(15, 16, 33, 35, hexc("2a2a34"))
    s.rect(29, 16, 33, 35, hexc("1e1e28"))
    s.rect(22, 16, 26, 26, hexc("e8e0cc"))
    s.rect(15, 22, 18, 23, hexc("8e2a20"))
    for x, y in ((20, 30), (27, 25), (24, 33)):
        s.dot(x, y, hexc("0a0a14"))
    disc(s.img, 24, 10, 5.5, hexc("d8c8b0"))
    s.dot(22, 10, hexc("2a2a30"))
    s.dot(26, 10, hexc("2a2a30"))
    s.rect(20, 9, 28, 9, hexc("c9a24a"))
    s.rect(19, 3, 29, 5, hexc("2a2a34"))
    # the Great Stamp
    if windup:
        s.rect(33, 4, 36, 18, hexc("2a2a34"))
        s.rect(34, 0, 46, 3, hexc("5a3a20"))
        s.rect(38, 3, 42, 8, hexc("5a3a20"))
        s.rect(33, 8, 47, 12, hexc("8e2a20"), True)
    else:
        s.rect(33, 18, 36, 30, hexc("2a2a34"))
        s.rect(36, 26, 47, 30, hexc("8e2a20"))
        s.rect(40, 20, 43, 26, hexc("5a3a20"))
        s.rect(38, 17, 45, 20, hexc("5a3a20"))
    return s.done(rim=hexc("d9493e"))


# --- The sheet -----------------------------------------------------------------------------------------

ROSTERS = [
    ("VELOCORP S2: ASSET RECOVERY", hexc("ff5a58"), [
        ("The Loading Docks", hexc("e8b52a"), [
            ("Crate Mimic", "grunt", fb.crate_mimic), ("Pallet Golem", "grunt", fb.pallet_golem),
            ("Kobold Dockhands", "grunt", fb.kobold_dockhand), ("Rack Spider", "spitter", fb.rack_spider),
            ("Hobgoblin Foreman", "supervisor", fb.hobgoblin_foreman),
            ("The Packing Station", "hr_rep / generator", packing_station)]),
        ("The Showroom", hexc("2f6fd0"), [
            ("Flat-Pack Golem", "grunt", fb.flatpack_golem), ("Rug Lurker", "grunt", fb.rug_lurker),
            ("Display Moths", "spitter", fb.display_moths), ("Meatball Jelly", "spitter", fb.meatball_jelly),
            ("Assembly Imp", "supervisor", fb.assembly_imp), ("The Returns Desk", "hr_rep / generator", returns_desk),
            ("GORDON ON THE REACH TRUCK", "boss", gordon_reach_truck)]),
    ]),
    ("GRAVEMARK S2: THE READING OF THE WILL", hexc("9e8cff"), [
        ("The Grounds", hexc("3c7a3a"), [
            ("Topiary Hound", "grunt", topiary_hound), ("Lake Toad", "grunt", fb.lake_toad),
            ("The Scarecrow", "spitter", scarecrow), ("Marsh Wisp", "spitter", fb.marsh_wisp),
            ("The Groundskeeper", "supervisor", groundskeeper),
            ("The Chapel Bell", "hr_rep / generator", fb.chapel_bell)]),
        ("The Kitchens", hexc("b06a2c"), [
            ("Giant Cockroach", "grunt", fb.giant_cockroach), ("Sink Lamprey", "grunt", fb.sink_lamprey),
            ("Copper-Pan Poltergeist", "spitter", pan_poltergeist), ("Range Salamander", "spitter", fb.range_salamander),
            ("The Ogre Cook", "supervisor", fb.ogre_cook), ("The Dumbwaiter", "hr_rep / generator", dumbwaiter),
            ("THE GRAVY", "boss", the_gravy)]),
        ("The Manor, re-dressed", hexc("6a5a8a"), [
            ("Animated Armour", "grunt", fb.animated_armour), ("Dust-Sheet Phantom", "spitter", fb.dust_sheet_phantom)]),
    ]),
    ("THE BUREAU OF SPECTACLE S1: THE ANNUAL INSPECTION", hexc("5fd08a"), [
        ("The Archive", hexc("3f6a52"), [
            ("Silverfish Swarm", "grunt", fb.silverfish_swarm), ("Paper Golem", "grunt", fb.paper_golem),
            ("Bookend Gargoyle", "grunt", fb.bookend_gargoyle), ("Inkblot Ooze", "spitter", fb.inkblot_ooze),
            ("The Red-Tape Mummy", "supervisor", fb.red_tape_mummy), ("The Shredder", "hr_rep / generator", shredder)]),
        ("The Condemned Wing", hexc("d9c23a"), [
            ("Wet Floor Sign", "grunt", wet_floor_sign), ("Cement Golem", "grunt", fb.cement_golem),
            ("Dust Devil", "grunt", fb.dust_devil), ("Loose Nail Gun", "spitter", fb.loose_nail_gun),
            ("Live-Wire Serpent", "spitter", fb.live_wire_serpent), ("The 1712 Foreman", "supervisor", foreman_1712),
            ("The Scaffold", "hr_rep / generator", scaffold), ("THE CLERK OF RECORDS", "boss", clerk_of_records)]),
    ]),
]

# Older humanoid costumes the rosters replaced; kept so storyboards and _rig_enemy can still find them.
RETIRED = [pallet_pusher, shrink_wrap_spectre, filing_clerk, notary, dock_foreman, flatpack_brute, canteen_server,
           showroom_guide, scullery_ghoul, head_cook, records_supervisor, exposed_wiring, ornamental_fountain]

ENEMY_CONCEPTS = {make.__name__: make for _, _, sets in ROSTERS for _, _, es in sets for _, _, make in es}
ENEMY_CONCEPTS.update({make.__name__: make for make in RETIRED})

SCALE = 3


def _big(spr):
    return spr.img.resize((spr.img.width * SCALE, spr.img.height * SCALE), Image.NEAREST)


def main():
    LABEL_W, CELL_W, BOSS_W = 170, 232, 320
    W = 60 + LABEL_W + max(sum(BOSS_W if k == "boss" else CELL_W for _, k, _ in es) for _, _, sets in ROSTERS for _, _, es in sets)
    ROW_H, HEAD_H = 186, 44
    rows = sum(len(sets) for _, _, sets in ROSTERS)
    H = 80 + len(ROSTERS) * HEAD_H + rows * ROW_H + 30
    sheet = Image.new("RGBA", (W, H), (10, 11, 16, 255))
    d = ImageDraw.Draw(sheet)
    ft, fh, fn, fk = cb.font("bahnschrift.ttf", 28), cb.font("bahnschrift.ttf", 20), cb.font("bahnschrift.ttf", 15), cb.font("segoeui.ttf", 13)
    d.text((30, 22), "SEASON 2 ENEMY ROSTERS (concept): idle and wind-up; creatures native to each set", font=ft, fill=(240, 240, 245))
    y = 80
    for show, accent, sets in ROSTERS:
        d.rectangle((30, y + 6, W - 30, y + 8), fill=accent)
        d.text((30, y + 12), show, font=fh, fill=accent)
        y += HEAD_H
        for set_name, col, enemies in sets:
            d.rectangle((30, y, W - 30, y + ROW_H - 12), fill=(15, 17, 24), outline=(40, 43, 54))
            d.rectangle((30, y, 36, y + ROW_H - 12), fill=col)
            for i, ln in enumerate(set_name.split(" ", 1)):
                d.text((48, y + 14 + i * 22), ln, font=fh, fill=(225, 225, 235))
            x = 30 + LABEL_W
            for name, kind, make in enemies:
                boss = kind == "boss"
                a, b = _big(make(False)), _big(make(True))
                cw = BOSS_W if boss else CELL_W
                base_y = y + ROW_H - 58
                d.ellipse((x + 8, base_y - 8, x + cw - 18, base_y + 6), fill=tuple(int(c * 0.35) for c in col))
                sheet.alpha_composite(a, (x + 4, base_y - a.height + 6))
                sheet.alpha_composite(b, (x + 8 + a.width, base_y - b.height + 6))
                d.text((x + 6, base_y + 10), name, font=fn, fill=(255, 211, 77) if boss else (230, 230, 238))
                d.text((x + 6, base_y + 28), kind, font=fk, fill=(150, 150, 165))
                x += cw
            y += ROW_H
    d.text((30, H - 26), "docs/CONCEPTS.md  ·  art/concept_season2_enemies.py  ·  promote a costume into art/enemy_art.py when its biome is built",
           font=fk, fill=(110, 110, 125))
    sheet.save(os.path.join(OUT, "enemy_concepts.png"), optimize=True)
    print("wrote enemy_concepts")

    # Biome boards (the Loading Docks; the others come when their biomes are built)
    import concept_season2
    for make in (concept_season2.biome_loading_docks,):
        b = make()
        m = cb.mockup(b)
        m.save(os.path.join(OUT, b["id"] + "_mockup.png"), optimize=True)
        cb.board(b, m).save(os.path.join(OUT, b["id"] + "_board.png"), optimize=True)
        print("wrote", b["id"])
    print("done")


if __name__ == "__main__":
    main()
