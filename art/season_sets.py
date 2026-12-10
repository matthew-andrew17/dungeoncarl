#!/usr/bin/env python3
"""Concept set painters for every new season set in docs/CONCEPTS.md: the Loading Docks and the Showroom
(Velocorp S2 "Asset Recovery"), the Grounds' garden props and the Kitchens (Gravemark S2 "The Reading of the Will"),
the Archive and the Condemned Wing (the Bureau of Spectacle S1 "The Annual Inspection").

Each biome_* returns the dict concept_biomes.mockup() renders (a 640x360 lit frame at 3x with HUD, System AI
box and the show-runner's chyron). Same geometry as concept_biomes.py / biome_art.py (32x16 iso tiles, 24 px
walls, 6 px front edges), so a painter lifts into biome_art.py when its biome is built for real.
Used by season_content_visuals.py; nothing in the game reads this file.
"""
from __future__ import annotations

import math
import os
import sys

from PIL import ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import concept_biomes as cb  # noqa: E402
import concept_season2 as cs  # noqa: E402
import concept_season2_enemies as ce  # noqa: E402
import fantasy_bestiary as fb  # noqa: E402
from make_slice import LOW_H, WALL_H, h32, hexc, mix  # noqa: E402

Spr, diamond, block, noise_cap, iso, hx = cb.Spr, cb.diamond, cb.block, cb.noise_cap, cb.iso, cb.hx
PART_H = 14
WARM = (1.0, 0.72, 0.42)


def contestant(row=0, col=0, flip=False):
    return cb.actor_spr(cb.sheet_frame("contestant", row, col), flip)


def light(cx, cy, r, col, inten):
    return iso(cx, cy, 0, 0) + (r, col, inten)


def tiles_of(floor, pit, face, cap, variants, inner_face=None, inner_cap=None):
    t = {
        "floor": [floor(0), floor(1), floor(2)],
        "pit": pit(),
        "wall": [block(WALL_H, cap, face(v, WALL_H)) for v in variants],
        "low": block(LOW_H, cap, face(variants[0], LOW_H)),
    }
    if inner_face is not None:
        t["inner"] = block(PART_H, inner_cap or cap, inner_face)
    return t


def chyron_record(frame, speaker, line):
    """The Bureau of Spectacle: a public-access government card, seal and FOR THE RECORD tab."""
    d = ImageDraw.Draw(frame, "RGBA")
    x0, y0, x1, y1 = 700, 890, 1580, 1030
    d.rectangle((x0, y0, x1, y1), fill=(226, 230, 214, 245))
    d.rectangle((x0, y0, x1, y0 + 8), fill=(63, 106, 82))
    d.rectangle((x0, y1 - 8, x1, y1), fill=(63, 106, 82))
    cx, cy = x0 + 70, (y0 + y1) // 2
    d.ellipse((cx - 48, cy - 48, cx + 48, cy + 48), fill=(63, 106, 82))
    d.ellipse((cx - 40, cy - 40, cx + 40, cy + 40), outline=(226, 230, 214), width=3)
    d.text((cx - 26, cy - 18), "ODS", font=cb.font("georgiab.ttf", 30), fill=(226, 230, 214))
    fs, fl = cb.font("consolab.ttf", 24), cb.font("consola.ttf", 27)
    d.text((x0 + 140, y0 + 18), speaker.upper(), font=fs, fill=(63, 106, 82))
    for i, ln in enumerate(cb.wrap(d, line, fl, x1 - x0 - 170)[:2]):
        d.text((x0 + 140, y0 + 54 + 34 * i), ln, font=fl, fill=(34, 38, 34))
    d.rectangle((x0, y0 - 40, x0 + 250, y0 - 4), fill=(63, 106, 82))
    d.text((x0 + 12, y0 - 38), "FOR THE RECORD", font=fs, fill=(240, 240, 228))
    d.text((x0 + 266, y0 - 38), "PUBLIC ACCESS  •  CHANNEL 7B", font=fs, fill=(255, 255, 255),
           stroke_width=2, stroke_fill=(0, 0, 0))


def base(b, **kw):
    d = dict(decals=[], lights=[], rel_lights=True, pit_glow=None, particles="dust", overlay=0.2, letterbox=False,
             vignette=0.0, telegraph=None, player_light=None, actor_floor=0.7, wall_var={})
    d.update(b)
    d.update(kw)
    return d


# ==================================================================================================
# The Loading Docks (Velocorp S2, floors 1-3). The concept_season2 painter, with the S2 cast and story.
# ==================================================================================================

