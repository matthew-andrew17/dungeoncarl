"""Enemy sprite sheets for the later biomes (docs/ART_DIRECTION.md "Enemies"), called by make_slice.py.

One parametric humanoid rig, dressed per enemy: a costume (torso, head, legs or skirt, props) and an
attack style that picks the wind-up and strike poses. Everything is drawn in "units" of the 32 px
contestant frame and rendered at the enemy's own size, k = body_radius / 6, so a Middle Manager (radius
8) is painted natively at 43 px and a boss (radius 14) at 75 px, never scaled up in game. Bosses get
finer detail by drawing at fractions of a unit.

Each sheet has the animations EnemyBase plays: idle, run, windup, attack, hurt, death; front and back
views facing right (the game mirrors them).
"""
from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw

import make_slice as ms
from make_slice import hexc, mix, scale

UNIT = 32
EYE = hexc("1d1626")
WHITE = hexc("f4f2ec")
GOLD, GOLD_LO = hexc("d4af37"), hexc("9c7c22")
PAPER, PAPER_LO = hexc("f2f0e8"), hexc("c9c4b6")
STEEL, STEEL_HI = hexc("b8bec8"), hexc("eef0f4")


def lo(c, k=0.72):
    return scale(c, k)


def hi(c, t=0.3):
    return mix(c, (255, 255, 255), t)


# --- Canvas in units -------------------------------------------------------------------------------

class Cv:
    """A frame drawn in 32-unit coordinates and rendered at k pixels per unit."""

    def __init__(self, k: float, top: float = 0.0):
        """top: headroom in units above unit 0 (tall bosses), which makes the frame taller."""
        self.k = k
        self.top = top
        self.size = math.ceil(UNIT * k - 1e-6)
        self.h = math.ceil((UNIT + top) * k - 1e-6)
        self.img = Image.new("RGBA", (self.size, self.h), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.img)

    def p(self, x: float, y: float) -> tuple[float, float]:
        return ((x + 0.5) * self.k - 0.5, (y + self.top + 0.5) * self.k - 0.5)

    def anchor(self, x: float, y: float) -> tuple[int, int]:
        """The pixel at the lower right of unit (x, y): hand anchors."""
        return (round((x + 1) * self.k), round((y + self.top + 1) * self.k))

    def rect(self, x0, y0, x1, y1, col):
        k = self.k
        y0, y1 = y0 + self.top, y1 + self.top
        a, b = math.floor(x0 * k + 1e-6), math.floor(y0 * k + 1e-6)
        c, d = math.ceil((x1 + 1) * k - 1e-6) - 1, math.ceil((y1 + 1) * k - 1e-6) - 1
        if c >= a and d >= b:
            self.draw.rectangle([a, b, c, d], fill=col + (255,))

    def dot(self, x, y, col):
        self.rect(x, y, x, y, col)

    def px(self, x, y, col):
        """One real pixel at a unit position: fine detail on big sprites."""
        X, Y = math.floor(x * self.k + 1e-6), math.floor((y + self.top) * self.k + 1e-6)
        if 0 <= X < self.size and 0 <= Y < self.h:
            self.img.putpixel((X, Y), col + (255,))

    def disc(self, cx, cy, r, col, ry=None):
        ry = r if ry is None else ry
        pcx, pcy = self.p(cx, cy)
        rx, rry = r * self.k, ry * self.k
        for y in range(int(pcy - rry - 2), int(pcy + rry + 3)):
            for x in range(int(pcx - rx - 2), int(pcx + rx + 3)):
                if ((x - pcx) / max(rx, 0.01)) ** 2 + ((y - pcy) / max(rry, 0.01)) ** 2 <= 1.0:
                    if 0 <= x < self.size and 0 <= y < self.h:
                        self.img.putpixel((x, y), col + (255,))

    def blk(self, x, y, w: int, h: int, col):
        """A block of w x h real pixels at a unit position (faces stay crisp at every size)."""
        X, Y = math.floor(x * self.k + 1e-6), math.floor((y + self.top) * self.k + 1e-6)
        self.draw.rectangle([X, Y, X + w - 1, Y + h - 1], fill=col + (255,))

    def poly(self, pts, col):
        self.draw.polygon([self.p(x, y) for x, y in pts], fill=col + (255,))

    def line(self, p0, p1, col, w: float = 2.0):
        (x0, y0), (x1, y1) = self.p(*p0), self.p(*p1)
        bw = max(1, round(w * self.k))
        steps = max(int(max(abs(x1 - x0), abs(y1 - y0))), 1)
        for i in range(steps + 1):
            x = round(x0 + (x1 - x0) * i / steps)
            y = round(y0 + (y1 - y0) * i / steps)
            self.draw.rectangle([x, y, x + bw - 1, y + bw - 1], fill=col + (255,))


# --- The rig ---------------------------------------------------------------------------------------

