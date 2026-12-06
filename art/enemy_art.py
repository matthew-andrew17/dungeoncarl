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

    def __init__(self, k: float):
        self.k = k
        self.size = math.ceil(UNIT * k - 1e-6)
        self.img = Image.new("RGBA", (self.size, self.size), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.img)

    def p(self, x: float, y: float) -> tuple[float, float]:
        return ((x + 0.5) * self.k - 0.5, (y + 0.5) * self.k - 0.5)

    def rect(self, x0, y0, x1, y1, col):
        k = self.k
        a, b = math.floor(x0 * k + 1e-6), math.floor(y0 * k + 1e-6)
        c, d = math.ceil((x1 + 1) * k - 1e-6) - 1, math.ceil((y1 + 1) * k - 1e-6) - 1
        if c >= a and d >= b:
            self.draw.rectangle([a, b, c, d], fill=col + (255,))

    def dot(self, x, y, col):
        self.rect(x, y, x, y, col)

    def px(self, x, y, col):
        """One real pixel at a unit position: fine detail on big sprites."""
        X, Y = math.floor(x * self.k + 1e-6), math.floor(y * self.k + 1e-6)
        if 0 <= X < self.size and 0 <= Y < self.size:
            self.img.putpixel((X, Y), col + (255,))

    def disc(self, cx, cy, r, col, ry=None):
        ry = r if ry is None else ry
        pcx, pcy = self.p(cx, cy)
        rx, rry = r * self.k, ry * self.k
        for y in range(int(pcy - rry - 2), int(pcy + rry + 3)):
            for x in range(int(pcx - rx - 2), int(pcx + rx + 3)):
                if ((x - pcx) / max(rx, 0.01)) ** 2 + ((y - pcy) / max(rry, 0.01)) ** 2 <= 1.0:
                    if 0 <= x < self.size and 0 <= y < self.size:
                        self.img.putpixel((x, y), col + (255,))

    def blk(self, x, y, w: int, h: int, col):
        """A block of w x h real pixels at a unit position (faces stay crisp at every size)."""
        X, Y = math.floor(x * self.k + 1e-6), math.floor(y * self.k + 1e-6)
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
        self.hand = (h[0] + self.lean, h[1] + self.bob)
        self.back_hand = (b[0] + self.lean, b[1] + self.bob)
        self.legs = pose.get("legs", (0, 0, 0, 0))
        self.aim = pose.get("aim", (1.0, 0.5))
        self.hem = pose.get("hem", 0)
        self.mood = pose.get("mood", "")


def figure(spec: dict, view: str, pose: dict) -> tuple[Image.Image, tuple[int, int]]:
    c = Cv(spec["k"])
    b = Body(spec, pose)
    front = view == "front"
    sleeve = spec["sleeve"]
    skin = spec.get("hand_col", spec["skin"])

    def arm(sh, hd, col, hand_col):
        c.line(sh, hd, col, spec.get("arm_w", 2.0))
        c.rect(hd[0], hd[1] + 1, hd[0] + 1, hd[1] + 2, hand_col)

    if front:
        arm(b.sh_back, b.back_hand, lo(sleeve), lo(skin, 0.85))
        if spec.get("back_prop"):
            spec["back_prop"](c, b, front)
        legs(c, spec, b)
        spec["torso"](c, b, front)
        spec["head"](c, b, front)
        if spec.get("prop"):
            spec["prop"](c, b, front)
        arm(b.sh_front, b.hand, sleeve, skin)
        if spec.get("grip"):
            spec["grip"](c, b, front)
    else:
        if spec.get("prop"):
            spec["prop"](c, b, front)
        arm(b.sh_front, b.hand, lo(sleeve), lo(skin, 0.85))
        if spec.get("back_prop"):
            spec["back_prop"](c, b, front)
        arm(b.sh_back, b.back_hand, lo(sleeve), lo(skin, 0.85))
        legs(c, spec, b)
        spec["torso"](c, b, front)
        spec["head"](c, b, front)
    hand = (round((b.hand[0] + 1) * c.k), round((b.hand[1] + 1) * c.k))
    return c.img, hand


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
}