def biome_loading_docks():
    b = cs.biome_loading_docks()
    b["rows"] = [r.replace("C", ".") for r in b["rows"]]  # 'C' was never a terrain char: crates are props
    b["actors"] = [((10.5, 5.4), contestant(flip=True)), ((6.2, 5.0), fb.pallet_golem()),
                   ((11.2, 8.4), fb.crate_mimic(True)), ((3.0, 6.2), fb.rack_spider()),
                   ((8.4, 7.6), fb.kobold_dockhand(True)), ((12.6, 2.2), fb.hobgoblin_foreman())]
    b["chyron"] = lambda f: cb.chyron_live(f, "Chad, Executive Producer",
                                           "Velocorp owns every chair in this dungeon! Somebody crated them. Follow the crates, champ!",
                                           (255, 90, 88))
    b["system"] = "The Loading Docks. Every crate here is labelled GORDON. So, somehow, is the floor."
    b["title"], b["sub"] = "THE LOADING DOCKS - FLOOR 2/5", "ENEMIES 31   STRIKE 3:40"
    return b


# ==================================================================================================
# The Showroom (Velocorp S2, floors 4-5): bright flat-pack warehouse, model rooms, arrows on the floor.
# ==================================================================================================

SH = hx({"floor": "d8dade", "floor_lo": "c4c7cd", "seam": "aeb2ba", "scuff": "b8bcc4", "arrow": "f2c230",
         "arrow_lo": "c99a18", "white": "f4f4f0", "white_lo": "dcdcd6", "blue": "2f6fd0", "blue_lo": "1f4f9c",
         "yellow": "f2c230", "birch": "e2c896", "birch_lo": "c0a26e", "birch_hi": "f2deb4", "box": "c9a878",
         "box_lo": "a4865a", "void": "1a1c22", "chute": "2a2e36", "red": "d9493e", "sofa": "3a64b0",
         "sofa_lo": "284a86", "steel": "8a929e", "steel_lo": "5e6672", "rug": "e86a4a", "rug_lo": "c4523a"})


