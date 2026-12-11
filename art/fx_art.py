"""Pre-rendered ground effects (docs/ART_DIRECTION.md "Pipeline").

    py art/fx_art.py            (also run by make_slice.py)

Output: game/assets/sprites/pools.png, the liquid pools left by puddle spitters' globs and other
non-fire zones (SkillZone). Drawing them in code every frame cost more than the rest of the frame once a
crowd of spitters had a few dozen pools down, so the pool is painted here once and the game only
scales, tints and fades it.

Layout (keep in sync with SkillZone's POOL_* constants): POOL_VARIANTS splat shapes, three rows each
(row 3v: the damp stain, column 0 only; row 3v+1: the liquid body; row 3v+2: the white sheen), and
POOL_FRAMES columns of the surface wobble, one loop. Frames are FW x FH with the pool's centre at
(FW/2, FH/2); a pool of radius 1.0 is R px across its long half-axis, squashed to the isometric floor.

The stain and body are greyscale and tinted by the pool's colour in game (multiply: grey 0.45 is
color.darkened(0.55), the old deep stain; 0.85 the body), the sheen is white (meniscus on the near
edge, glints, the lighter surface) because a multiply can't lighten.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES = os.path.join(ROOT, "game", "assets", "sprites")

POOL_VARIANTS = 4
POOL_FRAMES = 8
FW, FH = 64, 40
R = 24.0
SQUASH = 0.6
POINTS = 28


def _shape(rng: random.Random) -> tuple[list[float], list[float]]:
    """A ragged outline: a few overlaid waves (radius factors per point) and per-point wobble phases."""
    waves = [(2 + w * 2 + rng.randrange(2), rng.random() * math.tau) for w in range(3)]
    radii, phases = [], []
    for k in range(POINTS):
        a = math.tau * k / POINTS
        radii.append(1.0 + sum((0.09 / (1.0 + w * 0.6)) * math.sin(a * f + p) for w, (f, p) in enumerate(waves)))
        phases.append(rng.random() * math.tau)
    return radii, phases


def _outline_r(radii, phases, scale, wobble, t, ang):
    """Outline radius (px, before the squash) at an angle, interpolated between the points."""
    u = (ang % math.tau) / math.tau * POINTS
    k0 = int(u) % POINTS
    k1 = (k0 + 1) % POINTS
    f = u - int(u)
    r0 = radii[k0] + wobble * math.sin(t + phases[k0])
    r1 = radii[k1] + wobble * math.sin(t + phases[k1])
    return R * scale * (r0 * (1.0 - f) + r1 * f)


def _inside(radii, phases, scale, wobble, t, x, y) -> float:
    """> 0 inside the outline: how far in (px)."""
    dx, dy = x + 0.5 - FW / 2, (y + 0.5 - FH / 2) / SQUASH
    d = math.hypot(dx, dy)
    return _outline_r(radii, phases, scale, wobble, t, math.atan2(dy, dx)) - d


def _put(img, x, y, rgba):
    """Source-over a pixel."""
    r, g, b, a = rgba
    pr, pg, pb, pa = img.getpixel((x, y))
    na = a / 255.0 + pa / 255.0 * (1.0 - a / 255.0)
    if na <= 0:
        return
    k = (a / 255.0) / na
    img.putpixel((x, y), (round(r * k + pr * (1 - k)), round(g * k + pg * (1 - k)), round(b * k + pb * (1 - k)), round(na * 255)))


def _frame_layers(radii, phases, f: int) -> tuple[Image.Image, Image.Image]:
    t = math.tau * f / POOL_FRAMES
    body = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    sheen = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    grey = lambda v, a: (round(255 * v), round(255 * v), round(255 * v), round(255 * a))
    for y in range(FH):
        for x in range(FW):
            edge = _inside(radii, phases, 1.0, 0.025, t, x, y)
            if edge <= 0:
                continue
            core = _inside(radii, phases, 0.72, 0.035, t, x, y)
            if core > 0:
                body.putpixel((x, y), grey(1.0, 0.77))
                sheen.putpixel((x, y), (255, 255, 255, 30))
            else:
                body.putpixel((x, y), grey(0.85, 0.65))
            if edge <= 1.2:
                # Meniscus: a dark rim on the far (upper) edge, a bright one on the near edge.
                if y < FH / 2:
                    body.putpixel((x, y), grey(0.45, 0.85))
                else:
                    sheen.putpixel((x, y), (255, 255, 255, 128))
    # Glints: two small sheens that drift with the wobble.
    for g in range(2):
        cx = FW / 2 + (-0.3 + 0.18 * g) * R + math.sin(t + g * 2.0) * R * 0.06
        cy = FH / 2 + (-0.25 + 0.3 * g) * R * SQUASH + math.cos(t + g) * SQUASH * R * 0.06
        gw = R * (0.22 - 0.08 * g)
        rot = -0.25
        for y in range(FH):
            for x in range(FW):
                dx, dy = x + 0.5 - cx, y + 0.5 - cy
                ux = dx * math.cos(rot) + dy * math.sin(rot)
                uy = -dx * math.sin(rot) + dy * math.cos(rot)
                if (ux / gw) ** 2 + (uy / (gw * 0.35)) ** 2 <= 1.0 and _inside(radii, phases, 1.0, 0.025, t, x, y) > 1:
                    _put(sheen, x, y, (255, 255, 255, round(255 * (0.22 - 0.07 * g))))
    return body, sheen


def _stain(radii, phases) -> Image.Image:
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    for y in range(FH):
        for x in range(FW):
            if _inside(radii, phases, 1.04, 0.0, 0.0, x, y) > 0:
                img.putpixel((x, y), (115, 115, 115, 255))
    return img


def build(out_dir: str = SPRITES) -> str:
    sheet = Image.new("RGBA", (FW * POOL_FRAMES, FH * 3 * POOL_VARIANTS), (0, 0, 0, 0))
    rng = random.Random(1307)
    for v in range(POOL_VARIANTS):
        radii, phases = _shape(rng)
        sheet.paste(_stain(radii, phases), (0, FH * 3 * v))
        for f in range(POOL_FRAMES):
            body, sheen = _frame_layers(radii, phases, f)
            sheet.paste(body, (FW * f, FH * (3 * v + 1)))
            sheet.paste(sheen, (FW * f, FH * (3 * v + 2)))
    path = os.path.join(out_dir, "pools.png")
    sheet.save(path)
    return path


if __name__ == "__main__":
    print("ok:", build())