class Body:
    """Where the parts of one pose sit, in units (facing right, feet at y 28)."""

    def __init__(self, spec: dict, pose: dict):
        self.bob = pose.get("bob", 0)
        self.lean = pose.get("lean", 0)
        self.bow = pose.get("bow", 0)
        tall = spec.get("tall", 0)
        wide = spec.get("wide", 0)
        # Longer legs: everything above the hips moves up (bosses: see the volume pass).
        leg = spec.get("leg", 2 if spec["k"] >= 2 else 0)
        self.bob -= leg
        self.hip = 22 + self.bob
        shift = self.lean + self.bow // 2
        self.x0, self.x1 = 10 - wide + shift, 21 + wide + shift
        self.y0 = 12 + self.bob - tall + self.bow // 2
        self.y1 = 21 + self.bob
        self.head = (16 + self.lean + pose.get("head_dx", 0) + int(self.bow * 1.5),
                     7 + self.bob - tall + self.bow + pose.get("head_dy", 0))
        self.sh_front = (self.x1 - 1, self.y0 + 1)
        self.sh_back = (self.x0 + 0.5, self.y0 + 1)
        h = pose.get("hand", (22, 19))
        b = pose.get("back_hand", (9, 19))
        self.hand = (h[0] + self.lean, h[1] + self.bob + leg // 2)
        self.back_hand = (b[0] + self.lean, b[1] + self.bob + leg // 2)
        if leg and wide:
            # Bosses hold a hand that would hang inside a wide body clear of it, so the arms read.
            hx, hy = self.hand
            if self.x1 - wide - 1 <= hx < self.x1 + 1 and hy > self.y0 + 3:
                self.hand = (self.x1 + 1, hy)
            bx, by = self.back_hand
            if self.x0 - 1 < bx <= self.x0 + wide + 1 and by > self.y0 + 3:
                self.back_hand = (self.x0 - 1, by)
        self.legs = pose.get("legs", (0, 0, 0, 0))
        self.aim = pose.get("aim", (1.0, 0.5))
        self.hem = pose.get("hem", 0)
        self.mood = pose.get("mood", "")


def figure(spec: dict, view: str, pose: dict) -> tuple[Image.Image, tuple[int, int]]:
    c = Cv(spec["k"], headroom(spec))
    b = Body(spec, pose)
    front = view == "front"
    sleeve = spec["sleeve"]
    skin = spec.get("hand_col", spec["skin"])
    arm_w = spec.get("arm_w", 2.0)

    volume = spec.get("volume", spec["k"] >= 2)

    def arm(sh, hd, col, hand_col):
        def draw(cv):
            if volume:
                # A sleeve with a seam line round it, so it reads against a jacket of the same cloth,
                # and a rounded hand with a thumb instead of a block.
                cv.line((sh[0] - 0.3, sh[1] - 0.3), (hd[0] - 0.3, hd[1] - 0.3), lo(col, 0.55), arm_w + 0.6)
                cv.line(sh, hd, col, arm_w)
                cv.disc(hd[0] + 0.6, hd[1] + 1.6, 1.25, lo(hand_col, 0.8))
                cv.disc(hd[0] + 0.4, hd[1] + 1.4, 1.0, hand_col)
                cv.disc(hd[0] + 1.6, hd[1] + 0.9, 0.5, hand_col)
            else:
                cv.line(sh, hd, col, arm_w)
                cv.rect(hd[0], hd[1] + 1, hd[0] + 1, hd[1] + 2, hand_col)
        return draw

    def part(key):
        fn = spec.get(key)
        return (lambda cv: fn(cv, b, front)) if fn else None

    # The parts back to front: (kind, draw). Kinds matter only to the volume pass below.
    if front:
        steps = [("arm", arm(b.sh_back, b.back_hand, lo(sleeve), lo(skin, 0.85))), ("prop", part("back_prop")),
                 ("legs", lambda cv: legs(cv, spec, b)), ("torso", part("torso")), ("head", part("head")),
                 ("prop", part("prop")), ("arm", arm(b.sh_front, b.hand, sleeve, skin)), ("prop", part("grip"))]
    else:
        steps = [("prop", part("prop")), ("arm", arm(b.sh_front, b.hand, lo(sleeve), lo(skin, 0.85))),
                 ("prop", part("back_prop")), ("arm", arm(b.sh_back, b.back_hand, lo(sleeve), lo(skin, 0.85))),
                 ("legs", lambda cv: legs(cv, spec, b)), ("torso", part("torso")), ("head", part("head"))]
    steps = [(kind, fn) for kind, fn in steps if fn]
    if volume:
        volume_figure(c, b, steps, spec.get("head_scale", HEAD_SCALE), spec["legs"][0] == "trousers")
    else:
        for _, fn in steps:
            fn(c)
    return c.img, c.anchor(*b.hand)


# --- The volume pass (bosses) ----------------------------------------------------------------------
# Flat cut-out shapes read as paper dolls at boss size. Bosses paint each part on its own layer and
# light it from the upper left: a rim light on the lit edges, a core shadow and a darker band on the
# far edges (from a blurred silhouette's slope), so heads read round and sleeves read as tubes. Each
# part casts a soft contact shadow onto the parts behind it, and the head is drawn smaller than the
# rig's default (HEAD_SCALE), on the neck, so a boss is about 3.5 heads tall instead of 2.8.

HEAD_SCALE = 0.84
LIGHT = (-0.55, -0.83)


def volume_figure(c: Cv, b: Body, steps, head_scale: float, taper: bool):
    k = c.k
    for kind, fn in steps:
        layer = Cv(k, c.top)
        if kind == "head":
            # Drawn at a smaller scale and pinned at the chin, so the neck and collar stay put.
            small = Cv(k * head_scale, c.top / head_scale + 2)
            fn(small)
            ax, ay = b.head[0], b.head[1] + 4
            fx, fy = layer.p(ax, ay)
            sx, sy = small.p(ax, ay)
            layer.img.alpha_composite(small.img, (round(fx - sx), round(fy - sy)))
        else:
            fn(layer)
        if layer.img.getbbox() is None:
            continue
        if kind == "torso":
            round_shoulders(layer.img, k, taper)
        if kind != "head" or k >= 2:
            # (Small heads keep flat faces: at 1 px per unit the slope shading muddies the features.)
            shade_layer(layer.img, k, soft=kind == "prop")
        cast_shadow(c.img, layer.img, k)
        c.img.alpha_composite(layer.img)


def round_shoulders(img: Image.Image, k: float, taper: bool):
    """Clips the torso layer's two top corners to a curve: shoulders, not a box. With taper, the
    sides also narrow towards the waist."""
    x0, y0, x1, y1 = img.getbbox()
    r = max(2, round(1.6 * k))
    px = img.load()
    if taper:
        start = y0 + (y1 - y0) * 0.45
        for y in range(int(start), y1):
            cut = round((y - start) / max(1.0, y1 - start) * 0.9 * k)
            for i in range(cut):
                px[x0 + i, y] = (0, 0, 0, 0)
                px[x1 - 1 - i, y] = (0, 0, 0, 0)
    for dy in range(r):
        for dx in range(r):
            if (r - dx - 0.5) ** 2 + (r - dy - 0.5) ** 2 > r * r:
                for x in (x0 + dx, x1 - 1 - dx):
                    px[x, y0 + dy] = (0, 0, 0, 0)


def shade_layer(img: Image.Image, k: float, soft: bool = False):
    from PIL import ImageFilter
    w, h = img.size
    alpha = img.getchannel("A")
    radius = max(1.5, 1.25 * k)
    blur = alpha.filter(ImageFilter.GaussianBlur(radius))
    a, bl = alpha.tobytes(), blur.tobytes()
    px = img.load()
    norm = 255.0 / (2.2 * radius)
    lx, ly = LIGHT
    for y in range(h):
        row = y * w
        for x in range(w):
            if a[row + x] < 128:
                continue
            gx = (bl[row + min(x + 1, w - 1)] - bl[row + max(x - 1, 0)]) * 0.5
            gy = (bl[min(y + 1, h - 1) * w + x] - bl[max(y - 1, 0) * w + x]) * 0.5
            t = -(gx * lx + gy * ly) / norm      # > 0: the surface faces the light
            r, g, bb, al = px[x, y]
            if soft:
                t *= 0.6
            if t < -0.42:
                f = 0.72
            elif t < -0.14:
                f = 0.86
            elif t > 0.34:
                f = -0.16
            else:
                continue
            if f > 0:
                # Shadows lean cool, so dark cloth doesn't go muddy.
                px[x, y] = (round(r * f * 0.97), round(g * f * 0.98), min(255, round(bb * f * 1.04 + 2)), al)
            else:
                px[x, y] = (round(r + (255 - r) * -f), round(g + (250 - g) * -f), round(bb + (235 - bb) * -f), al)


def cast_shadow(under: Image.Image, layer: Image.Image, k: float):
    """Darkens what is already painted just below and right of the new layer's silhouette."""
    from PIL import ImageChops
    d = max(1, round(0.45 * k))
    shifted = ImageChops.offset(layer.getchannel("A"), d, d)
    mask = ImageChops.darker(shifted, under.getchannel("A")).point(lambda v: v * 0.32)
    shadow = Image.new("RGBA", under.size, (20, 14, 34, 0))
    shadow.putalpha(mask)
    under.alpha_composite(shadow)


def legs(c: Cv, spec: dict, b: Body):
    kind = spec["legs"][0]
    fdx, flift, bdx, blift = b.legs
    if kind == "trousers":
        col, shoe = spec["legs"][1], spec["shoes"]
        for (lx, dx, lift, shade) in ((12, bdx, blift, 0.75), (17, fdx, flift, 1.0)):
            x = lx + dx
            c.rect(x, b.hip, x + 2, 27 - lift, scale(col, shade))
            c.rect(x, b.hip, x, 27 - lift, scale(col, shade * 0.8))
            c.rect(x, 28 - lift, x + 3, 28 - lift, scale(shoe, shade))
            if spec.get("shoe_glint"):
                c.dot(x + 2, 28 - lift, spec["shoe_glint"])
    else:  # a skirt or robe down to the floor; the hem sways when walking
        col = spec["legs"][1]
        flare = spec["legs"][2] if len(spec["legs"]) > 2 else 2
        top = b.hip - 3
        sway = b.hem
        x0, x1 = b.x0 + 1, b.x1 - 1
        c.poly([(x0, top), (x1, top), (x1 + flare + sway, 28), (x0 - flare + sway, 28)], col)
        c.poly([(x1 - 3, top), (x1, top), (x1 + flare + sway, 28), (x1 - 2 + sway, 28)], lo(col, 0.78))
        c.line((x0 + 2, top + 3), (x0 + 1 + sway, 27), lo(col, 0.85), 1)
        c.rect(x0 - flare + sway, 28, x1 + flare + sway, 28, lo(col, 0.6))
        if spec.get("shoes"):
            for dx in (fdx, bdx):
                if dx > 0:
                    c.rect(18 + dx + sway, 28, 20 + dx + sway, 28, spec["shoes"])


# --- Poses -----------------------------------------------------------------------------------------

RUN = [(2, 0, -2, 0, 0), (1, 0, -1, 1, 1), (0, 0, 0, 2, 0), (-2, 0, 2, 0, 0), (-1, 1, 1, 0, 1), (0, 2, 0, 0, 0)]

WINDUP = {
    # Slam: the prop goes up over the head.
    "overhead": [dict(bob=1, legs=(1, 0, -1, 0), hand=(19, 2), back_hand=(13, 4), aim=(0.2, -1.0), mood="angry"),
                 dict(bob=1, legs=(1, 0, -1, 0), hand=(18, 1), back_hand=(12, 3), aim=(0.1, -1.0), head_dx=-1, mood="angry")],
    # Lunge: crouched and coiled.
    "lunge": [dict(bob=2, lean=-2, legs=(2, 0, -2, 0), hand=(17, 18), back_hand=(7, 16), aim=(1.0, 0.1), mood="angry"),
              dict(bob=2, lean=-3, legs=(2, 0, -2, 0), hand=(16, 18), back_hand=(6, 16), aim=(1.0, 0.1), mood="angry")],
    # Cleave: drawn back over the rear shoulder.
    "cleave": [dict(lean=-1, legs=(2, 0, -2, 0), hand=(7, 9), back_hand=(10, 17), aim=(-0.6, -1.0), mood="angry"),
               dict(lean=-2, bob=1, legs=(2, 0, -2, 0), hand=(6, 8), back_hand=(10, 17), aim=(-0.7, -1.0), mood="angry")],
    # Throw: arm cocked back, the other hand pointing.
    "throw": [dict(lean=-1, legs=(2, 0, -2, 0), hand=(8, 9), back_hand=(23, 15), aim=(0.0, -1.0), mood="angry"),
              dict(lean=-2, legs=(2, 0, -2, 0), hand=(7, 8), back_hand=(23, 14), aim=(0.0, -1.0), mood="angry")],
    # A polite bow, blade held low behind.
    "bow": [dict(bow=2, legs=(1, 0, -1, 0), hand=(13, 21), back_hand=(10, 20), aim=(-1.0, 0.2), mood="calm"),
            dict(bow=3, legs=(1, 0, -1, 0), hand=(13, 22), back_hand=(10, 21), aim=(-1.0, 0.2), mood="calm")],
    # Spit: rears back and swells, cheeks full.
    "spit": [dict(lean=-1, head_dx=-1, head_dy=-1, hand=(19, 17), back_hand=(8, 17), mood="swell"),
             dict(lean=-2, head_dx=-2, head_dy=-1, bob=-1, hand=(18, 16), back_hand=(7, 16), mood="swell")],
}
ATTACK = {
    "overhead": [dict(lean=1, legs=(2, 0, -2, 0), hand=(24, 10), back_hand=(20, 11), aim=(1.0, -0.4), mood="angry"),
                 dict(lean=2, bob=1, legs=(2, 0, -2, 1), hand=(25, 20), back_hand=(21, 20), aim=(1.0, 0.6), mood="angry")],
    "lunge": [dict(lean=3, legs=(3, 0, -3, 1), hand=(26, 16), back_hand=(14, 17), aim=(1.0, 0.0), mood="angry"),
              dict(lean=3, bob=1, legs=(3, 0, -3, 1), hand=(26, 17), back_hand=(14, 18), aim=(1.0, 0.1), mood="angry")],
    "cleave": [dict(lean=1, legs=(2, 0, -2, 0), hand=(24, 11), back_hand=(10, 18), aim=(1.0, -0.6), mood="angry"),
               dict(lean=2, legs=(2, 0, -2, 0), hand=(26, 17), back_hand=(11, 19), aim=(1.0, 0.2), mood="angry"),
               dict(lean=1, bob=1, legs=(2, 0, -2, 0), hand=(19, 22), back_hand=(10, 19), aim=(0.3, 1.0), mood="angry")],
    "throw": [dict(lean=1, legs=(2, 0, -2, 0), hand=(25, 12), back_hand=(10, 19), aim=(1.0, -0.2), mood="angry", thrown=True),
              dict(lean=1, legs=(2, 0, -2, 1), hand=(26, 17), back_hand=(10, 20), aim=(1.0, 0.3), mood="angry", thrown=True)],
    "bow": [dict(lean=3, legs=(3, 0, -3, 1), hand=(27, 14), back_hand=(8, 12), aim=(1.0, -0.1), mood="angry"),
            dict(lean=3, bob=1, legs=(3, 0, -3, 1), hand=(27, 15), back_hand=(8, 13), aim=(1.0, 0.0), mood="angry")],
    "spit": [dict(lean=2, head_dx=2, bob=1, hand=(22, 19), back_hand=(10, 19), mood="spit"),
             dict(lean=1, head_dx=1, hand=(22, 19), back_hand=(9, 19), mood="spit")],
}


def frames(spec: dict, view: str) -> dict[str, list]:
    style = spec["attack"]
    rest = spec.get("rest", {})
    anims: dict[str, list] = {}
    anims["idle"] = [figure(spec, view, dict(rest, bob=bb, hem=0)) for bb in (0, 0, 1, 1)]
    run = []
    rh, rb = rest.get("hand", (22, 19)), rest.get("back_hand", (9, 19))  # arms out (shamblers) stay out
    for fdx, fl, bdx, bl, bob in RUN:
        run.append(figure(spec, view, dict(rest, bob=bob, legs=(fdx, fl, bdx, bl), hem=-fdx // 2,
                                           hand=(rh[0] - fdx, rh[1]), back_hand=(rb[0] - bdx, rb[1]))))
    anims["run"] = run
    anims["windup"] = [figure(spec, view, dict(p, hem=0)) for p in WINDUP[style]]
    anims["attack"] = [figure(spec, view, dict(p, hem=1)) for p in ATTACK[style]]
    anims["hurt"] = [figure(spec, view, dict(lean=-1, head_dx=-1, hand=(22, 15), back_hand=(7, 15), mood="hurt"))]
    anims["death"] = death(spec, view)
    return anims


def death(spec: dict, view: str):
    """Stagger, kneel, topple and lie flat, as the contestant does, at the enemy's own size."""
    k = spec["k"]
    top = headroom(spec)
    origin = origin_of(k, top)
    stagger = figure(spec, view, dict(hand=(22, 15), back_hand=(7, 14), head_dx=-1, lean=-1, mood="hurt"))
    kneel = figure(spec, view, dict(bob=3, legs=(1, 2, -1, 2), hand=(20, 22), back_hand=(10, 22), mood="hurt"))
    standing, _ = figure(spec, view, dict(hand=(21, 12), back_hand=(8, 12), mood="dead"))
    size, height = standing.size
    topple = Image.new("RGBA", (size, height), (0, 0, 0, 0))
    topple.alpha_composite(standing.rotate(40, resample=Image.NEAREST, center=origin), (round(k), 0))
    flat = Image.new("RGBA", (size, height), (0, 0, 0, 0))
    lying = standing.transpose(Image.ROTATE_90)
    lying = lying.crop(lying.getbbox())
    flat.alpha_composite(lying, (max(0, size // 2 - lying.width // 2), max(0, origin[1] - 1 - lying.height)))
    u = lambda x, y: (round(x * k), round((y + top) * k))
    return [stagger, kneel, (topple, u(14, 22)), (flat, u(16, 26))]


def origin_of(k: float, top: float = 0.0) -> tuple[int, int]:
    size = math.ceil(UNIT * k - 1e-6)
    return (size // 2, math.ceil((29 + top) * k - 1e-6))


def headroom(spec: dict) -> float:
    """Units of frame added above the rig: bosses stand taller (longer legs) and wear tall hair."""
    return spec.get("headroom", 4 if spec["k"] >= 2 else 0)


# --- Shared costume parts --------------------------------------------------------------------------

def coat(c: Cv, b: Body, main, trim=None, shade=0.72):
    """A plain torso block with a shaded back edge."""
    c.rect(b.x0, b.y0, b.x1, b.y1, main)
    c.rect(b.x0, b.y0 + 1, b.x0 + 1, b.y1, lo(main, shade))
    c.rect(b.x0 + 1, b.y1, b.x1, b.y1, lo(main, 0.85))
    if trim:
        c.rect(b.x0, b.y0, b.x1, b.y0, trim)


def face(c: Cv, b: Body, skin, r=4.5, eyes=EYE, mouth=None, front=True, cheeks=None):
    cx, cy = b.head
    k = c.k
    c.disc(cx, cy, r, lo(skin, 0.88))
    c.disc(cx + 0.4, cy - 0.4, r - 0.6, skin)
    if not front:
        return
    e = max(1, round(k * 0.75))
    eh = e + (1 if k > 2 else 0)
    mw, mh = max(2, round(1.6 * k)), max(1, round(k * 0.4))
    mouth = mouth or lo(skin, 0.6)
    if b.mood == "dead":
        for ex in (cx, cx + 2):
            c.blk(ex, cy + 0.3, e + 1, 1, eyes)
        return
    big = k >= 1.9
    for ex in (cx, cx + 2):
        if big:
            # Boss-size faces: whites, a pupil looking ahead, and a lid shadow over it.
            c.blk(ex - 0.4, cy - 0.2, e + 1, eh + 1, hi(eyes, 0.88))
            c.blk(ex + 0.2, cy, e, eh, eyes)
            c.blk(ex - 0.4, cy - 0.4, e + 1, 1, lo(skin, 0.62))
        else:
            c.blk(ex, cy, e, eh, eyes)
    if big and b.mood != "dead":
        c.blk(cx + 1.6, cy + 1.2, 1, 2, lo(skin, 0.78))                      # the nose: a shade and a glint
        c.px(cx + 1.2, cy + 1.0, hi(skin, 0.25))
    if b.mood == "hurt":
        c.blk(cx, cy + 2, mw + 1, mh, mouth)
        return
    if b.mood == "angry":
        for ex in (cx, cx + 2):
            c.blk(ex - 0.3, cy - 0.8, e + 1, 1, lo(skin, 0.45))
    c.blk(cx + 0.4, cy + 2.2, mw, mh, mouth)
    if cheeks:
        c.blk(cx - 1.2, cy + 1.2, e, 1, cheeks)


def held_line(c: Cv, b: Body, length, col, col_hi=None, w=1.0):
    """A straight held thing (blade, pointer, poker) from the hand along the aim."""
    ax, ay = b.aim
    n = math.hypot(ax, ay) or 1.0
    hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
    tip = (hx + ax / n * length, hy + ay / n * length)
    c.line((hx, hy), tip, col, w)
    if col_hi:
        c.px(tip[0], tip[1], col_hi)
    return tip


def card(c: Cv, x, y, w, h, board, paper, lines=None):
    c.rect(x, y, x + w, y + h, board)
    c.rect(x + 0.5, y + 0.5, x + w - 0.5, y + h - 0.5, paper)
    if lines:
        for i in range(1, int(h)):
            c.rect(x + 1, y + i, x + w - 1, y + i, lines)


# ===================================================================================================
# The Cubicle Farm (Velocorp)
# ===================================================================================================

def middle_manager():
    skin, hair = hexc("e0b089"), hexc("6b5a48")
    shirt, tie, pants = hexc("e9e6dc"), hexc("c0392b"), hexc("4b505c")

    def torso(c, b, f):
        coat(c, b, shirt)
        c.rect(b.x0 - 1, b.y0 + 4, b.x1 + 1, b.y1 - 1, shirt)       # the paunch
        c.rect(b.x0 - 1, b.y0 + 5, b.x0, b.y1 - 1, lo(shirt, 0.8))
        c.rect(b.x0, b.y1, b.x1, b.y1, hexc("2a2a30"))               # belt
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx, b.y0, cx + 1, b.y1 - 2, tie)
            c.dot(cx, b.y1 - 1, lo(tie))
            c.dot(cx + 3, b.y0 + 3, hexc("6a8fd0"))                  # pen in the pocket
            c.rect(cx + 3, b.y0 + 4, cx + 4, b.y0 + 4, lo(shirt, 0.8))
            c.rect(b.x1 - 2, b.y0 + 8, b.x1, b.y0 + 9, hexc("d9cc9a"))  # sweat patch, regrettably

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        if f:
            c.rect(cx - 2, cy - 5, cx + 3, cy - 4, hair)             # receding: a strip and the sides
            c.rect(cx - 4, cy - 3, cx - 3, cy + 1, hair)
            c.rect(cx - 1, cy - 0.5, cx + 3, cy - 0.5, hexc("2a2a30"))  # glasses
            c.dot(cx, cy, hexc("9ad0ff"))
            c.dot(cx + 2, cy, hexc("9ad0ff"))
        else:
            c.disc(cx - 0.5, cy - 0.5, 4.2, hair)
            c.disc(cx + 0.5, cy - 2.5, 2.2, skin)                    # the bald spot

    def prop(c, b, f):
        hx, hy = b.hand
        card(c, hx + 1, hy - 5, 4, 7, hexc("b08f66"), PAPER, PAPER_LO)
        c.dot(hx + 3, hy - 5, hexc("6b6b70"))

    return dict(k=8 / 6, sleeve=shirt, skin=skin, legs=("trousers", pants), shoes=hexc("2a2220"), wide=1,
                torso=torso, head=head, prop=prop, attack="overhead")


def reply_all_slinger():
    skin, hair = hexc("c98f66"), hexc("2a2030")
    top, pants = hexc("3d7fd0"), hexc("2e3646")

    def torso(c, b, f):
        coat(c, b, top)
        if f:
            c.rect(b.x0 + 4, b.y0, b.x0 + 7, b.y0 + 1, hexc("e6eef8"))  # collar
            c.rect(b.x0 + 2, b.y0 + 6, b.x1 - 2, b.y0 + 6, lo(top, 0.85))
            c.rect(b.x0 + 3, b.y0 + 3, b.x0 + 4, b.y0 + 5, hexc("ffd34d"))  # "URGENT" badge
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(top, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        for i, dx in enumerate((-3, -1, 1, 3)):                     # spiky, refreshed every 30 seconds
            c.poly([(cx + dx - 1, cy - 3), (cx + dx + 1, cy - 3), (cx + dx + 0.5, cy - 6 - (i % 2))], hair)
        c.rect(cx - 4, cy - 4, cx + 3, cy - 3, hair)
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
            c.rect(cx - 3, cy - 1, cx - 2, cy + 3, hexc("3a3a44"))   # headset
            c.line((cx - 2, cy + 3), (cx + 1, cy + 3), hexc("3a3a44"), 1)
            c.dot(cx + 1, cy + 3, hexc("ff4a4a"))
        else:
            c.disc(cx, cy, 4.2, hair)
            c.rect(cx - 4.5, cy - 1, cx - 3.5, cy + 2, hexc("3a3a44"))

    def prop(c, b, f):
        hx, hy = b.hand
        for i in range(3):                                           # a fan of memos, all CC'd
            c.rect(hx + 1 + i, hy - 3 - i, hx + 3 + i, hy - i, PAPER if i % 2 == 0 else hexc("ffe9a8"))
        c.dot(hx + 2, hy - 2, hexc("d04040"))

    return dict(k=1.0, sleeve=top, skin=skin, legs=("trousers", pants), shoes=hexc("e8e8e8"),
                torso=torso, head=head, prop=prop, attack="throw")


def seasonal_temp():
    skin, hair = hexc("e8c4a8"), hexc("8a7460")
    sweater, pants = hexc("8e98aa"), hexc("4a5060")
    red, fur = hexc("b8333a"), hexc("ece8e0")

    def torso(c, b, f):
        coat(c, b, sweater)
        for y in range(b.y0 + 2, b.y1, 3):                           # a tired holiday sweater
            for x in range(b.x0 + 1 + (y % 2), b.x1, 3):
                c.dot(x, y, lo(sweater, 0.85))
        c.rect(b.x0, b.y0 + 3, b.x1, b.y0 + 3, hexc("5d8a4e"))
        if f:
            card(c, b.x0 + 2, b.y0 + 5, 4, 2, hexc("2f5fbf"), WHITE)  # name tag: TEMP
            c.rect(b.x0 + 3, b.y0 + 6, b.x0 + 5, b.y0 + 6, hexc("2f5fbf"))
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(sweater, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, mouth=lo(skin, 0.5))
        if f:
            c.dot(cx, cy + 1, lo(skin, 0.75))                         # bags under the eyes
            c.dot(cx + 2, cy + 1, lo(skin, 0.75))
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
        else:
            c.disc(cx, cy, 4.2, hair)
        # A Santa hat from 2009, flopped over and never washed.
        c.poly([(cx - 5, cy - 2), (cx + 4, cy - 2), (cx + 1, cy - 7), (cx - 3, cy - 6)], red)
        c.poly([(cx + 1, cy - 7), (cx - 3, cy - 6), (cx - 6, cy - 4)], lo(red))
        c.rect(cx - 5, cy - 3, cx + 4, cy - 2, fur)
        c.disc(cx - 6, cy - 3.5, 1.1, fur)

    return dict(k=1.0, sleeve=sweater, skin=skin, legs=("trousers", pants), shoes=hexc("3a3028"),
                torso=torso, head=head, attack="lunge")


def vp_of_synergy():
    skin, hair = hexc("d9a074"), hexc("c8ccd4")
    suit, suit_hi = hexc("1e2a4a"), hexc("2f3f68")
    shirt, tie, pants = hexc("f4f2ec"), hexc("e0b830"), hexc("1a2440")

    def torso(c, b, f):
        coat(c, b, suit)
        c.rect(b.x0 - 1, b.y0 + 1, b.x0 + 1, b.y0 + 3, suit)          # padded shoulders
        c.rect(b.x1 - 1, b.y0 + 1, b.x1 + 1, b.y0 + 3, suit)
        c.rect(b.x1 - 2, b.y0 + 2, b.x1, b.y1, suit_hi)
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 3, b.y0), (cx + 3, b.y0), (cx, b.y0 + 7)], shirt)
            c.poly([(cx - 0.75, b.y0 + 0.5), (cx + 0.75, b.y0 + 0.5), (cx + 1, b.y0 + 7), (cx, b.y0 + 8.5),
                    (cx - 1, b.y0 + 7)], tie)
            c.px(cx, b.y0 + 2, hi(tie, 0.5))
            c.line((cx - 3, b.y0), (cx - 1, b.y0 + 7), lo(suit, 0.6), 0.5)   # lapels
            c.line((cx + 3, b.y0), (cx + 1, b.y0 + 7), lo(suit, 0.6), 0.5)
            c.rect(b.x1 - 3, b.y0 + 3, b.x1 - 1.5, b.y0 + 3.5, hexc("e04a5a"))  # pocket square
            for y in (b.y0 + 9, b.y0 + 11):
                c.px(cx + 0.2, y, GOLD)
            c.rect(b.x0 + 2, b.y0 + 5, b.x0 + 3, b.y0 + 5.5, GOLD)       # lapel pin: a synergy swoosh
        c.rect(b.x0, b.y1, b.x1, b.y1, hexc("14141a"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, r=4.6)
        if f:
            c.poly([(cx - 5, cy - 1), (cx - 4, cy - 5), (cx + 1, cy - 6), (cx + 4.5, cy - 4.5), (cx + 4, cy - 3),
                    (cx - 1, cy - 3.5), (cx - 3, cy - 1)], hair)            # a silver pompadour
            c.line((cx - 2, cy - 5), (cx + 3, cy - 4.5), hi(hair, 0.5), 0.5)
            if b.mood not in ("hurt", "dead"):
                c.blk(cx - 0.2, cy + 2.1, round(3.2 * c.k), 2, WHITE)    # the grin
                c.blk(cx - 0.6, cy + 2.0, 1, 1, lo(skin, 0.5))
            c.line((cx - 3.5, cy + 0.5), (cx + 0.5, cy + 3), hexc("2a2a30"), 0.5)  # headset mic
            c.px(cx + 0.5, cy + 3, hexc("3a3a44"))
        else:
            c.disc(cx - 0.2, cy - 0.5, 4.5, hair)
            c.rect(cx - 4, cy + 1.5, cx + 3, cy + 3, lo(hair, 0.8))
            c.rect(cx - 4.8, cy - 1, cx - 4.2, cy + 1, hexc("2a2a30"))

    def prop(c, b, f):
        hx, hy = b.hand
        c.rect(hx + 0.5, hy - 1, hx + 2, hy + 2.5, hexc("2a2a30"))       # the clicker
        c.px(hx + 1, hy - 1, hexc("ff3030"))
        if b.mood == "angry":
            tip = held_line(c, b, 6, hexc("ff3030"), hexc("ffb0b0"), 0.4)  # laser pointer, on

    return dict(k=14 / 6, sleeve=suit, skin=skin, legs=("trousers", pants), shoes=hexc("100c0c"),
                shoe_glint=hexc("8a8a9a"), wide=1, tall=1, torso=torso, head=head, prop=prop, attack="overhead")


def hr_rep():
    skin, hair = hexc("e8b48a"), hexc("3a2a22")
    blazer, skirt = hexc("4fa88a"), hexc("2f6a58")

    def torso(c, b, f):
        coat(c, b, blazer)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.poly([(cx - 2, b.y0), (cx + 2, b.y0), (cx, b.y0 + 4)], WHITE)
            c.rect(cx, b.y0 + 1, cx, b.y0 + 4, hexc("c62a36"))
            c.rect(b.x0 + 2, b.y0 + 5, b.x0 + 3, b.y0 + 6, WHITE)        # badge
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(blazer, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, mouth=hexc("a8404a"))
        c.rect(cx - 4, cy - 4, cx + 3, cy - 2, hair)
        c.disc(cx - 3, cy - 5, 2.0, hair)                              # the bun: regulation
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 2, hair)
            c.rect(cx - 1, cy - 0.5, cx + 3, cy - 0.5, hexc("4a3040"))
        else:
            c.disc(cx, cy, 4.2, hair)
            c.disc(cx - 1, cy - 4.5, 2.0, lo(hair, 0.8))

    def prop(c, b, f):
        hx, hy = b.hand
        card(c, hx + 1, hy - 4, 4, 6, hexc("8a6a4a"), PAPER, PAPER_LO)

    return dict(k=1.0, sleeve=blazer, skin=skin, legs=("skirt", skirt, 0), shoes=hexc("201818"),
                torso=torso, head=head, prop=prop, attack="throw")


# ===================================================================================================
# Hollowmere Manor (Gravemark)
# ===================================================================================================

def brooding_heir():
    skin, hair = hexc("e6d6d0"), hexc("16121c")
    coatc, shirt, pants = hexc("40344e"), hexc("ece6dc"), hexc("221c2a")

    def torso(c, b, f):
        coat(c, b, coatc)
        c.poly([(b.x0, b.y1), (b.x0 + 3, b.y1), (b.x0 + 1, b.y1 + 5), (b.x0 - 1, b.y1 + 4)], lo(coatc))  # tails
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.poly([(cx - 3, b.y0), (cx + 3, b.y0), (cx + 1, b.y0 + 6), (cx - 1, b.y0 + 6)], shirt)  # open collar
            c.dot(cx, b.y0 + 2, lo(skin, 0.85))
            c.rect(b.x1 - 1, b.y0 + 1, b.x1, b.y1, hi(coatc, 0.15))
            for y in (b.y0 + 7, b.y0 + 9):
                c.dot(cx + 2, y, GOLD_LO)
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(coatc, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, eyes=hexc("2a1a3a"))
        if f:
            c.poly([(cx - 5, cy + 4), (cx - 5, cy - 3), (cx - 1, cy - 6), (cx + 4, cy - 5), (cx + 3, cy - 2),
                    (cx + 1, cy - 3), (cx - 2, cy - 1), (cx - 3, cy + 5)], hair)  # long hair over one eye
        else:
            c.disc(cx, cy, 4.5, hair)
            c.rect(cx - 4, cy + 2, cx + 3, cy + 5, hair)

    def prop(c, b, f):
        held_line(c, b, 9, STEEL, STEEL_HI, 0.75)                       # a rapier, inherited
        hx, hy = b.hand
        c.rect(hx, hy + 0.5, hx + 1.5, hy + 1, GOLD)

    rest = dict(aim=(0.6, 1.0))
    return dict(k=9 / 6, sleeve=coatc, skin=skin, legs=("trousers", pants), shoes=hexc("120e12"), tall=1,
                torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def grieving_governess():
    skin, hair = hexc("e4d2cc"), hexc("2a2028")
    dress, lace = hexc("4c3466"), hexc("2a1e36")
    tea, tea_lo = hexc("f4f0f4"), hexc("bcb4c8")

    def torso(c, b, f):
        coat(c, b, dress)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 2, b.y0, cx + 2, b.y0 + 1, lace)                  # high mourning collar
            c.dot(cx, b.y0 + 2, hexc("c8c0d0"))                           # cameo brooch
            c.rect(b.x0 + 1, b.y0 + 4, b.x0 + 2, b.y0 + 5, WHITE)          # a hankie, damp
        c.rect(b.x0 + 1, b.y1 - 2, b.x1 - 1, b.y1 - 1, lo(dress, 0.6))    # waist

    def head(c, b, f):
        cx, cy = b.head
        # A black veil falling behind.
        c.poly([(cx - 3, cy - 4), (cx, cy - 6), (cx - 6, cy + 7), (cx - 7, cy + 4)], hexc("1a141e"))
        face(c, b, skin, front=f, mouth=hexc("6a3a52"))
        c.disc(cx - 1, cy - 2.5, 4.2, hair, 3.0)
        c.disc(cx - 3, cy - 5, 2.0, hair)                                  # bun
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 2, hair)
            if b.mood not in ("dead",):
                c.blk(cx + 2, cy + 1, 1, 2, hexc("8ab8f0"))               # a tear
        else:
            c.disc(cx, cy, 4.2, hair)
            c.poly([(cx - 4, cy - 3), (cx + 3, cy - 3), (cx + 4, cy + 6), (cx - 5, cy + 6)], hexc("1a141e"))

    def prop(c, b, f):
        hx, hy = b.hand
        c.rect(hx + 1, hy - 2, hx + 3, hy, tea)                              # a teacup, aimed
        c.dot(hx + 4, hy - 1, tea_lo)
        c.rect(hx + 1, hy, hx + 3, hy, tea_lo)
        c.dot(hx + 2, hy - 2, hexc("8a5a3a"))

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        c.rect(hx - 2, hy + 0.5, hx + 3, hy + 1, tea_lo)                      # the saucer, held for the next one

    return dict(k=1.0, sleeve=dress, skin=skin, legs=("skirt", dress, 2), shoes=hexc("1a1418"),
                torso=torso, head=head, prop=prop, back_prop=back_prop, attack="throw")


def period_footman():
    skin = hexc("f0cfb8")
    wig, wig_lo = hexc("e8e6f0"), hexc("b8b6c8")
    livery, cream, stock = hexc("2b3f6e"), hexc("efe6d2"), hexc("ece8f0")

    def torso(c, b, f):
        coat(c, b, livery)
        c.rect(b.x0 - 1, b.y1 - 3, b.x0 + 1, b.y1 + 3, lo(livery))          # coat skirts
        c.rect(b.x1 - 1, b.y1 - 3, b.x1 + 1, b.y1 + 3, lo(livery))
        c.rect(b.x0 + 1, b.y1, b.x1 - 1, b.y1 + 1, cream)                     # breeches
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 2, b.y0, cx + 1, b.y1 - 1, cream)                     # waistcoat
            for y in range(b.y0 + 2, b.y1 - 1, 2):
                c.dot(cx, y, GOLD)
            for y in range(b.y0, b.y1):
                c.dot(cx - 3, y, GOLD)
                c.dot(cx + 2, y, GOLD)
            c.rect(cx - 2, b.y0 - 1, cx + 1, b.y0, hexc("f8f6f0"))              # jabot
        else:
            c.rect(b.x0 + 1, b.y0 + 2, b.x1 - 1, b.y0 + 2, GOLD_LO)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy - 1.5, 5, wig)
        c.disc(cx - 5, cy + 0.5, 1.8, wig)                                      # side rolls
        c.dot(cx - 5, cy + 1, wig_lo)
        face(c, b, skin, r=3.4, front=f, cheeks=hexc("f0a0a0"))
        if f:
            c.rect(cx - 3, cy - 4, cx + 3, cy - 3, wig)
        else:
            c.disc(cx, cy, 4.2, wig)
            c.rect(cx - 2, cy + 3, cx - 1, cy + 5, wig_lo)                       # queue
            c.rect(cx - 3, cy + 3, cx, cy + 3, hexc("1a1a22"))                     # its black bow

    def prop(c, b, f):
        held_line(c, b, 8, STEEL, STEEL_HI, 0.6)                                # a dress rapier
        hx, hy = b.hand
        c.rect(hx, hy + 0.5, hx + 1.5, hy + 1.2, GOLD)

    rest = dict(aim=(0.7, 1.0))
    spec = dict(k=1.0, sleeve=livery, skin=skin, legs=("trousers", stock), shoes=hexc("1a1a22"),
                shoe_glint=GOLD, torso=torso, head=head, prop=prop, attack="bow", rest=rest)
    return spec