def sh_floor(v):
    def fn(x, y, u, w):
        if u < 0.03 or w < 0.03:
            return SH["seam"]
        c = SH["floor"] if (int(u * 4) + int(w * 4)) % 2 else SH["floor_lo"]
        if h32(x, y, 31 + v) % 37 == 0:
            c = SH["scuff"]
        if v == 2 and h32(x // 32, y // 16, 3) % 4 == 0 and 0.3 < u < 0.7 and 0.3 < w < 0.7:
            c = SH["rug"] if (int(u * 10) + int(w * 10)) % 3 else SH["rug_lo"]
        return c
    return diamond(fn)


def sh_pit():
    def fn(x, y, u, w):
        k = (u * 6) % 1
        return SH["chute"] if k < 0.85 else SH["steel_lo"]
    return diamond(fn)


def sh_face(variant, height):
    def face(u, vy, left):
        c = SH["white"] if h32(int(u), int(vy), 3) % 11 else SH["white_lo"]
        if vy < 1:
            return SH["white"]
        if height <= 10:
            return SH["blue"] if vy < height - 2 else SH["blue_lo"]
        if height - 5 <= vy < height - 2:
            return SH["blue"]
        if vy >= height - 2:
            return SH["blue_lo"]
        if 3 <= vy < 5:
            c = SH["yellow"]
        if variant == "racks" and 6 <= vy < height - 5:
            shelf = int(vy - 6) % 6
            if shelf == 0:
                return SH["steel"]
            return SH["box"] if (int(u) // 3 + int(vy) // 6) % 2 else SH["box_lo"]
        if variant == "price" and 3 <= u <= 12 and 7 <= vy < 14:
            c = SH["yellow"]
            if 9 <= vy < 11 and 5 <= u <= 10:
                c = SH["red"]
        if variant == "kitchen" and 8 <= vy < height - 5:
            c = SH["birch"] if int(u) % 5 else SH["birch_lo"]
            if int(u) % 5 == 2 and 11 <= vy < 13:
                c = SH["steel"]
        return c
    return face


def sh_part(u, vy, left):
    if vy < 1:
        return SH["birch_hi"]
    if vy >= PART_H - 2:
        return SH["birch_lo"]
    return SH["white"] if int(u) % 7 else SH["white_lo"]


def sh_sofa():
    s = Spr(32, 28, 16, 24)
    s.box(7, 4, 5, SH["sofa"], SH["sofa_lo"], mix(SH["sofa_lo"], (0, 0, 0), 0.2))
    s.box(7, 1.5, 9, mix(SH["sofa"], (255, 255, 255), 0.1), SH["sofa_lo"], SH["sofa_lo"], oy=-3)
    return s.done()


def sh_shelf():
    s = Spr(24, 36, 12, 32)
    s.box(5, 2, 22, SH["birch_hi"], SH["birch"], SH["birch_lo"])
    for z in (6, 12, 18):
        s.rect(6, 31 - z - 4, 11, 31 - z - 1, SH["box"] if z != 12 else SH["blue"])
    return s.done()


def sh_boxes():
    s = Spr(28, 34, 14, 30)
    s.box(6, 4, 8, SH["box"], SH["box_lo"], mix(SH["box_lo"], (0, 0, 0), 0.2))
    s.box(5, 3, 7, SH["box"], SH["box_lo"], mix(SH["box_lo"], (0, 0, 0), 0.2), z0=8)
    s.rect(10, 18, 15, 20, SH["blue"])
    return s.done()


def sh_lamp():
    s = Spr(16, 34, 8, 31)
    s.rect(7, 10, 8, 30, SH["steel"])
    s.poly([(3, 10), (12, 10), (10, 4), (5, 4)], hexc("fff3d0"), glow=True)
    s.lights.append((0, -22, 60, (1.0, 0.95, 0.85), 0.5))
    return s.done()


def sh_arrows(gx, gy):
    # painted one-way arrows down the route (floor_decor in game)
    for (ax, ay) in ((3.0, 7.0), (6.0, 7.0), (9.0, 7.0), (12.0, 7.0), (15.0, 7.0)):
        dx, dy = gx - ax, gy - ay
        if -0.45 < dx < 0.25 and abs(dy) < 0.12:
            return SH["arrow"]
        if 0.25 <= dx < 0.55 and abs(dy) < (0.55 - dx) * 0.9:
            return SH["arrow"] if dx < 0.5 else SH["arrow_lo"]
    return None


def biome_showroom():
    t = tiles_of(sh_floor, sh_pit, sh_face, noise_cap(SH["white"], SH["white"], SH["white_lo"]),
                 ("plain", "racks", "price", "kitchen"), sh_part, noise_cap(SH["birch_hi"], SH["birch_hi"], SH["birch"]))
    rows = [
        "###################",
        "#.......P.........#",
        "#.......P.........#",
        "#.......P...PPPP..#",
        "#.......P.........#",
        "#.................#",
        "#.................#",
        "#.................#",
        "#..PPPPP....PPPP..#",
        "#......P.......~~.#",
        "#......P.......~~.#",
        "###################",
    ]
    props = [((2, 2), sh_sofa()), ((5, 1), sh_shelf()), ((6, 3), sh_lamp()), ((11, 1), sh_boxes()),
             ((15, 1), sh_boxes()), ((16, 2), sh_shelf()), ((3, 10), sh_sofa()), ((1, 9), sh_lamp()),
             ((10, 10), sh_boxes()), ((13, 4), sh_lamp())]
    actors = [((8.6, 6.4), contestant(0, 0, True)), ((5.4, 6.0), fb.flatpack_golem(True)),
              ((12.0, 6.8), fb.rug_lurker()), ((10.2, 2.4), fb.display_moths(True)),
              ((7.0, 3.6), fb.meatball_jelly()), ((15.0, 5.6), fb.assembly_imp())]
    lights = [light(x, y, 110, (1.0, 1.0, 0.96), 0.25) for (x, y) in ((4, 4), (11, 4), (4, 9), (12, 9))]
    return base(dict(
        id="showroom", name="THE SHOWROOM", tiles=t, rows=rows, props=props, actors=actors,
        wall_var={(3, 0): 3, (4, 0): 3, (10, 0): 2, (14, 0): 1, (15, 0): 1, (16, 0): 1, (0, 4): 2, (0, 6): 1},
        ambient=(0.98, 0.98, 1.0), void=(14, 16, 22), decals=[sh_arrows], lights=lights,
        overlay=0.1, accent=(47, 111, 208), telegraph=(5.4, 6.0), actor_floor=0.8, particles="none",
        chyron=lambda f: cb.chyron_live(f, "Chad, Executive Producer",
                                        "FOUR GOLD? That chair cost me the dungeon! The furniture! Same thing!", (255, 90, 88)),
        system="The Showroom. Follow the arrows. The arrows do not lead out. They lead to the canteen.",
        title="THE SHOWROOM - FLOOR 4/5", sub="ENEMIES 26   STRIKE 3:25"))


# ==================================================================================================
# Garden props for The Grounds (Gravemark S2, floors 1-2; the set itself is in outdoor_sets.py).
# ==================================================================================================

HM = hx({"gravel": "5c5a54", "gravel_lo": "4a4843", "gravel_hi": "6e6b63", "slate": "4a5258", "slate_lo": "3a4046",
         "leaf": "6a4a26", "yew": "2c5a2c", "yew_hi": "3c7a3a", "yew_lo": "1c3c1e", "yew_dk": "122814",
         "water": "142430", "water_hi": "24404e", "lily": "3c6a34", "stone": "8a8a84", "stone_lo": "63635e",
         "stone_hi": "a8a8a0", "lantern": "ffb45e", "lantern_hi": "ffe0aa", "iron": "2a2a2e", "earth": "3a2a1a",
         "rose": "9a2a3a", "mist": "c8d4dc"})


def hm_headstone():
    s = Spr(28, 34, 14, 30)
    s.box(6, 6, 1, HM["earth"], mix(HM["earth"], (0, 0, 0), 0.3), mix(HM["earth"], (0, 0, 0), 0.4), ox=0, oy=4)
    s.box(5, 1.5, 14, HM["stone_hi"], HM["stone"], HM["stone_lo"], oy=-4)
    s.rect(11, 12, 16, 13, HM["stone_lo"])
    s.rect(13, 10, 14, 16, HM["stone_lo"])
    return s.done()


def hm_lamp():
    s = Spr(16, 36, 8, 33)
    s.rect(7, 12, 8, 32, HM["iron"])
    s.rect(4, 4, 11, 11, HM["iron"])
    s.rect(5, 5, 10, 10, HM["lantern"], glow=True)
    s.rect(6, 6, 9, 8, HM["lantern_hi"], glow=True)
    s.lights.append((0, -26, 70, WARM, 0.85))
    return s.done()


def hm_fountain():
    s = Spr(40, 36, 20, 30)
    s.box(10, 10, 4, HM["stone"], HM["stone_lo"], mix(HM["stone_lo"], (0, 0, 0), 0.2))
    s.box(7, 7, 1, HM["water"], HM["water"], HM["water"], z0=3)
    s.box(2, 2, 12, HM["stone_hi"], HM["stone"], HM["stone_lo"])
    return s.done()


def hm_topiary():
    s = Spr(20, 32, 10, 29)
    s.rect(9, 22, 10, 28, HM["earth"])
    s.ell(3, 6, 16, 22, HM["yew"])
    s.ell(5, 8, 11, 14, HM["yew_hi"])
    return s.done()


# ==================================================================================================
# The Kitchens (Gravemark S2, floors 5-6): checker tile, copper, the cold range, dishwater pits.
# ==================================================================================================

KI = hx({"tile_w": "c8c2b0", "tile_b": "4a443c", "grout": "6a6254", "grime": "8a7a5a", "brick": "b8ac94",
         "brick_lo": "94886e", "mortar": "6e6456", "dado": "e2dccb", "dado_lo": "b0a890", "copper": "c06a32",
         "copper_hi": "e8945a", "copper_lo": "7a4020", "iron": "2a2826", "iron_hi": "4a4642", "water": "4a4a30",
         "water_hi": "7a7a4c", "scum": "8a8a56", "wood": "7a5432", "wood_lo": "5a3c22", "stone": "8e8a80",
         "stone_lo": "666258", "tallow": "ffd36b", "gravy": "6a3a1a"})


def ki_floor(v):
    def fn(x, y, u, w):
        if (u * 2) % 1 < 0.05 or (w * 2) % 1 < 0.05:
            return KI["grout"]
        c = KI["tile_w"] if (int(u * 2) + int(w * 2)) % 2 else KI["tile_b"]
        if v == 1 and abs(u - w * 0.7 - 0.15) < 0.025:
            c = KI["grout"]
        if v == 2 and ((u - 0.55) ** 2 + (w - 0.45) ** 2) < 0.06:
            c = mix(c, KI["water"], 0.7)
        if h32(x, y, 61) % 29 == 0:
            c = KI["grime"]
        return c
    return diamond(fn)


def ki_pit():
    def fn(x, y, u, w):
        c = KI["water"]
        if abs(math.sin(u * 8 - w * 5)) < 0.1:
            c = KI["water_hi"]
        if h32(x, y, 3) % 23 == 0:
            c = KI["scum"]
        return c
    return diamond(fn)


def ki_face(variant, height):
    def face(u, vy, left):
        row = int(vy) // 3
        if (vy % 3) < 0.6 or ((u + (row % 2) * 3) % 6) < 0.6:
            c = KI["mortar"]
        else:
            c = KI["brick"] if h32(int(u) // 6, row, 11) % 4 else KI["brick_lo"]
        if vy > height - 6 and height > 10:
            c = KI["dado"] if int(u) % 4 else KI["dado_lo"]
        if vy > height - 2:
            return KI["dado_lo"] if height > 10 else KI["mortar"]
        if height <= 10:
            return KI["dado"] if vy < height - 2 else c
        if variant == "pans" and 5 <= vy < 13:
            if vy < 6:
                return KI["iron"]
            for px, r in ((3, 2.5), (8, 2), (12, 2.5)):
                if (u - px) ** 2 + (vy - 9) ** 2 < r * r:
                    return KI["copper_hi"] if u < px else KI["copper"]
        if variant == "range" and 2 <= u <= 13 and 9 <= vy < height - 2:
            c = KI["iron"] if int(vy) % 4 else KI["iron_hi"]
            if 4 <= u <= 6 and 12 <= vy < 15:
                c = mix(KI["iron"], KI["copper_lo"], 0.6)
        if variant == "hatch" and 4 <= u <= 11 and 6 <= vy < 15:
            c = KI["wood"] if u not in (4, 11) and vy >= 7 else KI["wood_lo"]
        return c
    return face


def ki_sink():
    s = Spr(40, 30, 20, 26)
    s.box(11, 7, 7, KI["stone"], KI["stone_lo"], mix(KI["stone_lo"], (0, 0, 0), 0.2))
    s.box(9, 5, 1, KI["water"], KI["water"], KI["water"], z0=6)
    s.rect(18, 9, 21, 11, KI["gravy"])
    return s.done()


def ki_block():
    s = Spr(32, 30, 16, 26)
    s.box(8, 5, 9, KI["wood"], KI["wood_lo"], mix(KI["wood_lo"], (0, 0, 0), 0.2))
    s.rect(13, 10, 18, 11, KI["iron_hi"])
    return s.done()


def ki_pot():
    s = Spr(16, 18, 8, 15)
    s.ell(2, 4, 13, 15, KI["copper"])
    s.ell(3, 5, 8, 10, KI["copper_hi"])
    s.rect(2, 3, 13, 5, KI["copper_lo"])
    return s.done()


def ki_candle():
    s = Spr(10, 20, 5, 17)
    s.rect(3, 9, 6, 16, hexc("e8dcb8"))
    s.flame(4, 9, cb.FLAME, 3)
    s.lights.append((0, -10, 55, WARM, 0.8))
    return s.done()


def biome_kitchens():
    t = tiles_of(ki_floor, ki_pit, ki_face, noise_cap(KI["mortar"], KI["brick"], KI["brick_lo"]),
                 ("plain", "pans", "range", "hatch"))
    rows = [
        "################",
        "#..............#",
        "#..............#",
        "#...........~~~#",
        "#..##......~~~~#",
        "#..##......~~~~#",
        "#...........~~.#",
        "#..............######",
        "#...................#",
        "#..............######",
        "################",
    ]
    props = [((6, 2), ki_block()), ((9, 2), ki_block()), ((13, 8), ki_sink()), ((2, 1), ki_candle()),
             ((10, 1), ki_candle()), ((1, 8), ki_candle()), ((7, 7), ki_pot()), ((5, 2), ki_pot())]
    actors = [((7.6, 5.0), contestant(1, 2)), ((10.2, 6.6), fb.giant_cockroach(True)), ((4.6, 7.0), fb.sink_lamprey()),
              ((8.4, 3.2), ce.pan_poltergeist()), ((12.6, 4.0), fb.range_salamander(True)), ((17.0, 8.0), fb.ogre_cook())]
    lights = [light(13, 4.6, 60, (0.55, 0.6, 0.35), 0.35)]
    return base(dict(
        id="kitchens", name="THE KITCHENS", tiles=t, rows=rows, props=props, actors=actors,
        wall_var={(3, 0): 1, (4, 0): 1, (8, 0): 2, (12, 0): 3, (0, 3): 1, (0, 6): 2},
        ambient=(0.30, 0.27, 0.24), void=(5, 4, 3), lights=lights, particles="dust", overlay=0.5, vignette=0.6,
        letterbox=True, accent=(158, 140, 255), telegraph=(10.2, 6.6),
        player_light=(0, 0, 75, (0.6, 0.55, 0.5), 0.45), actor_floor=0.55,
        chyron=lambda f: cb.chyron_gothic(f, "Auteur Viktor Gravemark", "It isn't the gravy boat. It's the gravy."),
        system="The Kitchens. Dishwater from 1806, ankle-deep. Something in the great sink is breathing.",
        title="THE KITCHENS - FLOOR 5/6", sub="ENEMIES 24   STRIKE 5:58"))


# ==================================================================================================
# The Archive (Bureau S1, floors 1-3): filing-cabinet walls, card index, paper drifts, green lamps.
# ==================================================================================================

AR = hx({"oak": "6a4a2e", "oak_lo": "573c24", "oak_hi": "7e5a3a", "runner": "2e5a40", "runner_lo": "234832",
         "cab": "5e6e62", "cab_hi": "76887a", "cab_lo": "46544a", "brass": "c9a24a", "card": "a88a5a",
         "card_lo": "86683e", "ledger": "3f6a52", "ledger2": "7a2a2a", "ledger3": "2a3e6a", "paper": "e8e2cc",
         "paper_lo": "c8c0a4", "ink": "1c1c2a", "lamp": "3a8a5a", "lamp_hi": "9ae8b0", "desk": "5a3a22"})


def ar_floor(v):
    def fn(x, y, u, w):
        k = int(u * 6)
        c = AR["oak"] if k % 2 else AR["oak_lo"]
        if (u * 6) % 1 < 0.08:
            c = AR["oak_lo"]
        if 0.35 < w < 0.65:
            c = AR["runner"] if 0.38 < w < 0.62 else AR["runner_lo"]
        if v == 1 and h32(x, y, 71) % 9 == 0:
            c = AR["paper"]
        if v == 2 and ((u - 0.7) ** 2 + (w - 0.2) ** 2) < 0.01:
            c = AR["ink"]
        return c
    return diamond(fn)


def ar_pit():
    def fn(x, y, u, w):
        n = h32(x, y, 77) % 5
        c = AR["paper"] if n > 1 else AR["paper_lo"]
        if (u * 5 + w * 2) % 1 < 0.08:
            c = AR["paper_lo"]
        return c
    return diamond(fn)


def ar_face(variant, height):
    def face(u, vy, left):
        if vy < 1:
            return AR["cab_hi"]
        if height <= 10:
            return AR["oak"] if vy < height - 2 else AR["oak_lo"]
        if vy >= height - 2:
            return AR["oak_lo"]
        if variant == "index":
            c = AR["card"] if (int(u) % 4 and int(vy) % 3) else AR["card_lo"]
            if int(u) % 4 == 2 and int(vy) % 3 == 1:
                c = AR["brass"]
            return c
        if variant == "ledgers":
            if int(vy) % 7 == 0:
                return AR["oak_lo"]
            return (AR["ledger"], AR["ledger2"], AR["ledger3"], AR["paper_lo"])[h32(int(u) // 2, int(vy) // 7, 5) % 4]
        c = AR["cab"] if int(vy) % 6 else AR["cab_lo"]
        if int(vy) % 6 == 3 and 6 <= u <= 9:
            c = AR["brass"]
        if variant == "lamp" and 5 <= u <= 10 and 3 <= vy < 7:
            c = AR["lamp_hi"] if vy >= 6 else AR["lamp"]
        return c
    return face


def ar_inner(u, vy, left):
    if vy < 1:
        return AR["cab_hi"]
    if vy >= PART_H - 2:
        return AR["oak_lo"]
    c = AR["cab"] if int(vy) % 5 else AR["cab_lo"]
    if int(vy) % 5 == 2 and 6 <= u <= 9:
        c = AR["brass"]
    return c


def ar_desk():
    s = Spr(32, 34, 16, 28)
    s.box(8, 5, 8, AR["desk"], mix(AR["desk"], (0, 0, 0), 0.2), mix(AR["desk"], (0, 0, 0), 0.35))
    s.rect(11, 9, 12, 16, AR["brass"])
    s.poly([(7, 9), (16, 9), (14, 5), (9, 5)], AR["lamp"])
    s.rect(9, 9, 14, 10, AR["lamp_hi"], glow=True)
    s.rect(18, 16, 24, 18, AR["paper"])
    s.lights.append((-4, -14, 70, (0.65, 1.0, 0.75), 0.75))
    return s.done()


def ar_ledgers():
    s = Spr(20, 24, 10, 21)
    for i, c in enumerate((AR["ledger"], AR["ledger2"], AR["ledger3"], AR["ledger"])):
        s.rect(4 + (i % 2), 19 - i * 3, 15 + (i % 2), 21 - i * 3, c)
    return s.done()


def ar_ladder():
    s = Spr(16, 40, 8, 37)
    s.rect(4, 6, 5, 36, AR["oak_hi"])
    s.rect(11, 6, 12, 36, AR["oak_hi"])
    for y in range(9, 36, 5):
        s.rect(5, y, 10, y, AR["oak_lo"])
    return s.done()


def biome_archive():
    t = tiles_of(ar_floor, ar_pit, ar_face, noise_cap(AR["cab_hi"], AR["cab_hi"], AR["cab"]),
                 ("plain", "index", "ledgers", "lamp"), ar_inner, noise_cap(AR["cab_hi"], AR["cab_hi"], AR["cab"]))
    rows = [
        "##################",
        "#................#",
        "#..PPPP..PPPP....#",
        "#...........~~...#",
        "#..PPPP..PPPP~~..#",
        "#................#",
        "#..PPPP..PPPP....#",
        "#................#",
        "##################",
    ]
    props = [((15, 6), ar_desk()), ((15, 2), ar_ledgers()), ((7, 1), ar_ladder()), ((1, 7), ar_ledgers()),
             ((2, 1), ar_desk())]
    actors = [((8.0, 5.0), contestant(0, 0)), ((10.6, 5.2), fb.paper_golem(True)), ((5.0, 3.2), fb.silverfish_swarm()),
              ((11.6, 7.2), fb.inkblot_ooze()), ((6.6, 7.0), fb.bookend_gargoyle()), ((14.6, 4.2), fb.red_tape_mummy())]
    lights = [light(x, y, 90, (0.95, 0.92, 0.75), 0.22) for (x, y) in ((5, 3), (11, 5), (5, 7))]
    return base(dict(
        id="archive", name="THE ARCHIVE", tiles=t, rows=rows, props=props, actors=actors,
        wall_var={(3, 0): 1, (4, 0): 1, (9, 0): 2, (10, 0): 2, (14, 0): 3, (0, 3): 3, (0, 5): 1},
        ambient=(0.55, 0.52, 0.44), void=(8, 8, 6), lights=lights, particles="dust", overlay=0.25,
        accent=(95, 208, 138), telegraph=(10.6, 5.2), actor_floor=0.7,
        chyron=lambda f: chyron_record(f, "Asst. Commissioner Prudence Vellum",
                                       "Acting Inspector: you are deputised, insured and liable. Please initial here."),
        system="The Archive. Inspector Bligh is not missing. He is late. A lateness report has been filed.",
        title="THE ARCHIVE - FLOOR 1/5", sub="FORM 7B: 0/3   STRIKE 4:50"))


# ==================================================================================================
# The Condemned Wing (Bureau S1, floors 4-5): begun 1712, never signed off. Scaffolds, tape, open footings.
# ==================================================================================================

CW = hx({"conc": "8a8678", "conc_lo": "726e62", "ply": "c09a62", "ply_lo": "9a7a48", "chalk": "e8e4d8",
         "plaster": "cfc6b0", "plaster_lo": "aea48c", "lath": "8a6a42", "stud": "a8844e", "tape": "e8c62a",
         "tape_dk": "1c1c20", "brick": "9a5a3e", "brick_lo": "7a4430", "void": "121214", "rebar": "7a4a2e",
         "steel": "8a929e", "steel_lo": "5a626e", "lamp": "f4f6ff", "cable": "2a2a2e", "red": "d9493e"})


def cw_floor(v):
    def fn(x, y, u, w):
        if v == 0:
            c = CW["ply"] if (u * 2) % 1 > 0.04 else CW["ply_lo"]
            if h32(x, y, 81) % 19 == 0:
                c = CW["ply_lo"]
            return c
        c = CW["conc"] if h32(x, y, 83) % 6 else CW["conc_lo"]
        if v == 1 and (abs(u - 0.5) < 0.02 or abs(w - 0.3) < 0.02):
            c = CW["chalk"]
        if v == 2 and 0.42 < u < 0.58:
            c = CW["tape"] if int(w * 8) % 2 else CW["tape_dk"]
        return c
    return diamond(fn)


def cw_pit():
    def fn(x, y, u, w):
        c = CW["void"]
        if (u * 5) % 1 < 0.06 or (w * 5) % 1 < 0.06:
            c = CW["rebar"]
        return c
    return diamond(fn)


def cw_face(variant, height):
    def face(u, vy, left):
        if vy < 1:
            return CW["plaster"]
        c = CW["plaster"] if h32(int(u), int(vy), 13) % 7 else CW["plaster_lo"]
        if vy >= height - 2:
            return CW["conc_lo"]
        if height <= 10:
            return CW["conc"]
        if variant == "lath" and 3 <= u <= 12 and 4 <= vy < height - 3:
            c = CW["lath"] if int(vy) % 2 else CW["void"]
            if int(u) in (3, 8, 12):
                c = CW["stud"]
        if variant == "brick" and vy > 9:
            row = int(vy) // 3
            c = CW["brick"] if ((u + (row % 2) * 3) % 6) > 0.8 and vy % 3 > 0.7 else CW["brick_lo"]
        if variant == "tape" and (abs((u - vy * 0.6) % 14 - 7) < 1.2 or abs((u + vy * 0.6) % 14 - 7) < 1.2) and 4 < vy < 18:
            c = CW["tape"]
        return c
    return face


def cw_inner(u, vy, left):
    if vy < 1:
        return CW["stud"]
    if int(u) % 5 == 0:
        return CW["stud"]
    if vy >= PART_H - 2:
        return CW["conc_lo"]
    return CW["void"] if int(vy) % 4 else CW["lath"]


def cw_scaffold():
    s = Spr(32, 48, 16, 44)
    for x in (6, 25):
        s.rect(x, 6, x + 1, 43, CW["steel"])
    for y in (6, 20, 34):
        s.rect(6, y, 26, y + 1, CW["steel_lo"])
        s.rect(6, y - 2, 26, y - 1, CW["ply"])
    s.line([(7, 20), (25, 34)], CW["steel_lo"])
    return s.done()


def cw_worklamp():
    s = Spr(18, 34, 9, 31)
    s.line([(9, 30), (4, 31)], CW["tape"])
    s.line([(9, 30), (14, 31)], CW["tape"])
    s.rect(8, 10, 9, 30, CW["tape"])
    s.rect(4, 4, 13, 10, CW["tape_dk"])
    s.rect(5, 5, 12, 9, CW["lamp"], glow=True)
    s.lights.append((0, -24, 90, (0.95, 0.97, 1.0), 0.8))
    return s.done()


def cw_drum():
    s = Spr(20, 20, 10, 17)
    s.ell(2, 4, 17, 17, CW["ply_lo"])
    s.ell(5, 7, 14, 14, CW["cable"])
    s.ell(8, 9, 11, 12, CW["ply"])
    return s.done()


def cw_sign():
    s = Spr(24, 30, 12, 27)
    s.rect(4, 8, 19, 18, CW["plaster"])
    s.rect(4, 8, 19, 9, CW["red"])
    s.rect(6, 12, 17, 13, CW["tape_dk"])
    s.rect(6, 15, 13, 16, CW["tape_dk"])
    s.rect(6, 19, 7, 27, CW["stud"])
    s.rect(16, 19, 17, 27, CW["stud"])
    return s.done()


def cw_tape(gx, gy):
    if abs(gy - 2.5) < 0.05 and 2.0 < gx < 9.0:
        return CW["tape"] if int(gx * 6) % 2 else CW["tape_dk"]
    return None


def biome_condemned_wing():
    t = tiles_of(cw_floor, cw_pit, cw_face, noise_cap(CW["plaster"], CW["plaster"], CW["plaster_lo"]),
                 ("plain", "lath", "brick", "tape"), cw_inner, noise_cap(CW["stud"], CW["stud"], CW["lath"]))
    rows = [
        "###################",
        "#........P........#",
        "#........P........#",
        "#..~~~...P...~~~..#",
        "#..~~~.......~~~..#",
        "#.................#",
        "#..PPPP...........#",
        "#.........PPP.....#",
        "#.................#",
        "###################",
    ]
    props = [((1, 1), cw_scaffold()), ((12, 1), cw_scaffold()), ((7, 5), cw_worklamp()), ((15, 7), cw_worklamp()),
             ((6, 1), cw_drum()), ((2, 7), cw_sign()), ((16, 1), cw_drum())]
    actors = [((9.0, 5.6), contestant(0, 0, True)), ((11.6, 5.2), ce.wet_floor_sign(True)),
              ((5.0, 5.0), fb.cement_golem()), ((12.6, 8.0), fb.live_wire_serpent()), ((7.4, 3.0), fb.dust_devil(True)),
              ((4.0, 8.2), ce.foreman_1712())]
    return base(dict(
        id="condemned_wing", name="THE CONDEMNED WING", tiles=t, rows=rows, props=props, actors=actors,
        wall_var={(3, 0): 1, (4, 0): 1, (11, 0): 2, (12, 0): 2, (15, 0): 3, (0, 4): 3, (0, 6): 1},
        ambient=(0.38, 0.38, 0.42), void=(6, 6, 8), decals=[cw_tape], particles="dust", overlay=0.3, vignette=0.3,
        accent=(95, 208, 138), telegraph=(11.6, 5.2), actor_floor=0.65,
        chyron=lambda f: chyron_record(f, "Asst. Commissioner Prudence Vellum",
                                       "Begun 1712. Never signed off. On no map. For the record: I have goosebumps."),
        system="The Condemned Wing does not appear on any map. The maps are correct. It is pending.",
        title="THE CONDEMNED WING - FLOOR 4/5", sub="FORM 7B: 1/3   STRIKE 4:20"))


NEW_SETS = [biome_loading_docks, biome_showroom, biome_kitchens, biome_archive, biome_condemned_wing]
