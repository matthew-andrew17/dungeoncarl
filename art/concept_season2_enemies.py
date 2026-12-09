#!/usr/bin/env python3
"""Concept enemy costumes + biome boards for the Season 2 content run (docs/CONCEPTS.md): The
Loading Docks (Velocorp S2), The Server Cathedral (Gravemark S2, shared) and The Archive (FAMEWORK,
the new show-runner). Costumes are painted on the same parametric rig as concept_biomes.py's cast;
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


def logistics_coordinator(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("3b6fd1"), hexc("2c52a0"), hexc("2f3440"), hexc("262a34"), hexc("1a1c22"))
    # walkie-talkie head
    s.rect(12, 2, 20, 9, hexc("2c3038"))
    s.rect(13, 3, 19, 8, hexc("3c424c"))
    s.rect(18, 0, 19, 3, hexc("767c88"))
    s.dot(14, 5, hexc("63f08a"))
    s.dot(17, 6, hexc("ff5a4f"))
    if windup:
        s.rect(22, 5, 25, 12, hexc("3b6fd1"))
        s.rect(23, 1, 26, 5, hexc("9a7448"))  # the "delivery" crate it is calling in
        s.rect(24, 2, 25, 4, hexc("e8e0cc"))
    else:
        s.rect(22, 13, 24, 17, hexc("3b6fd1"))
        s.rect(22, 17, 26, 18, hexc("e0b089"))
    return s.done(rim=hexc("3b6fd1"))


def compliance_officer(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("d8d2c0"), hexc("aca592"), hexc("4b505c"), hexc("3a3e48"), hexc("2a2220"))
    s.rect(15, 12, 16, 19, hexc("8e2a20"))
    # clipboard head
    s.rect(11, 1, 21, 9, hexc("b08f66"))
    s.rect(12, 2, 20, 8, hexc("f2f2ee"))
    for y in (4, 6):
        s.rect(13, y, 19, y, hexc("8a8e96"))
    s.dot(16, 1, hexc("6b6b70"))
    if windup:
        s.rect(22, 6, 24, 12, hexc("d8d2c0"))
        s.rect(21, 1, 28, 6, hexc("b08f66"))
        s.rect(22, 2, 27, 5, hexc("f2f2ee"))
    else:
        s.rect(22, 13, 24, 17, hexc("d8d2c0"))
        s.rect(25, 12, 29, 19, hexc("b08f66"))
        s.rect(26, 13, 28, 18, hexc("f2f2ee"))
    return s.done(rim=hexc("ffd34d"))


def cable_crawler(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("26304d"), hexc("1c2438"), hexc("1a2030"), hexc("141824"), hexc("0e1018"))
    for y in (14, 17, 20):
        s.rect(10, y, 21, y, hexc("36436b"))
    disc(s.img, 16, 7, 4.5, hexc("2c3a5c"))
    s.dot(14, 7, hexc("63f08a"))
    s.dot(18, 7, hexc("63f08a"))
    if windup:
        s.rect(22, 4, 25, 12, hexc("26304d"))
        s.rect(24, 0, 25, 4, hexc("36436b"))
    else:
        s.rect(22, 13, 24, 18, hexc("26304d"))
    return s.done(rim=hexc("5fb4ff"))


def rack_mount_revenant(windup=False):
    s = Spr(32, 32, 16, 29)
    s.rect(12, 22, 14, 27, hexc("2c3038"))
    s.rect(17, 22, 19, 27, hexc("242830"))
    s.rect(11, 28, 14, 28, hexc("14161c"))
    s.rect(17, 28, 20, 28, hexc("14161c"))
    # server-rack torso: slots and LEDs
    s.rect(10, 10, 21, 22, hexc("3c424c"))
    for y in (12, 15, 18):
        s.rect(11, y, 20, y, hexc("1c2028"))
        s.dot(12, y + 1, hexc("63f08a"))
        s.dot(19, y + 1, hexc("ff5a4f"))
    s.rect(12, 2, 20, 9, hexc("2c3038"))
    s.rect(13, 3, 19, 8, hexc("0b2228"))
    s.dot(14, 6, hexc("5ff0ff"))
    s.dot(18, 6, hexc("5ff0ff"))
    if windup:
        s.rect(22, 6, 25, 14, hexc("3c424c"))
        s.rect(23, 2, 26, 6, hexc("ffb45e"))
    else:
        s.rect(22, 13, 24, 18, hexc("3c424c"))
    return s.done(rim=hexc("5ff0ff"))


def load_balancer(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("6e7890"), hexc("565f74"), hexc("3a3e48"), hexc("2c3038"), hexc("1c1c20"))
    s.rect(15, 12, 16, 19, hexc("c9a24a"))
    disc(s.img, 16, 7, 4.5, hexc("c8c0b0"))
    s.dot(14, 7, hexc("2a2a30"))
    s.dot(18, 7, hexc("2a2a30"))
    # the split: a seam down the middle
    for y in range(12, 22):
        s.dot(15, y, hexc("14161c"))
    if windup:
        s.rect(22, 6, 24, 12, hexc("6e7890"))
        s.rect(23, 2, 27, 6, hexc("b08f66"))
    else:
        s.rect(22, 13, 24, 18, hexc("6e7890"))
    return s.done(rim=hexc("c9a24a"))


def focus_group(windup=False):
    s = Spr(32, 32, 16, 29)
    # three heads on one robe: a choir
    s.rect(10, 12, 21, 24, hexc("4a2c5c"))
    s.rect(9, 16, 22, 22, hexc("3a2048"))
    for cx in (11, 16, 21):
        disc(s.img, cx, 7, 3.5, hexc("e6d3c0"))
        s.dot(cx - 1, 7, hexc("2a2a30"))
        s.dot(cx + 1, 7, hexc("2a2a30"))
    s.rect(12, 24, 19, 27, hexc("2c1c38"))
    if windup:
        s.rect(22, 4, 25, 12, hexc("4a2c5c"))
        s.dot(24, 2, hexc("ffd34d"))
    else:
        s.rect(22, 13, 24, 18, hexc("4a2c5c"))
    return s.done(rim=hexc("c8c8ff"))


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


def brand_safety_officer(windup=False):
    s = Spr(32, 32, 16, 29)
    sk = _base(s, hexc("1c1c20"), hexc("101014"), hexc("14141a"), hexc("0e0e12"), hexc("0a0a0c"))
    s.rect(15, 12, 16, 19, hexc("f2f2ee"))
    # redacted head: a black bar where the face goes
    s.rect(11, 2, 21, 9, hexc("2a2a30"))
    s.rect(12, 4, 20, 7, hexc("0a0a0c"))
    s.dot(13, 5, hexc("ff5a4f"))
    s.dot(19, 5, hexc("ff5a4f"))
    if windup:
        s.rect(22, 6, 24, 12, hexc("1c1c20"))
        s.rect(21, 1, 28, 6, hexc("0a0a0c"))
        s.rect(22, 2, 27, 5, hexc("f2f2ee"))
    else:
        s.rect(22, 13, 24, 18, hexc("1c1c20"))
    return s.done(rim=hexc("ff5a4f"))


ENEMY_CONCEPTS = {
    "pallet_pusher": pallet_pusher, "shrink_wrap_spectre": shrink_wrap_spectre,
    "logistics_coordinator": logistics_coordinator, "compliance_officer": compliance_officer,
    "cable_crawler": cable_crawler, "rack_mount_revenant": rack_mount_revenant,
    "load_balancer": load_balancer, "focus_group": focus_group,
    "filing_clerk": filing_clerk, "notary": notary, "brand_safety_officer": brand_safety_officer,
}


def main():
    # Enemy concept sheet: every new enemy, idle and wind-up, on one board.
    sheet = Image.new("RGBA", (11 * 40, 2 * 44), (16, 18, 26, 255))
    d = ImageDraw.Draw(sheet)
    f = cb.font("bahnschrift.ttf", 9)
    for i, (name, make) in enumerate(ENEMY_CONCEPTS.items()):
        for row, wind in ((0, False), (1, True)):
            img = make(wind).img
            sheet.alpha_composite(img, (i * 40 + 4, row * 44 + 2))
        d.text((i * 40, 2 * 44 - 12), name.replace("_", " "), font=f, fill=(230, 230, 235))
    sheet.save(os.path.join(OUT, "enemy_concepts.png"), optimize=True)
    print("wrote enemy_concepts")

    # Biome boards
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