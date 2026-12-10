#!/usr/bin/env python3
"""Concept mockups for the Season 2 content run (docs/CONCEPTS.md): The Loading Docks (Velocorp S2),
with painters for the later sets (The Archive: the Bureau of Spectacle S1) as they are built.

Same geometry and helpers as concept_biomes.py (32x16 iso tiles, 24 px walls, 6 px front edges, 1 px
outlines), so the tile painters lift into biome_art.py when a biome is made for real.

    py art\\concept_season2.py        # writes docs/art/season2/*.png
"""
from __future__ import annotations

import math
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_slice as ms  # noqa: E402
from make_slice import LOW_H, TH, TW, WALL_H, blank, h32, hexc, mix, in_diamond  # noqa: E402
import concept_biomes as cb  # noqa: E402

OUT = os.path.join(ms.ROOT, "docs", "art", "season2")
A = cb.A
font = cb.font
hx = cb.hx
uv = cb.uv
diamond = cb.diamond
block = cb.block
noise_cap = cb.noise_cap
iso = cb.iso
sheet_frame = cb.sheet_frame
actor_spr = cb.actor_spr
impact = cb.impact

try:
    import concept_season2_enemies as _cse
except Exception:
    _cse = None


# ==================================================================================================
# The Loading Docks (Velocorp Season 2, layout open_plan): concrete, safety yellow, crate brown,
# sodium lamp light. The dungeon's freight level.
# ==================================================================================================

LD = hx({
    "concrete": "5a5d63", "concrete_hi": "6c7078", "concrete_lo": "4a4d53", "seam": "3a3d42",
    "stain": "43464c", "oil": "2e3138", "yellow": "e8b52a", "yellow_dk": "a87f16", "hazard": "1c1c20",
    "crate": "9a7448", "crate_hi": "b58d5c", "crate_lo": "7a5a36", "strap": "4a4e56", "label": "e8e0cc",
    "pallet": "8a6a42", "pallet_lo": "6a5030", "metal": "565b64", "metal_hi": "767c88", "metal_lo": "3e424a",
    "shrink": "b8ccd8", "shrink_hi": "d8e8f0", "wrap_lo": "8aa4b4", "void": "0a0d12", "belt": "2c3038",
    "belt_hi": "3c424c", "roller": "6a707c", "sodium": "ffb45e", "sodium_lo": "c07830",
    "clip": "d8d2c0", "green": "3f9a5c", "red": "d9493e", "blue": "3b6fd1", "white": "f2f2ee",
})


def ld_floor(variant):
    def fn(x, y, u, v):
        if u < 0.04 or v < 0.04:
            return LD["seam"]
        c = LD["concrete"] if int((u * 7 + v * 5)) % 2 else mix(LD["concrete"], LD["concrete_lo"], 0.5)
        n = h32(x, y, 11 + variant) % 23
        if n == 0:
            c = LD["concrete_hi"]
        elif n == 1:
            c = LD["stain"]
        if variant == 1:
            # painted safety-yellow aisle line down one edge
            if v < 0.12 or v > 0.88:
                c = LD["yellow"] if int(u * 9) % 7 else LD["yellow_dk"]
        if variant == 2:
            d = ((u - 0.5) ** 2 + (v - 0.5) ** 2) ** 0.5
            if d < 0.2:
                c = LD["oil"] if d > 0.16 else mix(c, LD["oil"], 0.6)
        return c
    return diamond(fn)


def ld_pit():
    def fn(x, y, u, v):
        c = LD["void"]
        k = v * 4 + 0.1 * math.sin(u * 11 + v * 2)
        if abs(k - round(k)) < 0.08:
            c = LD["belt"] if h32(x, y, 3) % 3 == 0 else LD["belt_hi"]
        if h32(x, y, 13) % 41 == 0:
            c = LD["sodium"]
        return c
    return diamond(fn)


def ld_face(variant, height):
    def face(u, vy, left):
        c = LD["concrete"] if h32(int(u), int(vy), 7) % 9 else LD["concrete_lo"]
        if vy < 1:
            c = LD["concrete_hi"]
        if vy > height - 3.5:
            c = LD["seam"] if vy > height - 3 else LD["stain"]
        if height <= 10:
            return c
        # hazard chevron band near the base
        if 2 <= vy < 5 and (int(u + vy) % 6) < 3:
            return LD["yellow"] if vy < 4 else LD["yellow_dk"]
        if variant == "cargo" and 3 <= u <= 12 and 6 <= vy < 15:
            c = LD["crate"] if h32(int(u), int(vy), 5) % 5 else LD["crate_lo"]
            if u in (3, 12) or vy < 7 or vy >= 14:
                c = LD["crate_lo"]
            if 9 <= vy < 11 and 5 <= u <= 10:
                c = LD["label"]
        elif variant == "shutter" and 2 <= u <= 13 and 5 <= vy < height - 3:
            c = LD["metal"] if int(vy) % 2 else LD["metal_lo"]
            if vy == 5 or vy == height - 4:
                c = LD["metal_hi"]
        elif variant == "pipe" and (u == 4 or u == 5) and vy < height - 3:
            c = LD["metal_hi"] if u == 4 else LD["metal_lo"]
        return c
    return face