def ossuary_curator():
    skin, hair = hexc("d8cfc0"), hexc("a8a4a0")
    tail, vest, pants = hexc("3a3836"), hexc("6e5a3a"), hexc("2a2826")
    glove = hexc("f0ece4")

    def torso(c, b, f):
        coat(c, b, tail)
        c.poly([(b.x0, b.y1 - 1), (b.x0 + 4, b.y1 - 1), (b.x0 + 1.5, b.y1 + 6), (b.x0 - 1, b.y1 + 5)], lo(tail, 0.8))
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 2.5, b.y0), (cx + 2.5, b.y0), (cx + 2, b.y1 - 1), (cx - 2, b.y1 - 1)], vest)
            c.poly([(cx - 1.5, b.y0), (cx + 1.5, b.y0), (cx, b.y0 + 3)], WHITE)
            c.rect(cx - 1, b.y0 + 0.2, cx + 1, b.y0 + 0.8, hexc("5a1a2a"))          # cravat
            c.line((cx - 2, b.y0 + 6), (cx + 1.5, b.y0 + 5), GOLD, 0.4)              # watch chain
            for y in (b.y0 + 4, b.y0 + 6, b.y0 + 8):
                c.px(cx, y, GOLD_LO)
            c.rect(b.x1 - 3, b.y0 + 2, b.x1 - 2, b.y0 + 4.5, hexc("e8e0d0"))         # a bone in the breast pocket
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(tail, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, r=4.2, eyes=hexc("3a2a2a"))
        c.disc(cx, cy + 2.2, 3.4, skin, 2.6)                                          # a long jaw
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
            c.rect(cx - 3, cy - 4, cx + 1, cy - 3.5, lo(hair, 0.8))                   # three hairs, combed
            if b.mood not in ("hurt", "dead"):
                c.disc(cx + 2, cy, 1.3, GOLD)                                         # monocle
                c.disc(cx + 2, cy, 0.8, hexc("cfe6ff"))
                c.px(cx + 2, cy, EYE)
                c.line((cx + 3, cy + 1), (cx + 3.5, cy + 6), GOLD_LO, 0.3)
            c.rect(cx + 0.5, cy + 3.5, cx + 2, cy + 3.8, lo(skin, 0.6))
        else:
            c.disc(cx, cy, 4.0, skin)
            c.rect(cx - 4, cy - 1, cx - 3, cy + 2, hair)
            c.rect(cx + 2.5, cy - 1, cx + 3.5, cy + 2, hair)

    def prop(c, b, f):
        hx, hy = b.hand
        c.disc(hx + 2.5, hy - 1.5, 2.6, hexc("e8e0cc"))                               # a skull, presented
        c.disc(hx + 2.5, hy + 0.5, 1.6, hexc("d0c6b0"))
        c.disc(hx + 1.6, hy - 1.6, 0.7, hexc("3a3030"))
        c.disc(hx + 3.6, hy - 1.6, 0.7, hexc("3a3030"))
        c.rect(hx + 2, hy + 0.6, hx + 3, hy + 0.9, hexc("6a6050"))

    return dict(k=14 / 6, sleeve=tail, skin=skin, hand_col=glove, legs=("trousers", pants),
                shoes=hexc("14100e"), shoe_glint=hexc("6a6a70"), tall=2, arm_w=1.6,
                torso=torso, head=head, prop=prop, attack="overhead")


