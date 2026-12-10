#!/usr/bin/env python3
"""Illustrated concept visuals for every show-runner and season (docs/CONCEPTS.md, the story JSON):
painted set mockups, enemy rosters, one storyboard per season (cast portraits + a panel per chapter),
an overview contact sheet, and the poster / arc boards from season_content_boards.py.

    py art\\season_content_visuals.py        # writes docs/art/20261209_seasoncontent/

Concept art only: Season 1 enemies and bosses come from the in-game sprite sheets, everything else is
painted on the concept rig (concept_season2_enemies.py) and the set painters in season_sets.py.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

from PIL import Image, ImageDraw

import concept_biomes as cb
import concept_season2_enemies as ce
import season_content_boards as scb
import season_sets as ss
import outdoor_sets as os_
from make_slice import hexc, mix

ROOT = cb.ms.ROOT
OUT = scb.OUT
SETS_OUT = os.path.join(OUT, "sets")
font, wrap = scb.font, scb.wrap
Spr, disc = cb.Spr, cb.disc
BG = (14, 15, 21)
INK = (236, 236, 240)
DIM = (165, 168, 182)
FAINT = (52, 55, 68)
ACCENT = {"velocorp": hexc("ff5a58"), "gravemark": hexc("9e8cff"), "bureau": hexc("5fd08a"),
          "campaign": hexc("ffb347")}


# --- Sets -------------------------------------------------------------------------------------------

SET_BUILDERS = {
    "sewers": cb.biome_sewers, "cubicle_farm": cb.biome_cubicle, "hollowmere_manor": cb.biome_manor,
    "ossuary_set": cb.biome_ossuary,
    "loading_docks": ss.biome_loading_docks, "showroom": ss.biome_showroom,
    "kitchens": ss.biome_kitchens, "archive": ss.biome_archive, "condemned_wing": ss.biome_condemned_wing,
    **os_.OUTDOOR_SETS,
}
SET_NAMES = {
    "sewers": "The Sewers", "cubicle_farm": "The Cubicle Farm", "hollowmere_manor": "Hollowmere Manor",
    "ossuary_set": "The Ossuary", "loading_docks": "The Loading Docks", "showroom": "The Showroom",
    "grounds": "The Grounds", "kitchens": "The Kitchens", "archive": "The Archive",
    "condemned_wing": "The Condemned Wing", "wychwood": "Wychwood", "lowfield": "Lowfield",
    "ashgate": "Ashgate Streets",
}
_WORLD, _MOCK = {}, {}


def world(set_id) -> Image.Image:
    """The set rendered without HUD or chyron (640x360), for storyboard thumbnails."""
    if set_id in _WORLD:
        return _WORLD[set_id]
    b = SET_BUILDERS[set_id]()
    rows = b["rows"]
    gw, gh = max(len(r) for r in rows), len(rows)
    cells = [(cx, cy) for cy in range(gh) for cx in range(gw) if cx < len(rows[cy]) and rows[cy][cx] != " "]
    xs = [(cx - cy) * 16 for cx, cy in cells]
    ys = [(cx + cy) * 8 for cx, cy in cells]
    ox = cb.W // 2 - (min(xs) + max(xs)) // 2
    oy = cb.H // 2 - (min(ys) + max(ys)) // 2 + 14
    lights = [(x + ox, y + oy, r, c, i) for (x, y, r, c, i) in b["lights"]]
    if b["pit_glow"]:
        (pc, r, c, i) = b["pit_glow"]
        lights.append(cb.iso(pc[0], pc[1], ox, oy) + (r, c, i))
    pl = None
    if b["player_light"]:
        sx, sy = cb.iso(b["actors"][0][0][0], b["actors"][0][0][1], ox, oy)
        pl = (sx, sy - 8) + b["player_light"][2:]
    img, origin, all_lights, cover = cb.render_world(b["tiles"], rows, b["props"], b["actors"], b["wall_var"],
                                                     b["ambient"], b["void"], b["decals"], lights,
                                                     b["tiles"].get("inner"), pl, b["actor_floor"])
    if b["telegraph"]:
        img = cb.telegraph(img, origin, b["telegraph"], (255, 60, 60))
    cb.particles(img, cover, b["particles"], 7, all_lights)
    _WORLD[set_id] = img.convert("RGB")
    return _WORLD[set_id]


def mock(set_id) -> Image.Image:
    if set_id not in _MOCK:
        _MOCK[set_id] = cb.mockup(SET_BUILDERS[set_id]()).convert("RGB")
    return _MOCK[set_id]


def thumb(set_id, w, h, slot=0, zoom=2) -> Image.Image:
    """A w x h crop of the set at `zoom`, panned to a different spot for each chapter slot."""
    src = world(set_id)
    cw, ch = w / zoom, h / zoom
    spots = [(0.5, 0.48), (0.36, 0.42), (0.64, 0.56), (0.42, 0.6), (0.6, 0.4), (0.5, 0.55)]
    best, best_dark = None, 2.0
    for k in range(len(spots)):
        fx, fy = spots[(slot + k) % len(spots)]
        x0 = max(0, min(src.width - cw, src.width * fx - cw / 2))
        y0 = max(0, min(src.height - ch, src.height * fy - ch / 2))
        crop = src.crop((int(x0), int(y0), int(x0 + cw), int(y0 + ch)))
        small = crop.resize((32, 18)).convert("L")
        dark = sum(1 for v in small.getdata() if v < 14) / (32 * 18)
        if dark < 0.3:
            best = crop
            break
        if dark < best_dark:
            best, best_dark = crop, dark
    return best.resize((w, h), Image.NEAREST)


# --- Sprites and portraits --------------------------------------------------------------------------

def sheet(name, row=0, col=0) -> Image.Image:
    img = Image.open(os.path.join(cb.ms.SPRITES, name + ".png")).convert("RGBA")
    rows = 14 if name == "contestant" else 12
    fw, fh = img.width // 6, img.height // rows
    return img.crop((col * fw, row * fh, col * fw + fw, row * fh + fh))


def trim(img: Image.Image) -> Image.Image:
    box = img.getchannel("A").getbbox()
    return img.crop(box) if box else img


def fit(img: Image.Image, w, h, max_scale=6) -> Image.Image:
    img = trim(img)
    ideal = min(max_scale, w / img.width, h / img.height)
    k = max(1, int(ideal))
    if k < ideal * 0.75:
        k = ideal
    return img.resize((max(1, round(img.width * k)), max(1, round(img.height * k))), Image.NEAREST)


def ghost(img: Image.Image) -> Image.Image:
    px = img.load()
    out = img.copy()
    po = out.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            if a:
                lum = (r * 3 + g * 6 + b) // 10
                po[x, y] = (int(lum * 0.55 + 70), int(lum * 0.7 + 80), int(lum * 0.6 + 120), int(a * 0.78))
    return out


def _suit(s, jacket, jacket_lo, shirt, pants, shoe, skin=None):
    sk = ce._base(s, jacket, jacket_lo, pants, mix(pants, (0, 0, 0), 0.2), shoe, skin)
    s.rect(14, 12, 17, 18, shirt)
    return sk


def p_chad():
    s = Spr(32, 32, 16, 29)
    sk = _suit(s, hexc("2b3550"), hexc("1f273c"), hexc("e8e8ec"), hexc("2b3550"), hexc("1a1a1e"))
    s.rect(15, 12, 16, 13, hexc("e8e8ec"))
    ce._head(s, sk)
    s.rect(12, 1, 20, 3, hexc("e0b84a"))
    s.rect(11, 3, 12, 5, hexc("e0b84a"))
    s.rect(13, 6, 19, 7, hexc("1a1a22"))
    s.dot(17, 6, hexc("6ad0ff"))
    s.rect(14, 10, 18, 10, hexc("f6f6f6"))
    s.rect(22, 9, 24, 17, hexc("2b3550"))
    s.rect(23, 6, 24, 8, sk)
    return s.done(rim=hexc("ff8a6a"))


def p_viktor():
    s = Spr(32, 32, 16, 29)
    sk = _suit(s, hexc("18161c"), hexc("100e14"), hexc("18161c"), hexc("221e26"), hexc("0e0c10"), hexc("d8c0a8"))
    s.rect(10, 11, 21, 13, hexc("7a1f2e"))
    s.rect(19, 13, 21, 19, hexc("7a1f2e"))
    ce._head(s, sk)
    s.rect(11, 1, 21, 3, hexc("2a2630"))
    s.rect(18, 0, 20, 1, hexc("2a2630"))
    s.rect(14, 9, 18, 10, hexc("3a3036"))
    s.rect(22, 13, 24, 17, hexc("18161c"))
    s.rect(24, 10, 25, 14, hexc("f0e3c2"))
    s.flame(24, 10, cb.FLAME)
    return s.done(rim=hexc("b8a0ff"))


def p_system_ai():
    s = Spr(32, 32, 16, 29)
    s.rect(14, 22, 18, 26, hexc("3a3e48"))
    s.rect(10, 27, 22, 28, hexc("2a2e36"))
    s.rect(5, 3, 27, 21, hexc("2a2e36"))
    s.rect(7, 5, 25, 19, hexc("061a22"))
    s.rect(11, 9, 13, 11, hexc("4ff0ff"), True)
    s.rect(19, 9, 21, 11, hexc("4ff0ff"), True)
    s.rect(11, 15, 21, 15, hexc("4ff0ff"), True)
    s.dot(10, 14, hexc("4ff0ff"), True)
    for y in range(6, 19, 2):
        s.rect(8, y, 24, y, hexc("0c2a34"))
    return s.done(rim=hexc("4ff0ff"))


def p_edmund():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("cfd6e0"), hexc("a8b0bc"), hexc("3a3e48"), hexc("2c3038"), hexc("1c1c20"), hexc("e8d0b8"))
    s.rect(15, 12, 16, 19, hexc("2a3a8a"))
    s.rect(15, 18, 17, 20, hexc("f2f2ee"))
    ce._head(s, sk)
    s.rect(12, 1, 20, 3, hexc("5a4030"))
    s.rect(13, 5, 15, 7, hexc("2a2a30"))
    s.rect(17, 5, 19, 7, hexc("2a2a30"))
    s.rect(22, 13, 24, 18, hexc("cfd6e0"))
    s.rect(24, 13, 28, 18, hexc("e8e0cc"))
    return s.done(rim=hexc("b8c8ff"))


def p_gordon():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("eef0f4"), hexc("c8ccd4"), hexc("3a3d48"), hexc("2c2f38"), hexc("1c1c20"))
    s.rect(10, 12, 13, 21, hexc("e8d82a"))
    s.rect(18, 12, 21, 21, hexc("c8b818"))
    s.rect(10, 17, 21, 17, hexc("f2f2ee"))
    s.rect(15, 12, 16, 19, hexc("7a2a2a"))
    s.rect(14, 12, 14, 16, hexc("3a6ad0"))
    ce._head(s, sk)
    s.rect(12, 2, 20, 3, hexc("9a9a9a"))
    s.rect(11, 3, 12, 6, hexc("9a9a9a"))
    s.rect(14, 9, 18, 10, hexc("8a8a8a"))
    s.rect(22, 13, 24, 18, hexc("eef0f4"))
    s.rect(24, 12, 29, 17, hexc("2a2e36"))
    s.rect(25, 13, 28, 14, hexc("e8e8e8"))
    return s.done(rim=hexc("ffd84a"))


def p_temp():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("5a8a5a"), hexc("466e46"), hexc("3a4a6a"), hexc("2c3a56"), hexc("e8e8e8"), hexc("c89870"))
    s.rect(12, 12, 19, 13, hexc("466e46"))
    s.rect(11, 15, 13, 18, hexc("f2f2ee"))
    s.rect(11, 15, 13, 15, hexc("d9493e"))
    ce._head(s, sk)
    s.rect(12, 1, 20, 4, hexc("2a1e18"))
    s.rect(14, 10, 18, 10, hexc("5a2a20"))
    s.rect(22, 5, 24, 12, hexc("5a8a5a"))
    s.rect(22, 3, 24, 5, sk)
    return s.done(rim=hexc("9ae08a"))


def p_thrushwood():
    s = Spr(32, 32, 16, 29)
    sk = _suit(s, hexc("1a1a20"), hexc("121216"), hexc("f2f2ee"), hexc("1a1a20"), hexc("0e0e10"), hexc("e8d4c0"))
    s.rect(9, 20, 22, 24, hexc("1a1a20"))
    s.rect(15, 12, 16, 13, hexc("2a2a30"))
    ce._head(s, sk)
    s.rect(12, 1, 20, 2, hexc("d0d0d0"))
    s.rect(13, 6, 15, 7, hexc("c9a24a"))
    s.rect(17, 6, 19, 7, hexc("c9a24a"))
    s.dot(16, 6, hexc("c9a24a"))
    s.rect(22, 13, 24, 17, hexc("1a1a20"))
    disc(s.img, 25, 18, 2, hexc("e8c860"))
    s.line([(19, 16), (25, 16)], hexc("e8c860"))
    return s.done(rim=hexc("a8a0c8"))


def p_percival():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("8a6a3a"), hexc("6e5430"), hexc("6a5a40"), hexc("564832"), hexc("3a2a1c"))
    for x in (11, 14, 17, 20):
        s.rect(x, 12, x, 21, hexc("74582e"))
    s.rect(10, 16, 21, 16, hexc("74582e"))
    ce._head(s, sk)
    s.rect(11, 1, 21, 3, hexc("7a6a48"))
    s.rect(9, 3, 13, 3, hexc("7a6a48"))
    s.rect(13, 9, 19, 9, hexc("c8a070"))
    s.rect(22, 13, 24, 17, hexc("8a6a3a"))
    s.rect(24, 15, 30, 16, hexc("e8d24a"))
    s.dot(26, 15, hexc("2a2a2a"))
    s.dot(29, 15, hexc("2a2a2a"))
    return s.done(rim=hexc("e8c27a"))


def p_prudence():
    s = Spr(32, 32, 16, 29)
    sk = _suit(s, hexc("6a6e78"), hexc("54585f"), hexc("e8e8ec"), hexc("54585f"), hexc("1c1c22"), hexc("e8c8a8"))
    s.rect(15, 12, 16, 19, hexc("5fd08a"))
    ce._head(s, sk)
    s.rect(11, 0, 21, 3, hexc("8a8a92"))
    s.rect(10, 3, 12, 8, hexc("8a8a92"))
    s.rect(20, 3, 22, 8, hexc("8a8a92"))
    s.rect(13, 8, 15, 8, hexc("c9a24a"))
    s.rect(17, 8, 19, 8, hexc("c9a24a"))
    s.rect(22, 5, 24, 12, hexc("6a6e78"))
    s.rect(22, 1, 26, 4, hexc("7a3a2a"))
    s.rect(21, 4, 27, 5, hexc("2a2a30"))
    s.rect(5, 18, 9, 20, hexc("7a3a2a"))
    s.rect(4, 21, 10, 22, hexc("2a2a30"))
    return s.done(rim=hexc("5fd08a"))


def p_harold():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("3a5a8a"), hexc("2c4a72"), hexc("3a3d48"), hexc("2c2f38"), hexc("2a1e14"))
    s.rect(10, 12, 21, 20, hexc("ff8a2a"))
    s.rect(10, 15, 21, 15, hexc("e8e8e8"))
    s.rect(10, 18, 21, 18, hexc("e8e8e8"))
    ce._head(s, sk)
    s.rect(11, 1, 21, 4, hexc("f2d22a"))
    s.rect(9, 4, 23, 4, hexc("d8b81a"))
    s.rect(13, 9, 19, 10, hexc("8a6a5a"))
    s.rect(22, 13, 24, 17, hexc("3a5a8a"))
    s.rect(23, 11, 29, 19, hexc("9a7448"))
    s.rect(24, 12, 28, 18, hexc("f2f2ee"))
    for y in (14, 16):
        s.rect(25, y, 27, y, hexc("8a8a8a"))
    return s.done(rim=hexc("ffb45e"))


def p_scientist():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("eceae2"), hexc("c4c2b8"), hexc("4a4038"), hexc("3a322c"), hexc("2a2420"), hexc("e0c0a0"))
    s.rect(14, 12, 17, 20, hexc("6a8a7a"))
    s.rect(10, 20, 21, 21, hexc("c4c2b8"))
    ce._head(s, sk)
    s.rect(10, 0, 22, 3, hexc("d8d8dc"))
    s.rect(9, 2, 11, 7, hexc("d8d8dc"))
    s.rect(21, 2, 23, 7, hexc("d8d8dc"))
    s.rect(12, 3, 20, 4, hexc("a87a3a"))
    s.rect(13, 3, 15, 4, hexc("8ae0ff"))
    s.rect(17, 3, 19, 4, hexc("8ae0ff"))
    s.rect(14, 9, 18, 9, hexc("8a5a4a"))
    s.rect(22, 13, 24, 18, hexc("eceae2"))
    s.rect(23, 12, 29, 19, hexc("6a5a3a"))
    s.rect(24, 13, 28, 18, hexc("3a3028"))
    disc(s.em, 26, 15, 2.2, hexc("6af0d0"))
    s.dot(26, 15, hexc("dafff4"), True)
    return s.done(rim=hexc("6af0d0"))


def p_farmer():
    s = Spr(32, 32, 16, 29)
    sk = ce._base(s, hexc("b8443a"), hexc("8a2e28"), hexc("4a5e8a"), hexc("3a4a6e"), hexc("3a2a1e"), hexc("d8a880"))
    s.rect(12, 14, 19, 21, hexc("4a5e8a"))
    s.rect(12, 12, 13, 14, hexc("4a5e8a"))
    s.rect(18, 12, 19, 14, hexc("4a5e8a"))
    for y in (13, 16, 19):
        s.rect(10, y, 11, y, hexc("e0c070"))
    ce._head(s, sk)
    s.rect(8, 2, 24, 3, hexc("d8b45a"))
    s.rect(11, 0, 21, 2, hexc("e8c86a"))
    s.rect(11, 2, 21, 2, hexc("8a3a2a"))
    s.rect(14, 9, 18, 9, hexc("7a4a3a"))
    s.rect(25, 0, 25, 26, hexc("8a6a3a"))
    for x in (23, 25, 27):
        s.rect(x, 0, x, 3, hexc("b0b0b4"))
    s.rect(23, 3, 27, 3, hexc("b0b0b4"))
    s.rect(22, 13, 24, 17, hexc("b8443a"))
    return s.done(rim=hexc("ffd88a"))


def p_executive():
    s = Spr(32, 32, 16, 29)
    sk = _suit(s, hexc("34343c"), hexc("24242a"), hexc("f0f0f2"), hexc("34343c"), hexc("121214"), hexc("e4c8b0"))
    for x in (11, 13, 18, 20):
        s.rect(x, 12, x, 21, hexc("44444e"))
    s.rect(15, 12, 16, 18, hexc("8a1a2a"))
    s.rect(12, 11, 19, 11, hexc("d8b040"))
    s.dot(15, 13, hexc("ffd34d"), True)
    ce._head(s, sk)
    s.rect(11, 1, 21, 3, hexc("cfd2d8"))
    s.rect(11, 3, 12, 6, hexc("cfd2d8"))
    s.rect(20, 3, 21, 6, hexc("cfd2d8"))
    s.rect(14, 9, 18, 9, hexc("8a6a5a"))
    s.rect(22, 13, 24, 17, hexc("34343c"))
    s.rect(23, 9, 26, 19, hexc("e8dcb8"))
    s.rect(22, 9, 27, 10, hexc("c8b890"))
    s.rect(22, 18, 27, 19, hexc("c8b890"))
    s.dot(25, 17, hexc("b02020"))
    return s.done(rim=hexc("ffb347"))


def p_contestant():
    s = Spr(32, 32, 16, 29)
    s.img = sheet("contestant")
    return s


def portrait(key) -> Image.Image:
    """key: a painted look, a sprite sheet name, or either with a '+ghost' suffix."""
    tint = key.endswith("+ghost")
    key = key.replace("+ghost", "")
    looks = {"corporate_bro": p_chad, "auteur": p_viktor, "system_ai": p_system_ai, "missing_poster": p_edmund,
             "facilities_manager": p_gordon, "temp": p_temp, "solicitor": p_thrushwood, "cousin": p_percival,
             "commissioner": p_prudence, "inspector": p_harold, "contestant": p_contestant,
             "clerk_of_records": ce.clerk_of_records, "scientist": p_scientist,
             "warden": os_.warden_ashby, "farmer": p_farmer, "executive": p_executive}
    img = looks[key]().img if key in looks else sheet(key)
    return ghost(img) if tint else img


# --- Season data -----------------------------------------------------------------------------------

def _story(org):
    with open(os.path.join(ROOT, "game", "data", "stories", org + ".json"), encoding="utf-8") as f:
        s = json.load(f)["seasons"][0]
    return {
        "show": org, "season": 1, "title": s["title"], "blurb": s["blurb"], "premise": s["premise"],
        "cast": [(c["name"], c["role"], c["line"], c.get("sprite") or c.get("look")) for c in s["cast"]],
        "chapters": [(c["title"], c["set"], c["objective"], c["prop"]["kind"], c["prop"]["title"], c["found"],
                      c.get("cliffhanger", "")) for c in s["chapters"]],
        "finale": s["finale"],
    }


S2_VELOCORP = {
    "show": "velocorp", "season": 2, "title": "Asset Recovery",
    "blurb": "Velocorp bought every chair in the dungeon. Facilities is selling them.",
    "premise": "Velocorp now owns everything Dungeon Management owned, down to the staplers and 400 temps on lifetime "
               "contracts. Nobody told Facilities. Gordon has crated head office and sent it down the freight lifts to "
               "a liquidation sale in the Showroom. Get the chairs back before the last pallet is sold.",
    "cast": [
        ("Chad", "Velocorp's Executive Producer", "Bought every chair in the dungeon and hasn't sat in one yet.", "corporate_bro"),
        ("Gordon from Facilities", "Dungeon Management: Facilities", "Thirty years of head office. Nobody told him it was sold. Labelled every crate GORDON.", "facilities_manager"),
        ("Temp #212", "One of the 400 lifetime temps", "Told to stand on the dock in 2019. Nobody said stop.", "temp"),
        ("The System AI", "Runs the dungeon", "Owns the building. Did not sell it. Is charging storage.", "system_ai"),
        ("You", "Asset Recovery", "Velocorp's entire asset-recovery department. Clipboard and crowbar.", "contestant"),
    ],
    "chapters": [
        ("The Empty Office", "loading_docks", "Take the freight lift down to the Loading Docks and find out where head office's furniture went.",
         "memo", "Facilities Work Order #0001", "\"All property is Facilities property. - G.\" Who is G?",
         "Temp #212 says G is Gordon, and Gordon has a label maker."),
        ("Inventory", "loading_docks", "Search the crate aisles and find Gordon's inventory.",
         "ledger", "Facilities Inventory, p. 1 of 340", "He's inventoried the chairs. The last column says Sale Price.",
         "Gordon isn't keeping the furniture. He's selling it."),
        ("The Last Pallet", "loading_docks", "Reach the freight scale and find the shipping manifest before the last pallet goes down.",
         "ledger", "Shipping Manifest", "Destination: THE SHOWROOM. Contents: everything.",
         "The last pallet went down. The sale opens tomorrow."),
        ("Follow the Arrows", "showroom", "Follow the arrows through the model rooms and find the sale price list.",
         "memo", "Liquidation Sale Price List", "Executive chair, one owner: 4 gold. FOUR GOLD?",
         "One thing isn't on the list: the Big Chair. Gordon is sitting in it."),
        ("Self-Serve", "showroom", "Get through the self-serve warehouse to Gordon and take back the Big Chair.",
         "ledger", "Gordon's Receipt", "Sold: everything. Buyer: Facilities. Price: 1 gold.", "(boss) Gordon on the Reach Truck"),
    ],
    "finale": "The chairs are back. The 400 temps will carry them upstairs; their contracts are lifetime. "
              "Temp #212: \"Where do you want the beanbag?\"",
}

S2_GRAVEMARK = {
    "show": "gravemark", "season": 2, "title": "The Reading of the Will",
    "blurb": "Lady Hollowmere is dead at last. Her will is worse.",
    "premise": "Her ghost haunts the estate, furious about being dead. The will leaves the house, its debts and the curse "
               "to whoever holds the gravy boat at dawn. The relatives gather at midnight and vanish one by one. You are "
               "the executor: the only person who never signed anything.",
    "cast": [
        ("Viktor Gravemark", "Gravemark's Showrunner", "Narrates by candlelight. Finds a will reading as moving as a gravy boat.", "auteur"),
        ("Lady Hollowmere", "The Late Matriarch", "Dead at last, and furious about it. Haunts her own will.", "lady_hollowmere+ghost"),
        ("Mr. Thrushwood", "The Family Solicitor", "Forty years of Hollowmere affairs, billed by the minute. Charges extra for screaming.", "solicitor"),
        ("Cousin Percival", "The Heir Apparent", "Wants the house so he can build flats. Brought a surveyor. The surveyor is missing.", "cousin"),
        ("Edmund Hollowmere", "The Late Heir", "Hid as the house's intern for twenty years. Now a ghost. Still clocks in.", "missing_poster+ghost"),
        ("You", "The Executor", "Named in the will for never signing anything. Still shouldn't.", "contestant"),
    ],
    "chapters": [
        ("The Gates", "grounds", "Cross the estate grounds from the locked gates toward the house and find the solicitor's summons.",
         "letter", "Summons to the Reading", "Executor. She chose the one person who never signed.",
         "The groundskeeper hasn't been paid since 1806. He still trims the hedges. Into shapes."),
        ("The Empty Grave", "grounds", "Find the knot garden by the lake and Lady Hollowmere's grave at its centre.",
         "letter", "A Note on the Headstone", "\"Back in five minutes. - E.H.\" The grave is empty.",
         "The lights are on in the house. Someone is laying twelve places."),
        ("The Reading", "hollowmere_manor", "Join the relatives in the dining room and find the will before midnight.",
         "deed", "The Last Will and Testament", "Twelve relatives, one gravy boat. Somebody just picked it up.",
         "The candles went out. The surveyor is gone. So is the gravy boat."),
        ("Eleven Relatives", "hollowmere_manor", "Search the upstairs rooms for the missing relatives and find the solicitor's bill.",
         "ledger", "Thrushwood & Thrushwood: Invoice", "He bills for each disappearance.",
         "Edmund clocks in: the gravy boat always goes below stairs."),
        ("Below Stairs", "kitchens", "Go down to the old kitchens and find the scullery's instructions.",
         "memo", "Scullery Instructions, 1806", "It isn't the gravy boat. It's the gravy.",
         "Something in the great sink is breathing. It's wearing Percival's hat."),
        ("The Washing Up", "kitchens", "Reach the great sink, free the relatives and wash the gravy boat before dawn.",
         "letter", "The Scullery Maid's Resignation", "\"Nobody can wash it. It would not let me.\"", "(boss) The Gravy"),
    ],
    "finale": "Dawn. The gravy boat is clean, the relatives sticky but alive. Lady Hollowmere: \"Washed. By HAND. "
              "Very well. I shall rest.\" The house's debts fall due at nine.",
}

S1_BUREAU = {
    "show": "bureau", "season": 1, "title": "The Annual Inspection",
    "blurb": "The dungeon's safety inspector went in last week. His paperwork stopped.",
    "premise": "Every year Senior Inspector Harold Bligh walks the dungeon with Form 7B and signs each floor off. In "
               "thirty-one years he never missed a filing, until last week, halfway through the Archive. You are "
               "deputised as Acting Inspector: finish his inspection and find out what he found.",
    "cast": [
        ("Prudence Vellum", "The Bureau's Assistant Commissioner", "Reads every form aloud, small print included. Thrilled by irregularities.", "commissioner"),
        ("Harold Bligh", "The Missing Inspector", "Thirty-one years, never missed a filing. Last seen with a clipboard and a packed lunch.", "inspector"),
        ("The Clerk of Records", "Keeper of the Archive", "Three hundred years. Never lost a form, never failed a floor. The two are related.", "clerk_of_records"),
        ("The System AI", "Runs the dungeon", "Has passed every inspection for three centuries. Offended that this means anything.", "system_ai"),
        ("You", "Acting Inspector", "Deputised this morning. Harold's spare clipboard and the authority to fail things.", "contestant"),
    ],
    "chapters": [
        ("Form 7B", "archive", "Enter the Archive with Harold's spare clipboard and find his last filed report.",
         "report", "Form 7B: Floor B-1", "\"Fire exits: present. Fire: also present. PASS.\"",
         "His next form was filed too. The handwriting is three hundred years old."),
        ("Pre-Approved", "archive", "Search the stacks for the forms filed after Harold's.",
         "report", "Form 7B, next year", "Already stamped PASSED. So is 2340.",
         "Every form is signed by the Clerk. Harold's last note: \"Going to ask the Clerk.\""),
        ("The Clerk's Desk", "archive", "Reach the Clerk of Records' desk and find Harold's file.",
         "report", "Personnel File: H. Bligh", "\"Status: PENDING. Filed: Condemned Wing, Shelf 9.\"",
         "No map shows a Condemned Wing. There's a door behind the desk anyway."),
        ("Not On Any Map", "condemned_wing", "Go through the door behind the desk and find the wing's building permit.",
         "deed", "Building Permit, 1712", "Started in 1712. Never signed off. Every shelved hazard is here.",
         "Harold is on Shelf 9. The Clerk has gone to file him permanently."),
        ("Shelf 9", "condemned_wing", "Cross the wing to Shelf 9, free Harold and fail the Clerk of Records.",
         "report", "Harold's Clipboard", "FAIL (every box). It needs a countersignature: yours.", "(boss) The Clerk of Records"),
    ],
    "finale": "The Condemned Wing has failed inspection, three hundred years late. Harold: \"Did you countersign? In "
              "ink? Good. My lunch has gone off.\"",
}

CAMPAIGN = {
    "show": "campaign", "season": 0, "title": "Last Call",
    "header": "THE CAMPAIGN  ·  PERSISTENT CHARACTER, CORPSE-RUN DEATH  ·  told by the System AI",
    "labels": ["P", "1", "2", "3", "4"],
    "episodes": "ACTS  (large hand-built maps; the three outdoor sets are open ground, not rooms)",
    "blurb": "The System AI has been told to take a city. It would rather burn itself down.",
    "premise": "The Dungeon lies under the county of Marrowfield, and it grows: fields sink, a wood goes quiet, a street "
               "empties overnight. The Board owns its charter and wants Ashgate next. The System AI would rather end "
               "the Dungeon than file a city, but anyone it sends to the surface stays dead. Dr. Vask's shelved "
               "Continuity Engine fixes that.",
    "cast": [
        ("The System AI", "Runs the Dungeon; wants it gone", "\"I have been instructed to acquire a city. I have declined, in writing, with fire.\"", "system_ai"),
        ("Dr. Ottoline Vask", "Inventor of the Continuity Engine", "Hiding in Wychwood with the prototype. Resurrected 412 times.", "scientist"),
        ("Warden Ashby", "The Board's retrieval agent", "\"Property of the Board. That includes you, as of the paperwork you didn't read.\"", "warden"),
        ("Mabel Thresh", "A Lowfield farmer", "\"Third sinkhole this month. Took the barn, the cow and the cow's opinion of me.\"", "farmer"),
        ("Chair Calloway", "Chair of the Board", "\"Nobody is harmed. They are relocated. Downward.\"", "executive"),
        ("You", "A retiree, back for one more", "The one person the Dungeon can't keep. Your corpse waits where you fell.", "contestant"),
    ],
    "chapters": [
        ("Last Orders", "sewers", "Take the bar terminal's offer, then the old service drain up through the Sewers to the surface.",
         "memo", "An Order Slip, Unplaced", "\"One machine that keeps people alive. Collect from the woods. Tip the barman.\"",
         "The drain comes up in Wychwood at dusk. Something in the trees is baying."),
        ("Wychwood", "wychwood", "Cross the woods and find Dr. Vask before Warden Ashby's hounds do.",
         "letter", "Board Notice of Retrieval", "Item: one Continuity Engine. Item: one Dr. O. Vask (former employee).",
         "(boss) Warden Ashby and his hounds"),
        ("Lowfield", "lowfield", "Follow the sinkholes under Mabel Thresh's farm down to the old Pumping Station.",
         "ledger", "Pumping Station Log", "The Dungeon drinks the River Marrow. Valve 3 reads SHUT. Someone painted over it.",
         "The pumps stop and the fields stop sinking. The Board notices."),
        ("Ashgate", "ashgate", "Cross the evacuated town to Calloway's tower and take the Dungeon's founding charter.",
         "deed", "The Founding Charter, 1711", "Clause 1: the Dungeon may grow. There is no Clause 2.",
         "The charter is the one thing the System AI can't burn by itself."),
        ("Last Call", "ossuary_set", "Carry the charter down through every floor to the Root.",
         "letter", "The System AI's Resignation", "\"Effective on ignition. Do not forward my calls.\"",
         "(choice) Burn it down, or keep the charter and run the Dungeon yourself."),
    ],
    "finale": "Burn it down: the Dungeon falls in, Marrowfield gets its fields back, the System AI signs off. Or keep the "
              "charter: it stops growing, under new management. The System AI disapproves, in writing.",
}

SHOW_TITLES = {"velocorp": "VELOCORP", "gravemark": "GRAVEMARK", "bureau": "THE BUREAU OF SPECTACLE",
               "campaign": "LAST CALL (CAMPAIGN)"}
SHOW_RUNNERS = {"velocorp": "Chad, Executive Producer", "gravemark": "Viktor Gravemark, Auteur",
                "bureau": "Asst. Commissioner Prudence Vellum", "campaign": "No host: the System AI"}


def seasons():
    return [_story("velocorp"), S2_VELOCORP, _story("gravemark"), S2_GRAVEMARK, S1_BUREAU, CAMPAIGN]


# --- Enemy rosters ----------------------------------------------------------------------------------

S1_ROSTERS = {
    "velocorp": ("VELOCORP S1: HOSTILE TAKEOVER", [
        ("The Sewers", hexc("4a6a5a"), [("unpaid_intern", "grunt"), ("sewer_spitter", "spitter"),
                                        ("shift_supervisor", "supervisor"), ("hr_rep", "generator"),
                                        ("rehired_intern", "raised"), ("regional_manager", "boss")]),
        ("The Cubicle Farm", hexc("56677d"), [("middle_manager", "grunt"), ("reply_all_slinger", "spitter"),
                                             ("seasonal_temp", "grunt"), ("hr_rep", "generator"),
                                             ("crispy_rehire", "raised"), ("vp_of_synergy", "boss")]),
    ]),
    "gravemark": ("GRAVEMARK S1: THE HOLLOWMERE INHERITANCE", [
        ("Hollowmere Manor", hexc("6e1f2e"), [("period_footman", "grunt"), ("grieving_governess", "spitter"),
                                             ("brooding_heir", "supervisor"), ("script_doctor", "generator"),
                                             ("ossuary_curator", "boss")]),
        ("The Ossuary", hexc("8a7a5a"), [("background_extra", "grunt"), ("candle_acolyte", "spitter"),
                                        ("method_actor", "supervisor"), ("script_doctor", "generator"),
                                        ("lady_hollowmere", "boss")]),
    ]),
}
KIND_COL = {"grunt": hexc("c8c8c8"), "spitter": hexc("6ad0ff"), "supervisor": hexc("ffd34d"),
            "generator": hexc("c98aff"), "raised": hexc("8ad08a"), "boss": hexc("ff6a5a")}


def display_name(eid):
    path = os.path.join(ROOT, "game", "data", "enemies", eid + ".tres")
    try:
        with open(path, encoding="utf-8") as f:
            for ln in f:
                if ln.startswith("display_name"):
                    return ln.split("=", 1)[1].strip().strip('"')
    except OSError:
        pass
    return eid.replace("_", " ").title()


def kind_of(k):
    return "generator" if "generator" in k else k


def enemy_card(img, img2, name, kind, w=280, h=300) -> Image.Image:
    card = Image.new("RGB", (w, h), (20, 22, 30))
    d = ImageDraw.Draw(card)
    col = KIND_COL.get(kind, INK)
    d.rectangle((0, 0, w - 1, h - 1), outline=FAINT, width=2)
    d.rectangle((0, 0, w - 1, 5), fill=col)
    big = fit(img, w - 40, 190, 6)
    card.paste(big, ((w - big.width) // 2 - (24 if img2 else 0), 30 + 190 - big.height), big)
    if img2 is not None:
        sm = fit(img2, 70, 90, 3)
        card.paste(sm, (w - sm.width - 10, 30 + 190 - sm.height), sm)
        d.text((w - 62, 30 + 190 - sm.height - 18), "wind-up", font=font(13), fill=(255, 120, 110))
    size = 20
    while size > 13 and d.textlength(name, font=font(size, True)) > w - 24:
        size -= 1
    d.text((14, 232), name, font=font(size, True), fill=INK)
    d.text((14, 262), kind.upper(), font=font(16, True), fill=col)
    return card


def roster_sheet(show):
    blocks = []  # (season label, accent, [(set name, colour, [(img, img2, name, kind)])])
    if show in S1_ROSTERS:
        title, sets = S1_ROSTERS[show]
        rows = []
        for set_name, col, ids in sets:
            rows.append((set_name, col, [(sheet(e, 0, 0), sheet(e, 2, 1) if kind != "raised" else None,
                                          display_name(e), kind) for e, kind in ids]))
        blocks.append((title + "  (in game)", rows))
    for title, accent, sets in ce.ROSTERS + [os_.CAMPAIGN_ROSTER]:
        prefix = {"velocorp": "velocorp", "gravemark": "gravemark", "bureau": "the bureau", "campaign": "last call"}[show]
        if title.lower().startswith(prefix):
            rows = []
            for set_name, col, ens in sets:
                rows.append((set_name, col, [(fn().img, fn(True).img, name.title() if name.isupper() else name,
                                              kind_of(k)) for name, k, fn in ens]))
            blocks.append((title + "  (concept)", rows))
    cw, chh, gap = 280, 300, 16
    most = max(len(cards) for _, rows in blocks for _, _, cards in rows)
    width = 320 + most * (cw + gap) + 24
    height = 130 + sum(60 + len(rows) * (chh + 40) for _, rows in blocks) + 40
    img = Image.new("RGB", (width, height), BG)
    d = ImageDraw.Draw(img)
    acc = ACCENT[show]
    d.rectangle((0, 0, width, 8), fill=acc)
    d.text((40, 30), SHOW_TITLES[show] + ": THE CAST OF MONSTERS", font=font(48, True), fill=INK)
    d.text((44, 90), "Grunt / spitter / supervisor (pack leader) / generator (raises the fallen) / boss. "
                     "Every attack is telegraphed: the small figure is the wind-up.", font=font(20), fill=DIM)
    y = 140
    for title, rows in blocks:
        d.text((40, y), title, font=font(30, True), fill=acc)
        y += 56
        for set_name, col, cards in rows:
            d.rectangle((40, y, 46, y + chh), fill=col)
            for i, ln in enumerate(wrap(d, set_name, font(28, True), 230)):
                d.text((60, y + 10 + i * 34), ln, font=font(28, True), fill=INK)
            x = 320
            for (a, b, name, kind) in cards:
                img.paste(enemy_card(a, b, name, kind, cw, chh), (x, y))
                x += cw + gap
            y += chh + 40
    return img


# --- Storyboards ------------------------------------------------------------------------------------

def prop_icon(kind, col) -> Image.Image:
    im = Image.new("RGBA", (56, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    paper, ink = (232, 224, 204, 255), (90, 84, 72, 255)
    if kind == "ledger":
        d.rectangle((6, 6, 50, 58), fill=(110, 40, 34, 255))
        d.rectangle((10, 8, 48, 56), fill=paper)
        d.rectangle((6, 6, 12, 58), fill=(80, 28, 24, 255))
        for yy in range(16, 52, 6):
            d.line((16, yy, 44, yy), fill=ink)
        d.line((34, 12, 34, 54), fill=(160, 60, 50, 255))
    elif kind == "letter":
        d.rectangle((4, 16, 52, 52), fill=paper)
        d.polygon([(4, 16), (28, 36), (52, 16)], fill=(210, 200, 176, 255))
        d.line((4, 16, 28, 36, 52, 16), fill=ink)
        d.ellipse((22, 30, 34, 42), fill=(150, 30, 30, 255))
    elif kind == "deed":
        d.rectangle((10, 8, 46, 54), fill=paper)
        d.ellipse((4, 2, 52, 14), fill=(210, 196, 160, 255))
        d.ellipse((4, 50, 52, 62), fill=(210, 196, 160, 255))
        for yy in range(18, 44, 6):
            d.line((16, yy, 40, yy), fill=ink)
        d.ellipse((30, 40, 44, 54), fill=(170, 30, 30, 255))
    elif kind == "report":
        d.rectangle((8, 8, 48, 60), fill=(150, 110, 70, 255))
        d.rectangle((12, 12, 44, 58), fill=paper)
        d.rectangle((20, 4, 36, 12), fill=(120, 120, 128, 255))
        for i, yy in enumerate(range(20, 52, 8)):
            d.rectangle((16, yy, 20, yy + 4), outline=ink)
            d.line((17, yy + 2, 18, yy + 4, 21, yy - 1), fill=(40, 140, 60, 255), width=2)
            d.line((24, yy + 2, 40, yy + 2), fill=ink)
    elif kind == "slide":
        d.rectangle((4, 10, 52, 46), fill=(240, 240, 236, 255), outline=ink)
        d.rectangle((10, 30, 16, 42), fill=(60, 110, 210, 255))
        d.rectangle((20, 24, 26, 42), fill=(60, 110, 210, 255))
        d.rectangle((30, 16, 36, 42), fill=(220, 70, 60, 255))
        d.line((28, 46, 20, 60), fill=ink, width=2)
        d.line((28, 46, 36, 60), fill=ink, width=2)
    else:  # memo, timesheet
        d.rectangle((8, 4, 48, 60), fill=paper)
        d.polygon([(38, 4), (48, 4), (48, 14)], fill=(200, 190, 170, 255))
        for yy in range(14, 54, 6):
            d.line((14, yy, 42, yy), fill=ink)
        if kind == "timesheet":
            for xx in (22, 32):
                d.line((xx, 12, xx, 54), fill=ink)
    d.rectangle((0, 0, 55, 63), outline=col + (255,), width=1)
    return im


def text_block(d, x, y, text, f, width, fill, line_h, max_lines=99):
    lines = wrap(d, text, f, width)
    if len(lines) > max_lines:
        lines = lines[:max_lines]
        lines[-1] = lines[-1].rstrip(".,") + "..."
    for i, ln in enumerate(lines):
        d.text((x, y + i * line_h), ln, font=f, fill=fill)
    return y + len(lines) * line_h


def storyboard(sea) -> Image.Image:
    W, H = 1920, 1240
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img, "RGBA")
    acc = ACCENT[sea["show"]]
    # Header: a wide strip of the season's first set behind the title.
    first = sea["chapters"][0][1]
    band = thumb(first, W, 220, 0, 3)
    band = Image.blend(band, Image.new("RGB", band.size, BG), 0.55)
    img.paste(band, (0, 0))
    d.rectangle((0, 0, W, 8), fill=acc)
    head = sea.get("header") or "%s  ·  SEASON %d  ·  hosted by %s" % (SHOW_TITLES[sea["show"]], sea["season"],
                                                                     SHOW_RUNNERS[sea["show"]])
    d.text((40, 26), head, font=font(22, True), fill=acc)
    d.text((40, 56), sea["title"].upper(), font=font(64, True), fill=INK)
    d.text((44, 134), sea["blurb"], font=font(26), fill=(220, 220, 228))
    text_block(d, 1010, 40, sea["premise"], font(20), 870, (210, 212, 222), 27, 6)

    # Cast row.
    y0 = 240
    d.text((40, y0), "CAST", font=font(22, True), fill=acc)
    n = len(sea["cast"])
    cw = (W - 80 - (n - 1) * 14) // n
    for i, (name, role, line, look) in enumerate(sea["cast"]):
        x = 40 + i * (cw + 14)
        d.rectangle((x, y0 + 32, x + cw, y0 + 332), fill=(22, 24, 32), outline=FAINT, width=2)
        stage = Image.new("RGB", (cw - 4, 150), mix((22, 24, 32), acc, 0.12))
        sd = ImageDraw.Draw(stage)
        sd.ellipse((cw // 2 - 70, 120, cw // 2 + 70, 146), fill=mix((22, 24, 32), acc, 0.25))
        img.paste(stage, (x + 2, y0 + 34))
        p = fit(portrait(look), cw - 40, 140, 5)
        img.paste(p, (x + (cw - p.width) // 2, y0 + 34 + 140 - p.height), p)
        d.text((x + 12, y0 + 192), name, font=font(22, True), fill=INK)
        d.text((x + 12, y0 + 220), role, font=font(16, True), fill=acc)
        text_block(d, x + 12, y0 + 244, line, font(15), cw - 24, DIM, 19, 4)

    # Chapter panels.
    y1 = y0 + 352
    d.text((40, y1), sea.get("episodes", "EPISODES  (one floor each; the prop is the floor's story beat)"),
           font=font(22, True), fill=acc)
    labels = sea.get("labels") or ["E%d" % (i + 1) for i in range(len(sea["chapters"]))]
    chs = sea["chapters"]
    n = len(chs)
    pw = (W - 80 - (n - 1) * 14) // n
    ph = H - y1 - 120
    for i, (title, set_id, objective, kind, prop_title, found, cliff) in enumerate(chs):
        x, y = 40 + i * (pw + 14), y1 + 34
        d.rectangle((x, y, x + pw, y + ph), fill=(20, 22, 30), outline=FAINT, width=2)
        th = thumb(set_id, pw - 4, 170, i)
        img.paste(th, (x + 2, y + 2))
        d.rectangle((x + 50, y + 2, x + 60 + d.textlength(SET_NAMES[set_id], font=font(15, True)), y + 34),
                    fill=(10, 10, 14, 200))
        d.rectangle((x + 2, y + 2, x + 50, y + 34), fill=acc)
        d.text((x + 10, y + 4), labels[i], font=font(22, True), fill=(16, 16, 20))
        d.text((x + 56, y + 8), SET_NAMES[set_id], font=font(15, True), fill=(250, 250, 250))
        ty = y + 182
        ty = text_block(d, x + 12, ty, title, font(24, True), pw - 24, INK, 28, 2) + 4
        ty = text_block(d, x + 12, ty, objective, font(15), pw - 24, DIM, 19, 4) + 10
        ic = prop_icon(kind, acc)
        img.paste(ic, (x + 12, ty), ic)
        d.text((x + 76, ty + 2), kind.upper(), font=font(13, True), fill=acc)
        text_block(d, x + 76, ty + 20, prop_title, font(16, True), pw - 90, (230, 224, 204), 19, 3)
        ty += 76
        d.text((x + 12, ty), "FOUND", font=font(13, True), fill=(140, 220, 150))
        ty = text_block(d, x + 12, ty + 16, found, font(15), pw - 24, (210, 212, 222), 19, 4) + 8
        if cliff:
            tag = "BOSS" if cliff.startswith("(boss)") else "THE ENDING" if cliff.startswith("(choice)") else "CLIFFHANGER"
            d.text((x + 12, ty), tag, font=font(13, True), fill=(255, 140, 120))
            text_block(d, x + 12, ty + 16, cliff.replace("(boss) ", "").replace("(choice) ", ""), font(15), pw - 24,
                       (210, 212, 222), 19, 4)

    # Finale.
    d.rectangle((40, H - 76, W - 40, H - 24), fill=(24, 26, 36), outline=acc, width=2)
    d.text((56, H - 64), "FINALE", font=font(20, True), fill=acc)
    text_block(d, 150, H - 66, sea["finale"], font(18), W - 230, INK, 22, 2)
    return img


# --- Sets board and overview ------------------------------------------------------------------------

NEW_SET_INFO = [
    ("loading_docks", "velocorp", "Velocorp S2, floors 1-3", "Head office's freight level. Wide aisles, crate cover, sodium lamps."),
    ("showroom", "velocorp", "Velocorp S2, floors 4-5", "The flat-pack warehouse. Model rooms, floor arrows, the canteen."),
    ("grounds", "gravemark", "Gravemark S2, floors 1-2", "Open night lawns, a lake and a lit house far off. Her grave in the knot garden."),
    ("kitchens", "gravemark", "Gravemark S2, floors 5-6", "Below stairs. Copper, tile, the great sink; things in the water."),
    ("archive", "bureau", "Bureau S1, floors 1-3", "The records vault. Filing-cabinet walls, paper drifts, green lamps."),
    ("condemned_wing", "bureau", "Bureau S1, floors 4-5", "Begun 1712, never signed off. Every shelved hazard, live."),
]


OUTDOOR_SET_INFO = [
    ("grounds", "gravemark", "Gravemark S2, floors 1-2 (wilds layout)",
     "Forty acres of night lawn: lake, gravel drive, woods' edge, the chapel ruin. The knot garden and her grave sit in the open."),
    ("wychwood", "campaign", "Campaign Act 1 (wilds layout)",
     "Old oaks and birches at dusk, a stream and a plank bridge, standing stones. Your corpse waits by the log."),
    ("lowfield", "campaign", "Campaign Act 2 (wilds layout)",
     "Daylight farmland: road, hedgerows with gaps, standing wheat as soft cover, the windmill and the sinkhole."),
    ("ashgate", "campaign", "Campaign Act 3 (wilds layout)",
     "The market square at midnight in the rain: terraces, stalls, gas lamps, barricades, the canal quay."),
]


def sets_board(info=None, title="THE NEW SETS", sub=None, cols=3) -> Image.Image:
    info = info or NEW_SET_INFO
    sub = sub or "Six new biomes, two per show. Each follows its season's route; full-size mockups in sets/."
    W = 1920
    tw = (W - 80 - (cols - 1) * 20) // cols
    th = tw * 9 // 16
    nrows = (len(info) + cols - 1) // cols
    H = 150 + nrows * (th + 210)
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((40, 24), title, font=font(56, True), fill=INK)
    d.text((44, 92), sub, font=font(22), fill=DIM)
    for i, (sid, show, where, why) in enumerate(info):
        x, y = 40 + (i % cols) * (tw + 20), 150 + (i // cols) * (th + 210)
        img.paste(mock(sid).resize((tw, th), Image.LANCZOS), (x, y))
        d.rectangle((x - 1, y - 1, x + tw, y + th), outline=ACCENT[show], width=2)
        d.text((x, y + th + 12), SET_NAMES[sid], font=font(30, True), fill=INK)
        d.text((x, y + th + 50), where, font=font(18, True), fill=ACCENT[show])
        text_block(d, x, y + th + 78, why, font(18), tw, DIM, 23, 4)
    return img


def overview(seas) -> Image.Image:
    W = 1920
    rows = [("velocorp", [s for s in seas if s["show"] == "velocorp"]),
            ("gravemark", [s for s in seas if s["show"] == "gravemark"]),
            ("bureau", [s for s in seas if s["show"] == "bureau"]),
            ("campaign", [s for s in seas if s["show"] == "campaign"])]
    H = 140 + len(rows) * 330 + 20
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((40, 24), "SEASON CONTENT: OVERVIEW", font=font(56, True), fill=INK)
    d.text((44, 92), "Three show-runners, five seasons and the Last Call campaign, thirteen sets. Every story is played "
                     "straight; the campaign leaves the Dungeon for open woods, fields and streets.", font=font(22), fill=DIM)
    for r, (show, ss_) in enumerate(rows):
        y = 140 + r * 330
        acc = ACCENT[show]
        d.rectangle((40, y, 46, y + 300), fill=acc)
        ty = text_block(d, 60, y, SHOW_TITLES[show], font(30, True), 240, acc, 34)
        text_block(d, 60, ty + 4, SHOW_RUNNERS[show], font(18), 240, DIM, 22)
        host = {"velocorp": "corporate_bro", "gravemark": "auteur", "bureau": "commissioner", "campaign": "system_ai"}[show]
        p = fit(portrait(host), 200, 200, 6)
        img.paste(p, (60 + (220 - p.width) // 2, y + 290 - p.height), p)
        total = sum(len({ch[1] for ch in sea["chapters"]}) for sea in ss_)
        tw = min(380, (W - 320 - 40 - (total - 1) * 16 - (len(ss_) - 1) * 24) // total)
        x = 320
        for sea in ss_:
            d.text((x, y), ("S%d  %s" % (sea["season"], sea["title"])) if sea["season"] else sea["title"],
                   font=font(26, True), fill=INK)
            d.text((x, y + 34), sea["blurb"], font=font(16), fill=DIM)
            seen = []
            for ch in sea["chapters"]:
                if ch[1] not in seen:
                    seen.append(ch[1])
            for j, sid in enumerate(seen):
                tx = x + j * (tw + 16)
                img.paste(world(sid).resize((tw, tw * 9 // 16), Image.LANCZOS), (tx, y + 66))
                th = tw * 9 // 16
                d.rectangle((tx, y + 66 + th, tx + tw, y + 66 + th + 26), fill=(10, 10, 14))
                d.text((tx + 8, y + 66 + th + 3), SET_NAMES[sid], font=font(16, True), fill=INK)
            x += len(seen) * (tw + 16) + 24 - 16 + 16
    return img


def main():
    os.makedirs(SETS_OUT, exist_ok=True)
    for sid in SET_BUILDERS:
        mock(sid).save(os.path.join(SETS_OUT, sid + "_mockup.png"), optimize=True)
        print("set", sid)
    sets_board().save(os.path.join(OUT, "sets_overview.png"), optimize=True)
    sets_board(OUTDOOR_SET_INFO, "OPEN GROUND: THE OUTDOOR SETS",
               "Not hedge-walled rooms: open ground that runs past the screen edge, bounded by tree lines, water and "
               "buildings. Trees, stones and stalls are cover; wheat and long grass block sight.",
               cols=2).save(os.path.join(OUT, "outdoor_sets.png"), optimize=True)
    for show in ("velocorp", "gravemark", "bureau", "campaign"):
        roster_sheet(show).save(os.path.join(OUT, "enemies_%s.png" % show), optimize=True)
        print("enemies", show)
    seas = seasons()
    for sea in seas:
        name = "story_campaign_last_call.png" if sea["show"] == "campaign" else "story_%s_s%d.png" % (sea["show"], sea["season"])
        storyboard(sea).save(os.path.join(OUT, name), optimize=True)
        print("story", sea["show"], sea["season"])
    overview(seas).save(os.path.join(OUT, "overview.png"), optimize=True)
    scb.main()
    print("wrote", OUT)


if __name__ == "__main__":
    main()
