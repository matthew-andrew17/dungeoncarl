#!/usr/bin/env python3
"""Title screen key art ("Prime Time", picked 2026-12-08): a contestant at bay in the Sewers under one work
lamp, interns closing in, and the gold DUNGEON CRAWLER logo.

Built from the shipped sprite sheets and Sewers tiles at the game's native 640x360, so the pixel grid is
the real one. It writes, under game/assets/title/:
  backdrop.png  the lit Sewers set (floor, walls, dithered lamp light), no actors, no logo
  hero.png      the contestant with a raised sword, 3x, outlined
  logo.png      the logo (two words, gold ramp, coloured outline, drop shadow)
and game/assets/title/title_art_meta.gd (TitleArtMeta): where the hero, the interns and the lamp go, and how
lit each intern is, for ui/title_backdrop.gd (which animates them and flickers the lamp).

Run it on its own (`py art\\title_art.py` from the repo root) or through make_slice.py, which calls build()
last, after the sheets it reads are written. Pillow + numpy.
"""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
SPR = os.path.join(GAME, "assets", "sprites")
TIL = os.path.join(GAME, "assets", "tiles")
FNT = os.path.join(GAME, "assets", "fonts")
OUT = os.path.join(GAME, "assets", "title")
W, H = 640, 360

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
SHEET_ROWS = {"contestant": 14}
DARK = (6, 14, 18)
OUTLINE = (24, 20, 36, 255)

# The set: iso origin of the floor island, the lamp and the hero (feet). Shared with the meta.
ORIGIN = (420, 46)
LAMP = (470, 0)
HERO = (470, 206)
LIGHT_CENTRE = (470, 178)
LIGHT_RADII = (170, 110)
# The title screen's info panel starts here (bottom right): actors stand above it.
PANEL_TOP = 222
# Interns around the hero: sheet, feet, mirrored (faces left), animation.
INTERNS = [
    ("unpaid_intern", (330, 146), False, "windup"),
    ("sewer_spitter", (392, 128), False, "windup"),
    ("rehired_intern", (562, 132), True, "windup"),
    ("unpaid_intern", (612, 168), True, "idle"),
    ("unpaid_intern", (300, 200), False, "windup"),
    ("sewer_spitter", (548, 214), True, "windup"),
    ("rehired_intern", (392, 214), False, "idle"),
]


def _frame(name: str, row: int, col: int) -> Image.Image:
    im = Image.open(os.path.join(SPR, name + ".png")).convert("RGBA")
    rows = SHEET_ROWS.get(name, 12)
    fw, fh = im.size[0] // 6, im.size[1] // rows
    return im.crop((col * fw, row * fh, (col + 1) * fw, (row + 1) * fh))


def _up(img: Image.Image, k: int) -> Image.Image:
    return img.resize((img.size[0] * k, img.size[1] * k), Image.NEAREST)


def _pad(img: Image.Image, p: int) -> Image.Image:
    c = Image.new("RGBA", (img.size[0] + 2 * p, img.size[1] + 2 * p))
    c.alpha_composite(img, (p, p))
    return c


def _outline(img: Image.Image, color, width: int = 1) -> Image.Image:
    a = np.array(img.split()[3]) > 0
    m = a.copy()
    for _ in range(width):
        n = m.copy()
        n[1:, :] |= m[:-1, :]; n[:-1, :] |= m[1:, :]; n[:, 1:] |= m[:, :-1]; n[:, :-1] |= m[:, 1:]
        m = n
    out = np.array(img).copy()
    out[m & ~a] = color
    return Image.fromarray(out)


def _silhouette(img: Image.Image, rgb) -> Image.Image:
    a = np.array(img).copy()
    a[..., :3] = rgb
    return Image.fromarray(a)


def _text_mask(text: str, font: str, size: int, spacing: int = 0) -> Image.Image:
    f = ImageFont.truetype(os.path.join(FNT, font), size)
    asc, desc = f.getmetrics()
    width = int(sum(round(f.getlength(ch)) + spacing for ch in text))
    m = Image.new("L", (width + 4, asc + desc + 4), 0)
    d = ImageDraw.Draw(m)
    d.fontmode = "1"  # no anti-aliasing: hard pixels
    x = 2
    for ch in text:
        d.text((x, 2), ch, font=f, fill=255)
        x += int(round(f.getlength(ch))) + spacing
    return m.crop(m.getbbox())