def script_doctor():
    skin, hair = hexc("c89070"), hexc("3a2a2a")
    cardigan, shirt, pants = hexc("7c6cd0"), hexc("e8e4d8"), hexc("3a3446")
    beret, scarf = hexc("2a2230"), hexc("c03a4a")

    def torso(c, b, f):
        coat(c, b, cardigan)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 1, b.y0, cx + 1, b.y1 - 1, shirt)
            for y in range(b.y0 + 2, b.y1 - 1, 2):
                c.dot(cx + 2, y, lo(cardigan, 0.6))
            c.rect(b.x0 + 1, b.y0 + 4, b.x0 + 3, b.y0 + 5, lo(cardigan, 0.8))       # elbow-patch energy
        c.rect(b.x0 + 1, b.y0 - 1, b.x1 - 1, b.y0 + 1, scarf)                      # scarf, indoors
        c.rect(b.x0 + 2, b.y0 + 1, b.x0 + 3, b.y0 + 6, lo(scarf, 0.85))
        c.rect(b.x0, b.y1, b.x1, b.y1, lo(cardigan, 0.6))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        if f:
            c.rect(cx - 4, cy - 2, cx - 3, cy + 1, hair)
            c.rect(cx - 1, cy - 1, cx + 3, cy - 1, hexc("1a1418"))                   # thick frames
            c.dot(cx + 1, cy, hexc("1a1418"))
            c.rect(cx - 1, cy + 3, cx + 2, cy + 3.5, hair)                           # goatee
        else:
            c.disc(cx, cy, 4.2, hair)
        c.disc(cx - 0.5, cy - 4, 4.5, beret, 1.8)                                   # beret
        c.dot(cx - 1, cy - 6, beret)

    def prop(c, b, f):
        hx, hy = b.hand
        card(c, hx + 1, hy - 4, 4, 5, hexc("d8d0b8"), PAPER, None)                   # the script, in red ink
        for i in range(3):
            c.rect(hx + 2, hy - 3 + i * 1.5, hx + 4, hy - 3 + i * 1.5, hexc("d03030") if i != 1 else PAPER_LO)

    return dict(k=1.0, sleeve=cardigan, skin=skin, legs=("trousers", pants), shoes=hexc("4a2a1e"),
                torso=torso, head=head, prop=prop, attack="throw")


# ===================================================================================================
# The Ossuary Set (Gravemark)
# ===================================================================================================

BONE, BONE_LO, SOCKET = hexc("e6dcc4"), hexc("b8aa8c"), hexc("2a1e1e")


def skull(c: Cv, b: Body, f: bool, r=4.2):
    cx, cy = b.head
    c.disc(cx, cy - 0.5, r, BONE_LO)
    c.disc(cx + 0.4, cy - 0.9, r - 0.6, BONE)
    if f:
        c.rect(cx - 0.5, cy - 0.5, cx + 0.5, cy + 0.5, SOCKET)
        c.rect(cx + 2, cy - 0.5, cx + 3, cy + 0.5, SOCKET)
        c.dot(cx + 1.5, cy + 1.5, SOCKET)
        c.rect(cx - 0.5, cy + 3, cx + 3, cy + 3, BONE_LO)                             # teeth
        for x in (cx, cx + 1.5):
            c.px(x, cy + 3, SOCKET)
    if b.mood == "angry" and f:
        c.px(cx, cy, hexc("ff5a3a"))
        c.px(cx + 2.5, cy, hexc("ff5a3a"))


def background_extra():
    tunic, rope = hexc("8a6a4a"), hexc("c8a868")

    def torso(c, b, f):
        c.rect(b.x0 + 2, b.y0, b.x1 - 2, b.y1, tunic)                                  # a peasant tunic, distressed
        c.rect(b.x0 + 2, b.y0 + 1, b.x0 + 3, b.y1, lo(tunic))
        for x in range(b.x0 + 3, b.x1 - 2, 2):
            c.dot(x, b.y1 + 1, tunic)                                                 # ragged hem
        c.rect(b.x0 + 2, b.y1 - 3, b.x1 - 2, b.y1 - 3, rope)
        if f:
            c.rect(b.x0 + 4, b.y0, b.x1 - 4, b.y0 + 2, BONE_LO)                       # ribs at the collar
            c.dot(b.x0 + 5, b.y0 + 1, SOCKET)
            card(c, b.x0 + 4, b.y0 + 4, 4, 3, hexc("3a3030"), WHITE)                  # EXTRA #12
            c.rect(b.x0 + 5, b.y0 + 5, b.x0 + 7, b.y0 + 5, hexc("3a3030"))

    def head(c, b, f):
        skull(c, b, f)
        cx, cy = b.head
        c.rect(cx - 4, cy - 5, cx + 3, cy - 4, hexc("6a5a44"))                        # a cloth cap, period-ish
        c.dot(cx - 4, cy - 3, hexc("6a5a44"))

    return dict(k=1.0, sleeve=BONE_LO, skin=BONE, arm_w=1.2, legs=("trousers", BONE_LO), shoes=hexc("4a3a2a"),
                torso=torso, head=head, attack="lunge")


def candle_acolyte():
    robe, robe_lo, robe_hi = hexc("3b2b24"), hexc("281d18"), hexc("4d3a30")
    brass, wax, flame, flame_hi = hexc("c8a040"), hexc("f2e6c8"), hexc("ffb84d"), hexc("fff2b0")

    def torso(c, b, f):
        coat(c, b, robe_hi)
        c.rect(b.x0, b.y1 - 4, b.x1, b.y1 - 4, brass)                                   # cord belt
        c.rect(b.x1 - 4, b.y1 - 3, b.x1 - 4, b.y1, brass)

    def head(c, b, f):
        cx, cy = b.head
        c.poly([(cx - 5, cy + 4), (cx - 4, cy - 3), (cx, cy - 7), (cx + 4, cy - 3), (cx + 5, cy + 4)], robe_hi)
        c.poly([(cx - 5, cy + 4), (cx - 4, cy - 3), (cx, cy - 7), (cx - 2, cy + 4)], robe)
        if f:
            c.disc(cx + 1, cy + 1, 2.8, hexc("120c0a"))                                  # nothing in the hood
            if b.mood != "dead":
                c.dot(cx, cy + 1, flame)
                c.dot(cx + 2, cy + 1, flame)

    def prop(c, b, f):
        hx, hy = b.hand
        c.rect(hx, hy - 4, hx + 1, hy, wax)                                               # the candle it carries
        c.rect(hx - 1, hy, hx + 2, hy, brass)
        c.disc(hx + 0.5, hy - 5.5, 1.0 if b.mood != "angry" else 1.5, flame, 1.6 if b.mood != "angry" else 2.2)
        c.dot(hx + 0.5, hy - 6, flame_hi)
        c.dot(hx, hy - 3, hexc("e0d0a8"))                                                 # a drip

    return dict(k=1.0, sleeve=robe_hi, skin=hexc("d8c8b0"), legs=("skirt", robe, 3), torso=torso, head=head,
                prop=prop, attack="throw")