def frames(spec: dict, view: str) -> dict[str, list]:
    style = spec["attack"]
    rest = spec.get("rest", {})
    anims: dict[str, list] = {}
    anims["idle"] = [figure(spec, view, dict(rest, bob=bb, hem=0)) for bb in (0, 0, 1, 1)]
    run = []
    for fdx, fl, bdx, bl, bob in RUN:
        run.append(figure(spec, view, dict(rest, bob=bob, legs=(fdx, fl, bdx, bl), hem=-fdx // 2,
                                           hand=(22 - fdx, 19), back_hand=(9 - bdx, 19))))
    anims["run"] = run
    anims["windup"] = [figure(spec, view, dict(p, hem=0)) for p in WINDUP[style]]
    anims["attack"] = [figure(spec, view, dict(p, hem=1)) for p in ATTACK[style]]
    anims["hurt"] = [figure(spec, view, dict(lean=-1, head_dx=-1, hand=(22, 15), back_hand=(7, 15), mood="hurt"))]
    anims["death"] = death(spec, view)
    return anims


def death(spec: dict, view: str):
    """Stagger, kneel, topple and lie flat, as the contestant does, at the enemy's own size."""
    k = spec["k"]
    origin = origin_of(k)
    stagger = figure(spec, view, dict(hand=(22, 15), back_hand=(7, 14), head_dx=-1, lean=-1, mood="hurt"))
    kneel = figure(spec, view, dict(bob=3, legs=(1, 2, -1, 2), hand=(20, 22), back_hand=(10, 22), mood="hurt"))
    standing, _ = figure(spec, view, dict(hand=(21, 12), back_hand=(8, 12), mood="dead"))
    size = standing.width
    topple = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    topple.alpha_composite(standing.rotate(40, resample=Image.NEAREST, center=origin), (round(k), 0))
    flat = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    lying = standing.transpose(Image.ROTATE_90)
    lying = lying.crop(lying.getbbox())
    flat.alpha_composite(lying, (max(0, size // 2 - lying.width // 2), max(0, origin[1] - 1 - lying.height)))
    u = lambda x, y: (round(x * k), round(y * k))
    return [stagger, kneel, (topple, u(14, 22)), (flat, u(16, 26))]


def origin_of(k: float) -> tuple[int, int]:
    size = math.ceil(UNIT * k - 1e-6)
    return (size // 2, math.ceil(29 * k - 1e-6))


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
    for ex in (cx, cx + 2):
        c.blk(ex, cy, e, eh, eyes)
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


ENEMIES = {
    "middle_manager": middle_manager, "reply_all_slinger": reply_all_slinger, "seasonal_temp": seasonal_temp,
    "vp_of_synergy": vp_of_synergy, "hr_rep": hr_rep,
    "brooding_heir": brooding_heir, "grieving_governess": grieving_governess, "period_footman": period_footman,
    "ossuary_curator": ossuary_curator, "script_doctor": script_doctor,
    "background_extra": background_extra, "candle_acolyte": candle_acolyte, "method_actor": method_actor,
    "lady_hollowmere": lady_hollowmere,
}


# --- Sheets ----------------------------------------------------------------------------------------

def build_enemy_sheet(name: str, spec: dict, out_dir: str) -> dict:
    """Like make_slice.build_sheet, at the enemy's own frame size; the meta adds frame, origin and the
    body radius the sheet is painted for (EnemyBase scales by body_radius / radius)."""
    k = spec["k"]
    size = math.ceil(UNIT * k - 1e-6)
    origin = origin_of(k)
    views = ["front", "back"]
    per_view = {v: frames(spec, v) for v in views}
    names = list(per_view["front"].keys())
    cols = max(len(f) for f in per_view["front"].values())
    sheet = Image.new("RGBA", (cols * size, len(views) * len(names) * size), (0, 0, 0, 0))
    meta = {"columns": cols, "rows": len(views) * len(names), "view_rows": len(names), "anims": {}, "hands": {},
            "frame": (size, size), "origin": origin, "radius": round(6.0 * k, 3)}
    for vi, view in enumerate(views):
        meta["hands"][view] = {}
        for ai, anim in enumerate(names):
            row = vi * len(names) + ai
            hands = []
            for fi, (img, hand) in enumerate(per_view[view][anim]):
                sheet.alpha_composite(ms.outline(img), (fi * size, row * size))
                hands.append((hand[0] - origin[0], hand[1] - origin[1]))
            meta["hands"][view][anim] = hands
            if vi == 0:
                meta["anims"][anim] = {"row": ai, "count": len(per_view[view][anim]),
                                       "fps": ms.ANIM_FPS.get(anim, 8.0), "loop": ms.ANIM_LOOP.get(anim, False)}
    sheet.save(os.path.join(out_dir, name + ".png"))
    return meta


def build(out_dir: str) -> dict:
    return {name: build_enemy_sheet(name, make(), out_dir) for name, make in ENEMIES.items()}