def loading_docks_tiles():
    """Same shape as concept_biomes' per-biome tile dicts: floor variants, pit, wall faces."""
    walls = [block(WALL_H, noise_cap(LD["seam"], LD["concrete_hi"], LD["concrete_lo"]), ld_face(v, WALL_H))
             for v in ("plain", "cargo", "shutter", "pipe")]
    return {
        "floor": [ld_floor(0), ld_floor(1), ld_floor(2)],
        "pit": ld_pit(),
        "wall": walls,
        "low": block(LOW_H, noise_cap(LD["seam"], LD["concrete_hi"], LD["concrete_lo"]), ld_face("plain", LOW_H)),
    }


def ld_crate():
    img = blank(24, 28)
    d = ImageDraw.Draw(img)
    d.rectangle((4, 8, 19, 24), fill=LD["crate"])
    d.rectangle((4, 8, 19, 10), fill=LD["crate_hi"])
    d.rectangle((4, 8, 5, 24), fill=LD["crate_hi"])
    d.rectangle((18, 8, 19, 24), fill=LD["crate_lo"])
    d.rectangle((4, 22, 19, 24), fill=LD["crate_lo"])
    d.rectangle((9, 13, 14, 17), fill=LD["label"])
    d.rectangle((4, 15, 19, 16), fill=LD["strap"])
    return _wrap(ms.outline(img))


def ld_pallet():
    img = blank(24, 20)
    d = ImageDraw.Draw(img)
    for y in (12, 16):
        d.rectangle((3, y, 20, y + 2), fill=LD["pallet"] if y == 12 else LD["pallet_lo"])
    for x in (4, 10, 16):
        d.rectangle((x, 18, x + 2, 20), fill=LD["pallet_lo"])
    return _wrap(ms.outline(img))


def ld_lamp():
    img = blank(16, 32)
    d = ImageDraw.Draw(img)
    d.rectangle((7, 8, 8, 30), fill=(90, 94, 100))
    d.rectangle((5, 4, 10, 8), fill=LD["sodium"])
    d.rectangle((6, 5, 9, 7), fill=(255, 224, 170))
    d.rectangle((4, 3, 11, 4), fill=(60, 62, 68))
    return _wrap(ms.outline(img))


def pallet_pusher(windup=False):
    return cb.middle_manager(windup) if False else _rig_enemy("pallet_pusher", windup)


def shrink_wrap_spectre(windup=False):
    return _rig_enemy("shrink_wrap_spectre", windup)


def logistics_coordinator(windup=False):
    return _rig_enemy("logistics_coordinator", windup)


def compliance_officer(windup=False):
    return _rig_enemy("compliance_officer", windup)


def cable_crawler(windup=False):
    return _rig_enemy("cable_crawler", windup)


def rack_mount_revenant(windup=False):
    return _rig_enemy("rack_mount_revenant", windup)


def load_balancer(windup=False):
    return _rig_enemy("load_balancer", windup)


def focus_group(windup=False):
    return _rig_enemy("focus_group", windup)


def filing_clerk(windup=False):
    return _rig_enemy("filing_clerk", windup)


def notary(windup=False):
    return _rig_enemy("notary", windup)


def brand_safety_officer(windup=False):
    return _rig_enemy("brand_safety_officer", windup)


def _spr(spr):
    """board() wants Spr-like objects (.img)."""
    return spr if hasattr(spr, "img") else _wrap(spr)


class _S:
    """A Spr-like view of a plain image: render_world wants .img/.em/.ax/.ay/.lights."""
    def __init__(self, img):
        self.img = img
        self.em = None
        self.ax, self.ay = 16, 29
        self.lights = []

    def __getattr__(self, name):
        return getattr(self.img, name)


def _wrap(img):
    return img if hasattr(img, "img") else _S(img)


def _rig_enemy(name, windup):
    """Concept costumes live in session_work/gen_concepts.py for now; until they are promoted into
    enemy_art.py the board falls back to the contestant sheet."""
    if _cse is not None and name in _cse.ENEMY_CONCEPTS:
        return _cse.ENEMY_CONCEPTS[name](windup)
    return sheet_frame("contestant", 0, 0)