def method_actor():
    skin, hair = hexc("c8a890"), hexc("4a3e36")
    cloak, shirt, pants = hexc("5a4e66"), hexc("8a8070"), hexc("3a3438")

    def torso(c, b, f):
        coat(c, b, shirt)
        c.poly([(b.x0 - 1, b.y0 - 1), (b.x1 - 2, b.y0 - 1), (b.x0 + 3, b.y1 + 3), (b.x0 - 2, b.y1 + 2)], cloak)
        c.line((b.x0, b.y0 + 2), (b.x0, b.y1 + 1), lo(cloak), 1)
        for x in range(b.x0 - 2, b.x0 + 3, 2):
            c.dot(x, b.y1 + 3, lo(cloak))                                                  # tattered
        c.rect(b.x0 + 2, b.y1 - 2, b.x1, b.y1 - 1, hexc("3a2a20"))                       # belt and keys
        c.dot(b.x1 - 2, b.y1, STEEL)
        c.dot(b.x1 - 1, b.y1 + 1, STEEL)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, eyes=hexc("1a1020"))
        if f:
            c.rect(cx - 4, cy - 4, cx + 3, cy - 3, hair)
            c.rect(cx - 4, cy - 3, cx - 3, cy + 2, hair)
            for x, y in ((cx, cy + 3), (cx + 2, cy + 3), (cx + 1, cy + 4), (cx + 3, cy + 2)):
                c.dot(x, y, lo(hair, 1.1))                                                 # nine months of stubble
            if b.mood not in ("hurt", "dead"):
                c.rect(cx - 0.5, cy - 1, cx + 2.5, cy - 1, hair)                         # intensity
        else:
            c.disc(cx, cy, 4.3, hair)
        c.poly([(cx - 5, cy + 1), (cx - 4, cy - 4), (cx, cy - 6), (cx - 2, cy - 1)], cloak)  # cowl

    def prop(c, b, f):
        tip = held_line(c, b, 9, hexc("6a4a30"), None, 0.8)                               # a gravedigger's spade
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        px, py = -uy, ux
        c.poly([(tip[0] + px * 1.6, tip[1] + py * 1.6), (tip[0] - px * 1.6, tip[1] - py * 1.6),
                (tip[0] + ux * 3 - px * 1.2, tip[1] + uy * 3 - py * 1.2),
                (tip[0] + ux * 3 + px * 1.2, tip[1] + uy * 3 + py * 1.2)], STEEL)

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        c.rect(hx - 1, hy + 1, hx + 2, hy + 4, hexc("3a3030"))                            # a lantern
        c.rect(hx - 0.5, hy + 1.5, hx + 1.5, hy + 3.5, hexc("ffc860"))
        c.dot(hx, hy, hexc("3a3030"))

    rest = dict(aim=(0.4, 1.0))
    return dict(k=8 / 6, sleeve=shirt, skin=skin, legs=("trousers", pants), shoes=hexc("2a2220"),
                torso=torso, head=head, prop=prop, back_prop=back_prop, attack="cleave", rest=rest)


def lady_hollowmere():
    skin, hair = hexc("f0e2dc"), hexc("1c1018")
    gown, gown_hi, gown_lo = hexc("a3203f"), hexc("c8405a"), hexc("6a1028")
    lips, pearl = hexc("d02040"), hexc("f4f0f8")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 1
        c.poly([(b.x0 + 1, b.y0 + 2), (b.x1 - 1, b.y0 + 2), (b.x1 - 2.5, b.y1), (b.x0 + 2.5, b.y1)], gown)  # bodice
        c.poly([(b.x1 - 3, b.y0 + 2), (b.x1 - 1, b.y0 + 2), (b.x1 - 2.5, b.y1), (b.x1 - 4, b.y1)], gown_hi)
        c.rect(b.x0 + 1, b.y0, b.x1 - 1, b.y0 + 2, skin if f else gown_lo)         # bare shoulders
        c.rect(b.x0 - 0.5, b.y0 + 1, b.x0 + 1.5, b.y0 + 3, gown_lo)               # puffed sleeves
        c.rect(b.x1 - 1.5, b.y0 + 1, b.x1 + 0.5, b.y0 + 3, gown_lo)
        if f:
            for i in range(5):                                                       # pearls
                c.px(cx - 2 + i, b.y0 + 1 + (1 if 0 < i < 4 else 0) * 0.6, pearl)
            c.disc(cx, b.y0 + 2.6, 0.6, hexc("e83a5a"))                               # a ruby, borrowed
        # A long train sweeping behind.
        c.poly([(b.x0 + 2, b.y1 - 2), (b.x0 - 4 + b.hem, 28), (b.x0 + 4, 28)], gown_lo)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, mouth=lips, r=4.0)
        c.disc(cx - 0.5, cy - 4.5, 3.6, hair, 3.0)                                    # tall updo
        c.disc(cx - 1.5, cy - 7.5, 2.4, hair)
        c.rect(cx - 3.5, cy - 4, cx + 3, cy - 2.5, hair)
        if f:
            c.rect(cx - 4, cy - 2.5, cx - 3, cy + 2, hair)
            for ex in (cx, cx + 2):
                c.blk(ex - 0.4, cy - 0.5, 3, 1, hair)                                    # lashes
            if b.mood == "angry":
                c.blk(cx + 0.5, cy + 2, 3, 3, lips)                                      # a dramatic gasp
            c.blk(cx - 1.4, cy + 1.2, 2, 1, hexc("f0a8b0"))
        else:
            c.disc(cx, cy, 4.0, hair)
        tiara = hexc("e8e4f0")
        c.blk(cx - 2.5, cy - 4.6, round(4.5 * c.k), 1, tiara)                          # tiara
        for i, x in enumerate((-2.2, -0.8, 0.6, 2.0)):
            c.blk(cx + x, cy - 5.1 - (0.5 if i in (1, 2) else 0), 1, 2 + (1 if i in (1, 2) else 0), tiara)
        c.blk(cx + 0.1, cy - 5.9, 2, 2, hexc("e83a5a"))

    def prop(c, b, f):
        hx, hy = b.hand
        # A black lace fan, flicked open.
        c.poly([(hx + 0.5, hy + 0.5), (hx - 1.5, hy - 4), (hx + 1.5, hy - 5), (hx + 4.5, hy - 3.5)], hexc("1a1018"))
        for a in (-1.5, 0, 1.5, 3):
            c.line((hx + 0.5, hy + 0.5), (hx + 0.5 + a, hy - 4 + abs(a) * 0.3), hexc("5a3a4a"), 0.25)

    def back_prop(c, b, f):
        if b.mood == "angry":
            hx, hy = b.back_hand
            c.dot(hx, hy, skin)

    return dict(k=14 / 6, sleeve=skin, skin=skin, arm_w=1.4, legs=("skirt", gown, 4), shoes=None, tall=1,
                torso=torso, head=head, prop=prop, back_prop=back_prop, attack="overhead")


# ===================================================================================================
# The Sewers (Velocorp's first set) and the Rehired (ghouls, any set)
# ===================================================================================================

GOB, GOB_LO = hexc("a6d266"), hexc("8cb852")
SHIRT, SHIRT_LO = hexc("cfe0f0"), hexc("9db4cc")
LANYARD = hexc("3a5bd9")


def goblin_ears(c: Cv, b: Body, skin, f: bool, droop=0.0):
    """The intern family's ears, out to the sides (a droop for the tired and the dead)."""
    cx, cy = b.head
    c.poly([(cx - 3.5, cy - 1), (cx - 7.5, cy - 3 + droop), (cx - 6, cy - 1 + droop), (cx - 3.5, cy + 1.5)], lo(skin, 0.82))
    if f:
        c.poly([(cx + 4.5, cy - 1), (cx + 8.5, cy - 3 + droop), (cx + 7, cy - 1 + droop), (cx + 4.5, cy + 1.5)], skin)
        c.dot(cx + 6, cy - 1 + droop * 0.5, lo(skin, 0.7))


def sewer_spitter():
    """Municipal waste with ambitions: a purple sludge blob in a stolen traffic cone, on two
    pseudopods. It swells up, then spits."""
    slime, slime_hi, slime_lo, slime_dk = hexc("8e5cae"), hexc("c09ae0"), hexc("643c84"), hexc("40245a")
    glow, glow_hi = hexc("9cf06a"), hexc("e4ffc0")
    cone, cone_lo, band = hexc("f27a2a"), hexc("b8501a"), hexc("fff0dc")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.2 if b.mood == "swell" else 0.0
        c.disc(cx, b.y1 - 2, 7 + swell, slime_lo, 6 + swell)                       # the bulk, bottom-heavy
        c.disc(cx + 0.6, b.y1 - 2.6, 6.2 + swell, slime, 5.2 + swell)
        c.disc(cx + 2.5, b.y0 + 4, 1.8, slime_hi, 1.3)                              # wet sheen
        c.px(cx + 3, b.y0 + 3.5, WHITE)
        for (x, y, r) in ((cx - 3, b.y1 - 1, 0.9), (cx + 2.5, b.y1 + 0.5, 0.7), (cx - 0.5, b.y0 + 6, 0.6)):
            c.disc(x, y, r, glow)                                                    # toxic bubbles
        c.rect(cx - 5.5, b.y1 + 2, cx - 4.5, b.y1 + 4.5, slime_dk)                  # drips
        c.rect(cx + 4.5, b.y1 + 2, cx + 5, b.y1 + 5.5, slime_dk)
        c.px(cx + 4.7, b.y1 + 5.5, glow)
        if f:
            c.rect(cx - 4, b.y0 + 2, cx - 2, b.y0 + 2.5, lo(slime, 0.85))           # a hi-vis armband, digested
            c.rect(cx - 4, b.y0 + 3, cx - 2, b.y0 + 3.5, hexc("d8f040"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 2
        c.disc(cx, cy, 5.0, slime_lo, 4.4)
        c.disc(cx + 0.5, cy - 0.4, 4.4, slime, 3.8)
        # A traffic cone worn at an angle, "borrowed" from a road crew, sinking in.
        tilt = -1 if b.mood == "swell" else 0
        bx = cx - 2.5 + tilt
        c.poly([(bx - 3, cy - 2.5), (bx + 2.5, cy - 3.5), (bx - 2 + tilt, cy - 9.5)], cone)
        c.poly([(bx - 3, cy - 2.5), (bx - 0.6, cy - 2.9), (bx - 2 + tilt, cy - 9.5)], cone_lo)
        c.line((bx - 2.2, cy - 5.5), (bx + 0.6, cy - 6.0), band, 0.7)
        c.line((bx - 3.8, cy - 2.4), (bx + 3.4, cy - 3.7), cone_lo, 0.6)
        if not f:
            return
        # Two big wet eyes, slightly different sizes.
        for (ex, r) in ((cx + 0.8, 1.5), (cx + 3.6, 1.2)):
            c.disc(ex, cy - 1.2, r, WHITE)
            if b.mood == "dead":
                c.line((ex - r, cy - 1.2), (ex + r, cy - 1.2), EYE, 0.4)
            elif b.mood != "hurt":
                c.disc(ex + 0.5, cy - 1.0, r * 0.5, EYE)
            else:
                c.px(ex, cy - 1.2, EYE)
        if b.mood in ("swell", "spit"):
            c.disc(cx + 2.5, cy + 1.5, 1.8, slime_dk, 1.5)                          # mouth, full / open
            c.disc(cx + 2.7, cy + 1.6, 1.1, glow, 0.9)
            if b.mood == "spit":
                c.disc(cx + 5.5, cy + 1.2, 1.3, glow)                                # the gob, leaving
                c.px(cx + 5.8, cy + 0.8, glow_hi)
        elif b.mood == "hurt":
            c.rect(cx + 1, cy + 1.5, cx + 3.5, cy + 2, slime_dk)
        else:
            c.rect(cx + 0.5, cy + 1.5, cx + 3.5, cy + 2, slime_dk)                  # a wide, wet grin
            c.px(cx + 1.5, cy + 2.5, glow)

    def prop(c, b, f):
        if b.mood == "swell":
            hx, hy = b.hand
            c.disc(hx + 1, hy, 1.0, glow)                                            # gathering a handful too

    return dict(k=1.0, sleeve=slime, skin=slime, hand_col=slime_lo, arm_w=1.6, legs=("skirt", slime_lo, 3),
                shoes=None, wide=1, torso=torso, head=head, prop=prop, attack="spit")


def rehired_intern():
    """An Unpaid Intern, back from the dead on a zero-hours contract: grey-green, stapled together,
    the same lanyard, a fresh REHIRED sticker. Shambles with its arms out."""
    skin, skin_lo = hexc("9aac84"), hexc("75866a")
    shirt, stain, rot = hexc("b9c6cc"), hexc("8a7a5a"), hexc("5c6a52")

    def torso(c, b, f):
        coat(c, b, shirt)
        for (x, y) in ((b.x0 + 2, b.y1 - 2), (b.x1 - 3, b.y0 + 3), (b.x0 + 5, b.y1 - 1)):
            c.rect(x, y, x + 1, y + 1, stain)                                        # what the hours did
        c.rect(b.x0 + 1, b.y1, b.x0 + 2, b.y1 + 1, shirt)                            # torn hem
        c.dot(b.x1 - 1, b.y1 + 1, shirt)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx - 2, b.y0), (cx, b.y0 + 5), LANYARD, 0.7)                     # the lanyard
            c.line((cx + 2, b.y0), (cx, b.y0 + 5), LANYARD, 0.7)
            card(c, cx - 1, b.y0 + 5, 3, 2, hexc("d03a3a"), WHITE)                   # REHIRED sticker
            c.rect(cx, b.y0 + 6, cx + 2, b.y0 + 6, hexc("d03a3a"))
            c.rect(b.x0 + 1, b.y0 + 2, b.x0 + 2, b.y0 + 4, rot)                      # a hole, with a rib
            c.dot(b.x0 + 1, b.y0 + 3, BONE)

    def head(c, b, f):
        cx, cy = b.head
        goblin_ears(c, b, skin, f, droop=1.5)
        face(c, b, skin, front=f, mouth=hexc("3a2a2a"))
        if f:
            if b.mood != "dead":
                c.blk(cx + 2, cy, max(1, round(c.k * 0.75)), max(1, round(c.k * 0.75)) + 1, hexc("e8f0d8"))  # glazed eye
            c.line((cx - 2, cy - 3), (cx + 2, cy - 2), skin_lo, 0.5)                 # staples across the brow
            for x in (cx - 1, cx + 1):
                c.px(x, cy - 2.6, STEEL)
            c.dot(cx + 3, cy + 2, skin_lo)
        else:
            c.dot(cx - 1, cy - 2, skin_lo)
            c.line((cx - 3, cy), (cx + 1, cy - 3), skin_lo, 0.5)

    rest = dict(hand=(25, 15), back_hand=(23, 16))
    return dict(k=1.0, sleeve=shirt, skin=skin, legs=("trousers", hexc("4a4960")), shoes=hexc("2a2620"),
                torso=torso, head=head, attack="lunge", rest=rest)