def _ramp_fill(mask: Image.Image, stops) -> Image.Image:
    w, h = mask.size
    a = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        a[y, :, :3] = stops[min(len(stops) - 1, y * len(stops) // h)]
    a[..., 3] = np.array(mask)
    return Image.fromarray(a)


def _dgrad(top, bottom, bands: int) -> Image.Image:
    yy = np.mgrid[0:H, 0:W][0]
    b = np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W]
    t = np.clip(np.floor(yy / (H - 1) * bands + b) / bands, 0, 1)[..., None]
    rgb = np.array(top) * (1 - t) + np.array(bottom) * t
    return Image.fromarray(np.dstack([rgb, np.full((H, W), 255)]).astype(np.uint8))


def _radial(cx, cy, rx, ry, power=1.0):
    yy, xx = np.mgrid[0:H, 0:W]
    d = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)
    return np.clip(1 - d, 0, 1) ** power


def light_map() -> np.ndarray:
    """How lit each pixel of the set is (0..1): the lamp pool, a faint spill near the lamp, and the left third
    darkened for the logo and the menu."""
    pool = _radial(*LIGHT_CENTRE, *LIGHT_RADII, 0.8)
    spill = _radial(LAMP[0] + 90, 30, 120, 60, 1.5) * 0.5
    light = np.clip(np.maximum(pool, spill) * 1.4, 0, 1)
    left = np.clip((np.mgrid[0:H, 0:W][1] - 40) / 230, 0, 1)
    return np.clip(light, 0.3, 1) * np.clip(left, 0.15, 1)


def _dither_light(canvas: Image.Image, light: np.ndarray, levels: int = 6) -> Image.Image:
    a = np.array(canvas).astype(float)
    b = np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W]
    q = np.clip(np.floor(light * (levels - 1) + b) / (levels - 1), 0, 1)[..., None]
    a[..., :3] = a[..., :3] * q + np.array(DARK) * (1 - q)
    return Image.fromarray(a.clip(0, 255).astype(np.uint8))


def _tile(idx: int) -> Image.Image:
    im = Image.open(os.path.join(TIL, "sewers.png")).convert("RGBA")
    return im.crop((idx * 32, 0, idx * 32 + 32, 16 if idx < 4 else 40))


def _iso(i: int, j: int):
    return ORIGIN[0] + (i - j) * 16, ORIGIN[1] + (i + j) * 8


def backdrop() -> Image.Image:
    rng = random.Random(3)
    c = _dgrad((14, 26, 34), (10, 16, 20), 6)
    cells = {(i, j) for i in range(-2, 9) for j in range(-6, 8) if abs(i - 3) + abs(j - 1) < 10}
    walls = [(i, -7, 4 + rng.choice([0, 2, 3, 4, 6])) for i in range(-2, 9)] + \
            [(-3, j, 4 + rng.choice([0, 2, 5, 6])) for j in range(-6, 8)]
    floors = [_tile(k) for k in range(3)]
    for (i, j) in sorted(cells, key=lambda p: p[0] + p[1]):
        x, y = _iso(i, j)
        c.alpha_composite(floors[rng.randrange(3)], (x - 16, y))
    for (i, j, k) in sorted(walls, key=lambda p: p[0] + p[1]):
        x, y = _iso(i, j)
        c.alpha_composite(_tile(k), (x - 16, y - 24))
    return _dither_light(c, light_map())


def _sword(length: int = 15) -> Image.Image:
    im = Image.new("RGBA", (5, length + 6))
    d = ImageDraw.Draw(im)
    d.line([(1, 1), (1, length)], fill=(150, 160, 180))
    d.line([(2, 0), (2, length)], fill=(226, 232, 240))
    d.point((2, 0), fill=(255, 255, 255))
    d.line([(0, length + 1), (4, length + 1)], fill=(212, 160, 40))
    d.line([(2, length + 2), (2, length + 4)], fill=(120, 72, 40))
    d.point((2, length + 5), fill=(212, 160, 40))
    return im