def biome_loading_docks():
    tiles = loading_docks_tiles()
    rows = [
        "################",
        "#..............#",
        "#.CC....CC.....#",
        "#.CC....CC..PP.#",
        "#..............#",
        "#..............#",
        "#....PP........#",
        "#..............#",
        "#.CC....CC.....#",
        "#..............#",
        "################",
    ]
    props = [((3, 3), ld_crate()), ((8, 3), ld_crate()), ((3, 8), ld_crate()), ((8, 8), ld_crate()),
             ((5, 6), ld_pallet()), ((5, 7), ld_pallet()), ((1, 1), ld_lamp()), ((14, 9), ld_lamp())]
    actors = [((10.5, 5.4), actor_spr(sheet_frame("contestant", 0, 0), flip=True)),
              ((6.2, 5.0), _wrap(_rig_enemy("pallet_golem", False))), ((11.2, 8.4), _wrap(_rig_enemy("crate_mimic", True)))]
    lights = [iso(cx, cy, 0, 0) + (95, (1.0, 0.72, 0.4), 0.2) for (cx, cy) in ((4, 4.5), (9, 4.5), (4, 8.5), (9, 8.5), (13, 6))]
    return dict(
        id="loading_docks", name="THE LOADING DOCKS", org="Velocorp Productions (Season 2 concept)",
        tiles=tiles, rows=rows, props=props, actors=actors, wall_var={(5, 0): 1, (10, 0): 2, (0, 5): 3},
        ambient=(0.62, 0.58, 0.55), void=(6, 8, 12), decals=[], lights=lights,
        rel_lights=True, pit_glow=((12.5, 3.5), 60, (1.0, 0.7, 0.35), 0.6),
        particles="dust", overlay=0.16, letterbox=False, vignette=0.0, accent=(255, 180, 94),
        telegraph=(11.2, 8.4), player_light=None, actor_floor=0.75,
        chyron=lambda f: cb.chyron_webcast(f, "Chad, Executive Producer",
                                           "Synergy audit day! Consolidate those roles, people!", "07/212"),
        system="The Loading Docks, freight level. Everything arrives here eventually. So do you.",
        title="THE LOADING DOCKS - FLOOR 1/5", sub="ENEMIES 28   STRIKE 3:55",
        ramps=[("Concrete (walls)", ["3a3d42", "4a4d53", "5a5d63", "6c7078", "8a8e96", "b0b4bc"]),
               ("Safety yellow (aisles, hazard)", ["6a4f10", "a87f16", "e8b52a", "ffd34d", "fff3b0", "ffffff"]),
               ("Crate brown + sodium", ["43301c", "7a5a36", "9a7448", "b58d5c", "ffb45e", "ffe0aa"])],
        dials=[("Ambient", "sodium lamp warmth (0.62, 0.58, 0.55): industrial, not office"),
               ("Light", "hard pools under sodium lamps; hazard chevrons glow faintly"),
               ("Overlay", "0.16, clean freight-stream look"),
               ("Chyron", "the office slide-deck third, yellow rule"),
               ("Impacts", "splinters and shrink-wrap burst"),
               ("Particles", "dust in the lamp cones")],
        notes=["Floor: poured concrete with expansion seams; variant B carries the painted safety-yellow aisle line; C an oil stain.",
               "Walls: concrete with a hazard chevron base band; variants cargo-stacked, roller shutter, pipe chase.",
               "Pit: the conveyor void, belts and rollers, sodium glints.",
               "Props: crates (labelled), pallets, sodium lamps.",
               "Cast (set-native): Crate Mimic (pounce), Pallet Golem (slam), Kobold Dockhands (double), Rack Spider (web puddle), Hobgoblin Foreman (cleave leader)."],
        prop_list=[("Crate", ld_crate()), ("Pallet", ld_pallet()), ("Sodium lamp", ld_lamp())],
        cast=[("Crate Mimic", _wrap(_rig_enemy("crate_mimic", False))), ("wind-up", _wrap(_rig_enemy("crate_mimic", True))),
              ("Pallet Golem", _wrap(_rig_enemy("pallet_golem", False))), ("Rack Spider", _wrap(_rig_enemy("rack_spider", False))),
              ("Hobgoblin Foreman", _wrap(_rig_enemy("hobgoblin_foreman", False)))],
        impact=impact(hexc("ffd34d"), hexc("fff3b0"), [("splinter", hexc("9a7448")), ("wrap", hexc("b8ccd8"))]),
        tile_names=["Concrete A", "Concrete B (aisle)", "Oil stain", "Conveyor pit", "Wall", "Cargo", "Shutter", "Pipe", "Front edge"],
        blurb="The dungeon's freight level. Everything arrives here eventually. So do you.",
    )


def main():
    os.makedirs(OUT, exist_ok=True)
    mocks = []
    for make in (biome_loading_docks,):
        b = make()
        m = mockup(b)
        m.save(os.path.join(OUT, b["id"] + "_mockup.png"), optimize=True)
        mocks.append((b, m))
        board(b, m).save(os.path.join(OUT, b["id"] + "_board.png"), optimize=True)
        print("wrote", b["id"])
    print("done")


if __name__ == "__main__":
    main()