def crispy_rehire():
    """Rehired after a workplace fire: charred black, embers in the cracks, still smoking, singed
    lanyard. Small and quick."""
    char, char_hi, ember, ember_hi = hexc("3e322e"), hexc("5a4a42"), hexc("ff7a2a"), hexc("ffd070")
    shirt, smoke = hexc("5c5450"), hexc("9a9490")

    def torso(c, b, f):
        coat(c, b, shirt)
        for (x, y) in ((b.x0 + 2, b.y0 + 3), (b.x1 - 2, b.y1 - 2), (b.x0 + 4, b.y1 - 1)):
            c.rect(x, y, x + 1, y + 1, char)                                         # burnt through
            c.px(x + 0.5, y + 0.5, ember)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx - 2, b.y0), (cx, b.y0 + 4), hexc("2a2a3a"), 0.6)              # what's left of the lanyard
            c.rect(cx - 1, b.y0 + 4, cx + 1, b.y0 + 5, hexc("8a7a6a"))

    def head(c, b, f):
        cx, cy = b.head
        goblin_ears(c, b, char_hi, f, droop=0.5)
        face(c, b, char, front=f, eyes=ember, mouth=ember)
        if f:
            c.line((cx - 2, cy - 1), (cx - 3, cy + 2), ember, 0.4)                    # glowing cracks
            c.line((cx + 3, cy - 3), (cx + 2, cy - 1), ember, 0.4)
            if b.mood == "angry":
                c.px(cx + 1, cy, ember_hi)
        for i, (dx, top) in enumerate(((-2, -6), (0, -7), (2, -6))):                   # singed spikes
            c.line((cx + dx, cy - 3), (cx + dx + (1 if i % 2 else -1) * 0.5, cy + top), char, 0.8)
        # Still smoking.
        drift = {"angry": 1, "hurt": -1}.get(b.mood, 0)
        for (dx, dy, r) in ((-1, -9, 1.0), (1, -11, 1.3), (-1, -13.5, 0.9)):
            if b.mood != "dead" or dy > -10:
                c.disc(cx + dx + drift, cy + dy, r, smoke)

    rest = dict(hand=(24, 16), back_hand=(21, 17))
    return dict(k=5 / 6, sleeve=shirt, skin=char, hand_col=char_hi, legs=("trousers", hexc("2e2a2a")),
                shoes=hexc("1a1614"), torso=torso, head=head, attack="lunge", rest=rest)


def shift_supervisor():
    """An Unpaid Intern who survived long enough to be promoted, at the same salary: stockier, a
    supervisor's white hard hat with a headlamp, a hi-vis vest over a short-sleeved shirt and a tie
    that stops at the belly, a tool belt, a clipboard, and the megaphone it hits you with."""
    vest, vest_hi, vest_lo = hexc("f2861e"), hexc("ffb04a"), hexc("b85a14")
    stripe, stripe_lo = hexc("e8f0f2"), hexc("a8b4ba")
    hat, hat_lo, hat_hi = hexc("eceae2"), hexc("b4b0a4"), hexc("ffffff")
    tie, belt, buckle = hexc("c0392b"), hexc("4a3222"), hexc("d4af37")
    horn, horn_lo, horn_band = hexc("f4f2ec"), hexc("b8b4aa"), hexc("d83a2a")
    skin, skin_lo, brow = GOB, hexc("78a046"), hexc("3a4a22")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 1
        coat(c, b, SHIRT)
        c.disc(cx + 1, b.y1 - 2.5, 5.6, SHIRT, 3.6)                                   # the belly, promoted
        # The vest: two panels open over the shirt, one silver band round the middle.
        c.rect(b.x0, b.y0 + 0.5, cx - 1.5, b.y1, vest)
        c.rect(cx + 2.5, b.y0 + 0.5, b.x1, b.y1, vest)
        c.rect(b.x0, b.y0 + 0.5, b.x0 + 1, b.y1, vest_lo)
        c.rect(cx + 2.5, b.y0 + 0.5, cx + 3, b.y1, vest_hi)
        c.rect(b.x0, b.y1 - 3.2, cx - 1.5, b.y1 - 2.4, stripe)
        c.rect(cx + 2.5, b.y1 - 3.2, b.x1, b.y1 - 2.4, stripe)
        c.rect(b.x0, b.y1 - 2.4, cx - 1.5, b.y1 - 2.2, stripe_lo)
        if f:
            c.poly([(cx - 0.6, b.y0), (cx + 1.6, b.y0), (cx + 1.9, b.y0 + 5.5), (cx + 0.5, b.y0 + 6.5),
                    (cx - 0.9, b.y0 + 5.5)], tie)                                     # a tie that gives up early
            c.rect(cx - 0.2, b.y0 + 0.2, cx + 1.2, b.y0 + 0.9, lo(tie, 0.7))
            c.rect(cx + 3.5, b.y0 + 2, cx + 4.6, b.y0 + 3, PAPER)                     # pens, in the vest pocket
            c.px(cx + 3.8, b.y0 + 1.6, hexc("3a6ad0"))
            c.px(cx + 4.3, b.y0 + 1.6, tie)
        else:
            c.rect(cx - 1.5, b.y0 + 0.5, cx + 2.5, b.y1, vest)                        # the back panel
            c.rect(b.x0 + 1, b.y0 + 2.5, b.x1 - 1, b.y0 + 4.5, hexc("2a2a30"))        # SUPERVISOR, across the back
            for i in range(int(b.x0 + 2), int(b.x1 - 1)):
                c.px(i + 0.2, b.y0 + 3.3, hexc("ffd34d"))
            c.rect(b.x0, b.y1 - 3.2, b.x1, b.y1 - 2.4, stripe)
        # The tool belt: a buckle, a tape measure and keys nobody has the locks for.
        c.rect(b.x0 - 0.3, b.y1, b.x1 + 0.3, b.y1 + 0.8, belt)
        if f:
            c.rect(cx, b.y1, cx + 1, b.y1 + 0.8, buckle)
            c.rect(b.x0 + 0.5, b.y1 + 0.4, b.x0 + 2.2, b.y1 + 2, hexc("f2c81e"))
            c.px(b.x0 + 1.2, b.y1 + 1, hexc("2a2a30"))
            c.px(b.x1 - 1, b.y1 + 1.2, STEEL)
            c.px(b.x1 - 0.6, b.y1 + 1.8, STEEL_HI)

    def head(c, b, f):
        cx, cy = b.head
        goblin_ears(c, b, skin, f)
        face(c, b, skin, front=False)
        if f:
            # Drawn by hand at this size: two tired eyes under one brow, a nose that has seen things,
            # and an underbite with two little tusks.
            if b.mood == "dead":
                for ex in (cx - 0.2, cx + 2.6):
                    c.rect(ex, cy + 0.4, ex + 1.6, cy + 0.9, EYE)
            else:
                for ex in (cx - 0.4, cx + 2.6):
                    c.rect(ex, cy, ex + 1.6, cy + 1.4, WHITE)
                    c.px(ex + 1.2, cy + 0.8, EYE)
                    c.px(ex + 1.2, cy + 1.6, skin_lo)                                    # the bags
                    c.px(ex + 0.2, cy + 1.6, skin_lo)
                y = cy - 0.6
                c.line((cx - 0.8, y + (0.6 if b.mood == "angry" else 0)), (cx + 4.4, y), brow, 0.6)
            c.rect(cx + 1.6, cy + 1.4, cx + 2.4, cy + 2.2, skin_lo)                    # the nose
            if b.mood == "angry":
                c.rect(cx + 0.2, cy + 2.6, cx + 3.6, cy + 4.0, hexc("3a1010"))          # shouting
                c.rect(cx + 0.6, cy + 3.4, cx + 3.2, cy + 4.0, hexc("c04a4a"))
            else:
                c.rect(cx + 0.4, cy + 3.0, cx + 3.4, cy + 3.2, hexc("4a1a1a"))
            c.px(cx + 0.6, cy + 2.6, WHITE)
            c.px(cx + 3.0, cy + 2.6, WHITE)
        # The supervisor's white hard hat (the crew's are yellow), a ridge, a brim and a headlamp.
        c.disc(cx, cy - 3.6, 4.6, hat_lo, 2.6)
        c.disc(cx + 0.3, cy - 4.0, 4.0, hat, 2.3)
        c.rect(cx - 5.2, cy - 2.4, cx + 5.4, cy - 1.8, hat_lo)
        c.rect(cx - 4.8, cy - 2.4, cx + 5.0, cy - 2.2, hat)
        c.rect(cx - 2.6, cy - 5.6, cx - 1.8, cy - 3.2, hat_hi)                          # the shine
        if f:
            c.rect(cx + 2.2, cy - 4.4, cx + 4.0, cy - 2.8, hexc("3a3a44"))
            c.rect(cx + 3.0, cy - 4.0, cx + 3.8, cy - 3.2, hexc("fff3a0"))
        else:
            c.rect(cx - 2, cy - 4.6, cx + 1, cy - 3.6, hexc("3a8a3a"))                  # a safety sticker: 0 DAYS

    def prop(c, b, f):
        # The megaphone: a handle in the fist and the bell pointing where it swings.
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        qx, qy = -uy, ux
        hx, hy = b.hand[0] + 0.5, b.hand[1] + 1
        base = (hx + ux * 0.5, hy + uy * 0.5)
        bell = (hx + ux * 8.0, hy + uy * 8.0)
        c.poly([(base[0] + qx * 1.3, base[1] + qy * 1.3), (base[0] - qx * 1.3, base[1] - qy * 1.3),
                (bell[0] - qx * 3.4, bell[1] - qy * 3.4), (bell[0] + qx * 3.4, bell[1] + qy * 3.4)], horn)
        c.poly([(base[0] - qx * 1.3, base[1] - qy * 1.3), (base[0] - qx * 0.4, base[1] - qy * 0.4),
                (bell[0] - qx * 1.2, bell[1] - qy * 1.2), (bell[0] - qx * 3.4, bell[1] - qy * 3.4)], horn_lo)
        mid = (hx + ux * 4.5, hy + uy * 4.5)
        c.line((mid[0] + qx * 2.3, mid[1] + qy * 2.3), (mid[0] - qx * 2.3, mid[1] - qy * 2.3), horn_band, 1.0)
        c.line((bell[0] + qx * 3.4, bell[1] + qy * 3.4), (bell[0] - qx * 3.4, bell[1] - qy * 3.4), horn_band, 0.8)
        c.dot(hx - 0.2, hy - 0.2, hexc("2a2a30"))                                     # the trigger grip

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        card(c, hx - 2.5, hy - 2, 3, 4.5, hexc("9a7a4a"), PAPER, PAPER_LO)            # the clipboard
        c.rect(hx - 1.6, hy - 2.4, hx - 0.4, hy - 1.8, STEEL)

    rest = dict(hand=(23, 18), back_hand=(8, 18))
    return dict(k=8 / 6, sleeve=SHIRT, skin=skin, legs=("trousers", hexc("3e4256")), shoes=hexc("5a3a1e"),
                shoe_glint=hexc("8a6a3e"), wide=2, arm_w=2.2, torso=torso, head=head, prop=prop,
                back_prop=back_prop, attack="overhead", rest=rest, volume=True, head_scale=1.0, leg=1,
                headroom=2)