def hero() -> Image.Image:
    """Attack frame 0 (sword up) with a plain sword in the front hand, outlined, at 3x. The game draws
    weapons in WeaponArt; this one is painted here so the art is a single still."""
    c = Image.new("RGBA", (40, 44))
    c.alpha_composite(_frame("contestant", 2, 0), (4, 12))
    # attack frame 0: front hand at (0, -22) from the feet (16, 29) -> (16, 7) in the frame
    c.alpha_composite(_sword(), (4 + 16 - 2, 12 + 7 - 17))
    return _up(_outline(c, OUTLINE), 3)


def logo() -> Image.Image:
    words = []
    for word in ["DUNGEON", "CRAWLER"]:
        m = _text_mask(word, "BebasNeue-Regular.ttf", 48, 2)
        body = _ramp_fill(m, [(255, 244, 190), (255, 214, 90), (246, 176, 52), (224, 128, 40), (190, 84, 36)])
        body = _outline(_pad(body, 3), (92, 30, 40, 255))
        words.append(_outline(body, (34, 14, 30, 255)))
    step, indent, shadow = 44, 10, (3, 4)
    w = max(words[0].size[0], words[1].size[0] + indent) + shadow[0]
    h = step + words[1].size[1] + shadow[1]
    out = Image.new("RGBA", (w, h))
    for k, body in enumerate(words):
        pos = (indent * k, step * k)
        out.alpha_composite(_silhouette(body, (20, 8, 24)), (pos[0] + shadow[0], pos[1] + shadow[1]))
        out.alpha_composite(body, pos)
    return out


def _light_at(light: np.ndarray, x: int, y: int) -> float:
    return float(light[min(H - 1, max(0, y - 10)), min(W - 1, max(0, x))])


def _meta(light: np.ndarray, hero_img: Image.Image, logo_img: Image.Image) -> str:
    rows = []
    for (sheet, (x, y), mirrored, anim) in INTERNS:
        lit = round(max(0.5, _light_at(light, x, y)), 2)
        rows.append(f'\t{{"sheet": &"{sheet}", "feet": Vector2({x}, {y}), "mirrored": {str(mirrored).lower()}, '
                    f'"anim": &"{anim}", "light": {lit}}},')
    return "\n".join([
        "class_name TitleArtMeta",
        "## GENERATED by art/title_art.py: do not edit by hand. The title key art: the baked backdrop, the hero",
        "## and logo stills, and where TitleBackdrop puts the interns (feet, facing, animation, how lit).",
        "",
        'const BACKDROP := "res://assets/title/backdrop.png"',
        'const HERO := "res://assets/title/hero.png"',
        'const LOGO := "res://assets/title/logo.png"',
        f"const HERO_FEET := Vector2({HERO[0]}, {HERO[1]})",
        f"const HERO_SIZE := Vector2i({hero_img.size[0]}, {hero_img.size[1]})",
        f"const LOGO_SIZE := Vector2i({logo_img.size[0]}, {logo_img.size[1]})",
        f"const LAMP := Vector2({LAMP[0]}, {LAMP[1]})",
        "## TitleScreen's info panel starts at this y (bottom right); the art keeps its actors above it.",
        f"const PANEL_TOP := {PANEL_TOP}.0",
        "## Interns are drawn at this scale (the hero is baked at 3x).",
        "const INTERN_SCALE := 2",
        "const INTERNS := [",
        *rows,
        "]",
        "",
    ])


def build() -> None:
    os.makedirs(OUT, exist_ok=True)
    light = light_map()
    bd = backdrop()
    bd.convert("RGB").save(os.path.join(OUT, "backdrop.png"))
    h = hero()
    # trim to the painted pixels so the feet sit on the bottom edge
    h = h.crop(h.getbbox())
    h.save(os.path.join(OUT, "hero.png"))
    lg = logo()
    lg.save(os.path.join(OUT, "logo.png"))
    with open(os.path.join(OUT, "title_art_meta.gd"), "w", newline="\n") as f:
        f.write(_meta(light, h, lg))
    print("title art: backdrop %s, hero %s, logo %s" % (bd.size, h.size, lg.size))


if __name__ == "__main__":
    build()