def regional_manager():
    """The Sewers' boss: a corner office that is also a drain. A suit worn under chest waders, a
    comb-over held down by sweat, a name plate, and a plunger carried like a sceptre."""
    skin, hair = hexc("e2b090"), hexc("6a5440")
    suit, suit_hi, shirt, tie = hexc("2f3a66"), hexc("44528a"), hexc("ece8dc"), hexc("b82a2a")
    wader, wader_lo, wader_hi = hexc("4f5e3a"), hexc("3a4628"), hexc("6a7a4c")
    wood, cup, cup_lo = hexc("a87a48"), hexc("c8283a"), hexc("8a1a2a")

    def torso(c, b, f):
        coat(c, b, suit)
        c.rect(b.x1 - 2, b.y0 + 2, b.x1, b.y1, suit_hi)
        cx = (b.x0 + b.x1) / 2 + 1
        if f:
            c.poly([(cx - 2.5, b.y0), (cx + 2.5, b.y0), (cx, b.y0 + 6)], shirt)
            c.poly([(cx - 0.7, b.y0 + 0.5), (cx + 0.7, b.y0 + 0.5), (cx + 0.9, b.y0 + 6), (cx, b.y0 + 7),
                    (cx - 0.9, b.y0 + 6)], tie)
            c.line((cx - 2.5, b.y0), (cx - 0.8, b.y0 + 6), lo(suit, 0.6), 0.5)       # lapels
            c.line((cx + 2.5, b.y0), (cx + 0.8, b.y0 + 6), lo(suit, 0.6), 0.5)
            c.rect(b.x0 + 1.5, b.y0 + 4, b.x0 + 4.5, b.y0 + 5, GOLD)                 # name plate: REGIONAL
            c.rect(b.x0 + 2, b.y0 + 4.4, b.x0 + 4, b.y0 + 4.6, GOLD_LO)
        # Chest waders up to the ribs, braces over the suit.
        c.rect(b.x0 - 0.5, b.y0 + 7, b.x1 + 0.5, b.y1 + 1, wader)
        c.rect(b.x0 - 0.5, b.y0 + 7, b.x0 + 1, b.y1 + 1, wader_lo)
        c.rect(b.x0 + 2, b.y0 + 7.5, b.x1 - 2, b.y0 + 8, wader_hi)
        for x in (b.x0 + 2, b.x1 - 3):
            c.rect(x, b.y0, x + 0.7, b.y0 + 7, wader_lo)
        if f:
            c.px(b.x0 + 3, b.y0 + 10, hexc("8a9a5a"))                                 # a damp stain, rising
            c.px(b.x1 - 3, b.y1 - 1, hexc("2a3420"))

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f, r=4.7)
        if f:
            c.poly([(cx - 4, cy - 2.5), (cx - 2, cy - 4.8), (cx + 3.5, cy - 4.4), (cx + 4, cy - 3.5),
                    (cx - 2, cy - 3.6)], hair)                                         # the comb-over
            c.rect(cx - 4.5, cy - 2.5, cx - 3.5, cy + 1.5, hair)
            if b.mood not in ("dead",):
                c.blk(cx - 0.3, cy + 1.5, round(3.6 * c.k), 2, hair)                  # moustache
                c.blk(cx - 0.6, cy + 1.9, 2, 1, lo(hair, 0.8))
            c.px(cx + 4, cy - 1.5, hexc("bfe6ff"))                                     # sweat
            c.px(cx + 4.2, cy - 0.8, hexc("bfe6ff"))
            if b.mood == "angry":
                for ex in (cx, cx + 2):
                    c.blk(ex - 0.4, cy - 0.9, round(1.4 * c.k), 1, lo(hair, 0.7))
        else:
            c.disc(cx - 0.3, cy - 0.2, 4.4, hair)
            c.disc(cx + 0.6, cy - 2.6, 2.4, skin)                                     # the reason for the comb-over
        c.blk(cx - 2.5, cy + 4.3, round(4 * c.k), 1, lo(skin, 0.8))                   # jowls

    def prop(c, b, f):
        tip = held_line(c, b, 11, wood, None, 0.9)                                     # the plunger
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        ux, uy = ax / n, ay / n
        px_, py_ = -uy, ux
        c.poly([(tip[0] + px_ * 1.2, tip[1] + py_ * 1.2), (tip[0] - px_ * 1.2, tip[1] - py_ * 1.2),
                (tip[0] + ux * 3 - px_ * 2.8, tip[1] + uy * 3 - py_ * 2.8),
                (tip[0] + ux * 3 + px_ * 2.8, tip[1] + uy * 3 + py_ * 2.8)], cup)
        c.line((tip[0] + ux * 3 - px_ * 2.8, tip[1] + uy * 3 - py_ * 2.8),
               (tip[0] + ux * 3 + px_ * 2.8, tip[1] + uy * 3 + py_ * 2.8), cup_lo, 0.6)

    def back_prop(c, b, f):
        hx, hy = b.back_hand
        c.rect(hx - 1, hy - 0.5, hx + 1.5, hy + 2, WHITE)                               # a mug: #1 REGIONAL
        c.rect(hx + 1.5, hy, hx + 2.2, hy + 1.2, PAPER_LO)
        c.px(hx, hy + 0.6, tie)

    rest = dict(aim=(0.25, -1.0))
    return dict(k=14 / 6, sleeve=suit, skin=skin, legs=("trousers", wader), shoes=wader_lo, shoe_glint=wader_hi,
                wide=2, tall=1, arm_w=1.8, torso=torso, head=head, prop=prop, back_prop=back_prop,
                attack="overhead", rest=rest)


# ===================================================================================================
# Staff (not enemies): drawn on the same rig, played by props in game
# ===================================================================================================

def concierge():
    """The Green Room concierge: a System AI service unit in a hotel uniform. The head is a little
    terminal (cyan face, like the menus), a pillbox hat on top, burgundy tails, gold frogging, white
    gloves. Idles politely; "windup" is the wave it gives a contestant who walks up."""
    jacket, jacket_hi, jacket_lo = hexc("7e2438"), hexc("a03650"), hexc("561626")
    case, case_hi, case_lo = hexc("3d4452"), hexc("596274"), hexc("272c36")
    glass, face_c = hexc("0b2228"), hexc("5ff0ff")
    glove = hexc("f4f2ec")

    def torso(c, b, f):
        coat(c, b, jacket)
        c.rect(b.x1 - 2, b.y0 + 1, b.x1, b.y1, jacket_hi)
        c.poly([(b.x0, b.y1 - 1), (b.x0 + 3, b.y1 - 1), (b.x0 + 1, b.y1 + 5), (b.x0 - 1.5, b.y1 + 4)], jacket_lo)  # tails
        c.rect(b.x0 - 0.5, b.y0, b.x0 + 2, b.y0 + 1, GOLD)                                 # epaulettes
        c.rect(b.x1 - 1.5, b.y0, b.x1 + 0.5, b.y0 + 1, GOLD)
        if f:
            cx = (b.x0 + b.x1) / 2 + 1
            c.poly([(cx - 2, b.y0), (cx + 2, b.y0), (cx, b.y0 + 4)], WHITE)
            c.poly([(cx - 2, b.y0 + 0.5), (cx, b.y0 + 1.3), (cx - 2, b.y0 + 2)], hexc("d4af37"))  # bow tie
            c.poly([(cx + 2, b.y0 + 0.5), (cx, b.y0 + 1.3), (cx + 2, b.y0 + 2)], hexc("d4af37"))
            for y in range(int(b.y0 + 4), int(b.y1 - 1), 2):                                  # gold frogging
                c.line((cx - 2.5, y), (cx + 2.5, y), GOLD_LO, 0.5)
                c.px(cx - 2.5, y, GOLD)
                c.px(cx + 2.5, y, GOLD)
            card(c, b.x0 + 1, b.y0 + 3, 2, 1, GOLD_LO, GOLD)                                  # name badge
        c.rect(b.x0, b.y1, b.x1, b.y1, jacket_lo)

    def head(c, b, f):
        cx, cy = b.head
        # The terminal head, slightly wider than tall, with a little antenna.
        c.rect(cx - 4.5, cy - 3.5, cx + 4, cy + 3, case_lo)
        c.rect(cx - 4, cy - 3.5, cx + 4, cy + 2.5, case)
        c.rect(cx + 3, cy - 3, cx + 4, cy + 2.5, case_hi)
        c.rect(cx - 1, cy + 3, cx + 1, cy + 4, case_lo)                                        # neck
        # Pillbox hat with a gold band.
        c.rect(cx - 2.5, cy - 6.5, cx + 2, cy - 4, jacket)
        c.rect(cx - 2.5, cy - 4.8, cx + 2, cy - 4.2, GOLD)
        c.rect(cx + 1, cy - 6.5, cx + 2, cy - 4, jacket_hi)
        if not f:
            c.rect(cx - 3, cy - 2.5, cx + 3, cy + 1.5, case_lo)                                # vents on the back
            return
        c.rect(cx - 3, cy - 2.5, cx + 3, cy + 1.5, glass)
        if b.mood == "dead":
            for ex in (cx - 1.5, cx + 1.5):
                c.line((ex - 0.8, cy - 1.5), (ex + 0.8, cy), face_c, 0.4)
                c.line((ex - 0.8, cy), (ex + 0.8, cy - 1.5), face_c, 0.4)
            return
        if b.mood == "hurt":
            c.blk(cx - 2, cy - 0.5, round(4.5 * c.k), 1, face_c)
            return
        u = max(1, round(c.k))
        for ex in (cx - 2, cx + 1):
            if b.mood == "angry":                                                               # the wave: ^ ^
                c.blk(ex, cy - 1, u, u, face_c)
                c.blk(ex + 1, cy - 2, u, u, face_c)
                c.blk(ex + 2, cy - 1, u, u, face_c)
            else:
                c.blk(ex + 1, cy - 2, u, 2 * u, face_c)
        c.blk(cx - 1, cy + 0.5, u, u, face_c)                                                    # the smile
        c.blk(cx, cy + 1, 3 * u, u, face_c)
        c.blk(cx + 3, cy + 0.5, u, u, face_c)
        c.blk(cx - 3, cy - 2.5, u, u, hexc("2a5a64"))                                          # glare

    rest = dict(hand=(21, 19), back_hand=(10, 19))
    return dict(k=1.0, sleeve=jacket, skin=case, hand_col=glove, legs=("trousers", hexc("1e1a24")),
                shoes=hexc("100c10"), shoe_glint=GOLD, torso=torso, head=head, attack="overhead", rest=rest)


# ===================================================================================================
# The Sewers: more of the locals
# ===================================================================================================

def pipe_rat():
    """A sewer rat the size of a dog, on its hind legs, in a hi-vis sash someone put on it as a joke.
    It crouches, then pounces."""
    fur, fur_hi, fur_lo = hexc("7a6a5c"), hexc("9c8a78"), hexc("54483e")
    pink, vis = hexc("e89aa0"), hexc("d8f040")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        c.disc(cx, b.y1 - 3, 5.5, fur_lo, 6)                                       # a pear of a body
        c.disc(cx + 0.5, b.y1 - 3.4, 4.8, fur, 5.3)
        c.disc(cx + 1.6, b.y1 - 1.5, 2.6, fur_hi, 3.0)                              # pale belly
        if f:
            c.line((cx - 4, b.y0 + 2), (cx + 4, b.y1 - 2), vis, 1.0)                 # the sash
            c.px(cx, b.y0 + 5.5, hexc("f4f4f4"))

    def head(c, b, f):
        cx, cy = b.head
        cy += 2
        c.disc(cx - 2.5, cy - 4, 1.8, fur_lo)                                       # ears
        c.disc(cx - 2.5, cy - 4, 1.0, pink)
        c.disc(cx, cy, 3.6, fur_lo, 3.2)
        c.disc(cx + 0.4, cy - 0.3, 3.1, fur, 2.7)
        if f:
            c.disc(cx + 1.5, cy - 4.2, 1.8, fur_lo)
            c.disc(cx + 1.5, cy - 4.2, 1.0, pink)
            c.poly([(cx + 2, cy - 1.5), (cx + 7.5, cy + 0.8), (cx + 2, cy + 2)], fur)  # the snout
            c.disc(cx + 7.3, cy + 0.7, 0.8, pink)
            c.px(cx + 3, cy + 2.6, WHITE)                                            # buck teeth
            c.px(cx + 3.5, cy + 2.6, WHITE)
            eye = hexc("ff4a3a") if b.mood == "angry" else EYE
            if b.mood == "dead":
                c.line((cx + 1, cy - 1), (cx + 2.5, cy - 1), EYE, 0.4)
            else:
                c.disc(cx + 1.8, cy - 1, 0.8, eye)
            for dy in (-0.4, 0.8):
                c.line((cx + 5, cy + 1), (cx + 8.5, cy + 1 + dy * 2), lo(fur, 0.5), 0.3)  # whiskers
        else:
            c.disc(cx + 1.5, cy - 4.2, 1.8, fur_lo)

    def back_prop(c, b, f):
        x, y = b.x0 + 1, b.y1 - 1
        pts = [(x, y), (x - 3, y + 2), (x - 6, y + 1), (x - 8, y - 2), (x - 9, y - 5)]
        for p0, p1 in zip(pts, pts[1:]):
            c.line(p0, p1, pink, 0.9)                                                 # the tail

    rest = dict(hand=(21, 17), back_hand=(11, 17))
    return dict(k=5 / 6, sleeve=fur, skin=fur, hand_col=pink, arm_w=1.4, legs=("trousers", fur_lo),
                shoes=pink, torso=torso, head=head, back_prop=back_prop, attack="lunge", rest=rest)


def fatberg():
    """A congealed mass of grease, wet wipes and regret, wearing a lost rubber duck. It quivers, then
    bursts sludge in every direction."""
    fat, fat_hi, fat_lo, fat_dk = hexc("c8b47a"), hexc("ece0a8"), hexc("94844e"), hexc("5e5230")
    wipe, duck, beak = hexc("f2f0e8"), hexc("f4d02a"), hexc("f0802a")

    def torso(c, b, f):
        cx = (b.x0 + b.x1) / 2 + 0.5
        swell = 1.5 if b.mood == "swell" else 0.0
        c.disc(cx, b.y1 - 2, 8 + swell, fat_dk, 6.5 + swell)
        c.disc(cx + 0.6, b.y1 - 2.8, 7.2 + swell, fat_lo, 5.8 + swell)
        c.disc(cx + 1.2, b.y1 - 3.6, 6.0 + swell, fat, 4.8 + swell)
        c.disc(cx + 3, b.y0 + 4, 1.6, fat_hi, 1.1)
        for (x, y) in ((cx - 5, b.y1 - 3), (cx + 2, b.y1), (cx - 1, b.y0 + 5)):
            c.rect(x, y, x + 2, y + 1, wipe)                                          # wet wipes, embedded
            c.px(x + 1, y + 1, PAPER_LO)
        c.disc(cx - 3, b.y1 + 1, 0.9, hexc("6a8fd0"))                                 # a bottle cap
        c.rect(cx - 6, b.y1 + 2, cx - 5, b.y1 + 5, fat_dk)                            # drips
        c.rect(cx + 5, b.y1 + 2, cx + 5.5, b.y1 + 4.5, fat_dk)

    def head(c, b, f):
        cx, cy = b.head
        cy += 3
        c.disc(cx, cy, 5.0, fat_lo, 4.2)
        c.disc(cx + 0.5, cy - 0.4, 4.3, fat, 3.6)
        dx = -2 if b.mood == "swell" else 0
        c.disc(cx - 1 + dx, cy - 5, 2.0, duck, 1.6)                                    # the duck, perched
        c.disc(cx + 0.6 + dx, cy - 6.5, 1.3, duck)
        c.rect(cx + 1.6 + dx, cy - 6.5, cx + 2.6 + dx, cy - 6, beak)
        c.px(cx + 1 + dx, cy - 7, EYE)
        if not f:
            return
        for (ex, r) in ((cx + 0.5, 1.2), (cx + 3.2, 1.4)):
            c.disc(ex, cy - 0.6, r, hexc("fff8d8"))
            if b.mood == "dead":
                c.line((ex - r, cy - 0.6), (ex + r, cy - 0.6), EYE, 0.4)
            elif b.mood != "hurt":
                c.disc(ex + 0.4, cy - 0.4, r * 0.5, EYE)
        if b.mood in ("swell", "spit"):
            c.disc(cx + 2, cy + 2, 1.6, fat_dk, 1.3)
            if b.mood == "spit":
                c.disc(cx + 5, cy + 1.6, 1.2, fat_hi)
        else:
            c.rect(cx + 0.5, cy + 2, cx + 3, cy + 2.4, fat_dk)

    return dict(k=8 / 6, sleeve=fat, skin=fat, hand_col=fat_lo, arm_w=1.8, legs=("skirt", fat_lo, 3),
                shoes=None, wide=1, torso=torso, head=head, attack="spit")


def drain_unblocker():
    """A contractor from the lowest bidder: blue overalls, a backwards cap, a plunger the length of an
    arm. Winds up, then spins with it like a discus thrower who has given up."""
    skin, hair = hexc("d6a27c"), hexc("3a2a20")
    overall, overall_lo, shirt = hexc("3b5ea8"), hexc("2a4278"), hexc("d8d2c0")
    cap, wood, rubber = hexc("d0482e"), hexc("a8783e"), hexc("b0262a")

    def torso(c, b, f):
        coat(c, b, shirt)
        c.rect(b.x0 + 1, b.y0 + 3, b.x1 - 1, b.y1, overall)                          # the bib
        c.rect(b.x0 + 1, b.y0 + 3, b.x0 + 2, b.y1, overall_lo)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx - 3, b.y0), (cx - 3, b.y0 + 3), overall, 0.8)                 # straps
            c.line((cx + 3, b.y0), (cx + 3, b.y0 + 3), overall, 0.8)
            c.dot(cx - 3, b.y0 + 3, GOLD)
            c.dot(cx + 3, b.y0 + 3, GOLD)
            c.rect(cx - 1, b.y0 + 5, cx + 1, b.y0 + 7, overall_lo)                   # pocket, with a wrench
            c.line((cx, b.y0 + 4), (cx, b.y0 + 6), STEEL, 0.5)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, front=f)
        c.disc(cx - 0.5, cy - 3, 4.2, cap, 2.2)                                       # backwards cap
        c.rect(cx - 6, cy - 3, cx - 3, cy - 2, lo(cap, 0.75))                         # the peak, behind
        if f:
            c.rect(cx - 4, cy - 1, cx - 3, cy + 2, hair)
            c.rect(cx, cy + 3, cx + 3, cy + 3.5, lo(hair, 0.9))                       # stubble
        else:
            c.disc(cx, cy, 4.0, hair)
            c.disc(cx - 0.5, cy - 3, 4.2, cap, 2.2)

    def prop(c, b, f):
        tip = held_line(c, b, 9, wood, w=0.9)                                         # the plunger
        ax, ay = b.aim
        n = math.hypot(ax, ay) or 1.0
        c.disc(tip[0] + ax / n, tip[1] + ay / n, 2.2, rubber, 1.6)
        c.disc(tip[0] + ax / n * 1.4, tip[1] + ay / n * 1.4, 1.4, lo(rubber, 0.7), 1.0)

    rest = dict(hand=(22, 17), back_hand=(10, 18), aim=(0.4, -1.0))
    return dict(k=7 / 6, sleeve=shirt, skin=skin, legs=("trousers", overall), shoes=hexc("3a2a1a"),
                torso=torso, head=head, prop=prop, attack="cleave", rest=rest)


def suit_of_armour():
    """The hallway's decorative suit, still on its rounds. Plate, a visored helm with a red plume and a
    two-handed mace raised over the head before it comes down: the slowest, loudest hit in the house."""
    plate, plate_hi, plate_lo = hexc("9aa4b4"), hexc("d4dae4"), hexc("5c6676")
    plume, wood = hexc("b02630"), hexc("6a4a2e")

    def torso(c, b, f):
        coat(c, b, plate)
        c.rect(b.x0, b.y0, b.x0 + 1, b.y1, plate_lo)
        c.rect(b.x0 - 1, b.y0 - 1, b.x0 + 2, b.y0 + 1, plate_hi)                   # pauldrons
        c.rect(b.x1 - 2, b.y0 - 1, b.x1 + 1, b.y0 + 1, plate_hi)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.line((cx, b.y0 + 1), (cx, b.y1 - 1), plate_hi, 0.6)                 # the breastplate ridge
            for y in range(b.y0 + 3, b.y1, 2):
                c.rect(b.x0 + 1, y, b.x1 - 1, y, plate_lo)                         # lames
        else:
            c.rect(b.x0 + 1, b.y0 + 2, b.x1 - 1, b.y0 + 3, plate_lo)

    def head(c, b, f):
        cx, cy = b.head
        c.disc(cx, cy, 4.4, plate)
        c.disc(cx + 1, cy - 1, 2.0, plate_hi, 1.2)
        c.rect(cx - 1, cy - 8, cx + 1, cy - 4, plume)                              # the plume
        c.disc(cx - 1, cy - 7, 1.6, plume)
        if f:
            c.rect(cx - 3, cy - 0.5, cx + 3, cy + 0.5, hexc("14141c"))              # visor slit
            c.rect(cx - 3, cy + 2, cx + 3, cy + 2.4, plate_lo)
        else:
            c.rect(cx - 3, cy + 1, cx + 3, cy + 2, plate_lo)

    def prop(c, b, f):
        tip = held_line(c, b, 9, wood, w=0.9)                                      # the mace
        c.disc(tip[0], tip[1], 2.4, plate_lo, 1.8)
        c.disc(tip[0] - 0.6, tip[1] - 0.6, 1.0, plate_hi)

    rest = dict(aim=(0.5, -1.0))
    return dict(k=8 / 6, sleeve=plate, skin=plate_lo, hand_col=plate_lo, legs=("trousers", plate_lo),
                shoes=plate_lo, torso=torso, head=head, prop=prop, attack="overhead", rest=rest)


def scullery_maid():
    """Below stairs, underpaid, overarmed: a mob cap, a grey dress, an apron and a paring knife she
    uses three times a second. No wind-up worth the name, not much behind it either."""
    skin, hair = hexc("e8bca0"), hexc("6a3a22")
    dress, dress_lo, apron, cap = hexc("5e5a66"), hexc("44404c"), hexc("ece6da"), hexc("f4f0e8")

    def torso(c, b, f):
        coat(c, b, dress)
        if f:
            cx = (b.x0 + b.x1) // 2 + 1
            c.rect(cx - 3, b.y0 + 1, cx + 2, b.y1 + 2, apron)                       # apron
            c.rect(cx - 3, b.y0 + 1, cx - 2, b.y1 + 2, lo(apron, 0.85))
            c.rect(b.x0 + 1, b.y0 + 4, b.x1 - 1, b.y0 + 4, lo(apron, 0.8))          # the apron string
        else:
            c.line((b.x0 + 2, b.y0 + 4), (b.x0 + 4, b.y0 + 6), apron, 0.6)          # the bow at the back
            c.line((b.x1 - 2, b.y0 + 4), (b.x1 - 4, b.y0 + 6), apron, 0.6)

    def head(c, b, f):
        cx, cy = b.head
        face(c, b, skin, r=3.4, front=f, cheeks=hexc("e89a8a"))
        c.disc(cx, cy - 2.5, 4.4, cap, 2.6)                                         # mob cap
        c.rect(cx - 4, cy - 2, cx + 4, cy - 1.5, lo(cap, 0.85))
        if f:
            c.rect(cx - 4, cy - 1, cx - 3, cy + 2, hair)
            c.rect(cx + 3, cy - 1, cx + 4, cy + 1, hair)
        else:
            c.disc(cx, cy + 0.5, 3.8, hair)
            c.disc(cx, cy - 2.5, 4.4, cap, 2.6)

    def prop(c, b, f):
        held_line(c, b, 4, STEEL, STEEL_HI, 0.5)                                    # paring knife

    rest = dict(aim=(0.8, 0.6))
    return dict(k=1.0, sleeve=dress, skin=skin, legs=("skirt", dress_lo, 3), shoes=hexc("2a2026"),
                torso=torso, head=head, prop=prop, attack="lunge", rest=rest)



NPCS = {"concierge": concierge}


ENEMIES = {
    "sewer_spitter": sewer_spitter, "rehired_intern": rehired_intern, "crispy_rehire": crispy_rehire,
    "shift_supervisor": shift_supervisor, "regional_manager": regional_manager,
    "middle_manager": middle_manager, "reply_all_slinger": reply_all_slinger, "seasonal_temp": seasonal_temp,
    "vp_of_synergy": vp_of_synergy, "hr_rep": hr_rep,
    "brooding_heir": brooding_heir, "grieving_governess": grieving_governess, "period_footman": period_footman,
    "ossuary_curator": ossuary_curator, "script_doctor": script_doctor,
    "background_extra": background_extra, "candle_acolyte": candle_acolyte, "method_actor": method_actor,
    "lady_hollowmere": lady_hollowmere,
    "pipe_rat": pipe_rat, "fatberg": fatberg, "drain_unblocker": drain_unblocker,
    "suit_of_armour": suit_of_armour, "scullery_maid": scullery_maid,
}


# --- Sheets ----------------------------------------------------------------------------------------

def build_enemy_sheet(name: str, spec: dict, out_dir: str) -> dict:
    """Like make_slice.build_sheet, at the enemy's own frame size; the meta adds frame, origin and the
    body radius the sheet is painted for (EnemyBase scales by body_radius / radius)."""
    k = spec["k"]
    top = headroom(spec)
    size = math.ceil(UNIT * k - 1e-6)
    height = math.ceil((UNIT + top) * k - 1e-6)
    origin = origin_of(k, top)
    views = ["front", "back"]
    per_view = {v: frames(spec, v) for v in views}
    names = list(per_view["front"].keys())
    cols = max(len(f) for f in per_view["front"].values())
    sheet = Image.new("RGBA", (cols * size, len(views) * len(names) * height), (0, 0, 0, 0))
    meta = {"columns": cols, "rows": len(views) * len(names), "view_rows": len(names), "anims": {}, "hands": {},
            "frame": (size, height), "origin": origin, "radius": round(6.0 * k, 3)}
    for vi, view in enumerate(views):
        meta["hands"][view] = {}
        for ai, anim in enumerate(names):
            row = vi * len(names) + ai
            hands = []
            for fi, (img, hand) in enumerate(per_view[view][anim]):
                sheet.alpha_composite(ms.outline(img), (fi * size, row * height))
                hands.append((hand[0] - origin[0], hand[1] - origin[1]))
            meta["hands"][view][anim] = hands
            if vi == 0:
                meta["anims"][anim] = {"row": ai, "count": len(per_view[view][anim]),
                                       "fps": ms.ANIM_FPS.get(anim, 8.0), "loop": ms.ANIM_LOOP.get(anim, False)}
    sheet.save(os.path.join(out_dir, name + ".png"))
    return meta


def build(out_dir: str) -> dict:
    return {name: build_enemy_sheet(name, make(), out_dir) for name, make in dict(ENEMIES, **NPCS).items()}
