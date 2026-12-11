"""First M6 art slice generator (docs/ART_DIRECTION.md).

Hand-pixelled body parts (the text grids below) are assembled into animation frames by a small rig,
outlined automatically (1 px, dark and slightly hued by the pixel it borders) and written as sprite
sheets plus a generated GDScript metadata class. Re-run after editing a grid:

    py art/make_slice.py [--preview DIR]

Outputs (committed, imported by Godot):
    game/assets/sprites/contestant.png      the player (palette-swapped in game: skin, jacket, accent)
    game/assets/sprites/contestant_f.png    the same rig with the female body (ContestantLook.body_type)
    game/assets/sprites/unpaid_intern.png   the Unpaid Intern
    game/assets/sprites/<enemy>.png         the later biomes' cast (art/enemy_art.py), each at its own size
    game/assets/sprites/pools.png           baked hazard pools (art/fx_art.py), tinted in SkillZone
    game/assets/tiles/sewers.png            the Sewers tileset (floors, sludge, wall, low wall, wall variants)
    game/assets/sprites/sprite_meta.gd      frame layout, animations and hand anchors
    game/assets/shaders/palette_keys.gdshaderinc   the swap key colours for the sprite shader

Sheets: one row per (direction, animation), one 32x32 frame per column. Directions are "front"
(facing the camera, drawn facing right) and "back" (facing away, drawn facing right); the game mirrors
them for the left-facing diagonals.
"""
from __future__ import annotations

import math
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES = os.path.join(ROOT, "game", "assets", "sprites")
TILES = os.path.join(ROOT, "game", "assets", "tiles")

FRAME = 32
# The feet: the row under the shoes' outline is the actor's origin.
ORIGIN = (16, 29)
OUTLINE = (29, 22, 38)


def hexc(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def scale(c, k):
    return tuple(max(0, min(255, round(v * k))) for v in c)


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


# Palette-swap keys. The shader (game/assets/shaders/actor_sprite.gdshader) recolours exactly these
# authored values (exported to palette_keys.gdshaderinc); its ramps match: skin light = base, mid = base * 0.82, dark = base * 0.6;
# jacket light = mix(base, white, 0.3), mid = base, dark = base * 0.62; accent = base, base * 0.7.
SKIN = hexc("e8b48a")
JACKET = hexc("3fc1c9")
ACCENT = hexc("ffd34d")
KEYS = {
    "S": SKIN, "s": scale(SKIN, 0.82), "k": scale(SKIN, 0.6),
    "J": mix(JACKET, (255, 255, 255), 0.3), "j": JACKET, "q": scale(JACKET, 0.62),
    "A": ACCENT, "a": scale(ACCENT, 0.7),
}

PLAYER_PAL = dict(KEYS)
PLAYER_PAL.update({
    "H": hexc("7a4a2a"), "h": hexc("4e2e1a"),           # hair
    "e": hexc("1d1626"), "m": hexc("8a3a2e"),           # eyes, mouth
    "T": hexc("d9d4c7"), "t": hexc("aaa496"),           # tee
    "N": hexc("4a5574"), "n": hexc("323a54"),           # trousers
    "b": hexc("3a2a20"), "y": hexc("c9a646"),           # belt, buckle
    "R": hexc("d23a3a"), "D": hexc("8e2228"), "E": hexc("ecebe6"),  # sneakers
})

INTERN_PAL = {
    "G": hexc("a6d266"), "g": hexc("8cb852"), "x": hexc("5e8236"),  # goblin green
    "Y": hexc("f6f3e6"), "e": hexc("1d1626"), "m": hexc("5a1d1d"), "W": hexc("f4f0e8"),
    "L": hexc("cfe0f0"), "l": hexc("9db4cc"),            # pale blue shirt
    "B": hexc("3a5bd9"), "b": hexc("27409e"),            # lanyard
    "V": hexc("ffffff"), "k": hexc("6a6f80"),            # badge, badge text
    "P": hexc("4a4960"), "p": hexc("33324a"),            # trousers
    "n": hexc("4a3428"),                                 # shoes
    "M": hexc("ece6d4"), "c": hexc("6b4226"),            # mug, coffee
}

# --- Parts (facing right) ------------------------------------------------------------------------

P_HEAD_FRONT = [
    "..hhHHh..",
    ".hHHHHHHh",
    "hHHHHhHHH",
    "hHHSSHSSH",
    "hHkSSeSeS",
    "hHsSSSSSS",
    ".hSSSSmmS",
    "..sSSkkSs",
    "...skkks.",
]
P_HEAD_BACK = [
    "..hhHHh..",
    ".hHHHHHh.",
    "hHHHHHHHh",
    "hHHhHHHHh",
    "hHHHHhHHk",
    "hhHHHHHhs",
    ".hhHHHhh.",
    "..shhhs..",
    "...sss...",
]
P_TORSO_FRONT = [
    "aAAjjTTTAa",
    "qjjjJTTTJj",
    "qjjjJTTTJj",
    "qjjJJTTTJj",
    "qjjjJTTTJq",
    "qjjjJTTTJq",
    "qqjjJtttJq",
    ".qqjjjjjq.",
]
P_TORSO_BACK = [
    "aAAAAAAAAa",
    "qjjjjjjjjj",
    "qjjJJJJjjj",
    "qjjJjjJjjj",
    "qjjjJJjjjq",
    "qjjjjjjjjq",
    "qqjjjjjjjq",
    ".qqjjjjjq.",
]
P_PANTS_FRONT = [
    "bbbbbbbybb",
    "nNNNNNnNNN",
    "nnNN..NNNn",
]
P_PANTS_BACK = [
    "bbbbbbbbbb",
    "nNNNNNNNNn",
    "nnNN..NNnn",
]
# The female body (contestant_f): the same rig, anchors and gear areas, with longer hair and a
# narrower waist.
P_HEAD_FRONT_F = [
    "..hhHHh..",
    ".hHHHHHHh",
    "hHHHHHhHH",
    "hHHHSHSSH",
    "hHHSSeSeS",
    "hHHSSSSSS",
    "hHhSSSmmS",
    "hHhsSkkSs",
    "hhH.skks.",
    "hHh......",
    ".hh......",
]
P_HEAD_BACK_F = [
    "..hhHHh..",
    ".hHHHHHh.",
    "hHHHHHHHh",
    "hHHhHHHHh",
    "hHHHHhHHh",
    "hHHHHHHHh",
    "hHHHhHHHh",
    "hhHHHHHhh",
    ".hHHHHHh.",
    ".hhHhHhh.",
    "..hhhhh..",
]
P_TORSO_FRONT_F = [
    "aAAjjTTTAa",
    "qjjjJTTTJj",
    "qjjjJTTTJj",
    ".qjjJTTTJ.",
    ".qjjJTTTq.",
    ".qjjJtttJ.",
    "qqjjJtttJq",
    ".qqjjjjjq.",
]
P_TORSO_BACK_F = [
    "aAAAAAAAAa",
    "qjjjjjjjjj",
    "qjjJJJJjjj",
    ".qjJjjJjj.",
    ".qjjJJjjq.",
    ".qjjjjjjq.",
    "qqjjjjjjjq",
    ".qqjjjjjq.",
]
P_SHOE = ["DRRR", "EEEE"]

I_HEAD_FRONT = [
    "..gGGGg..",
    ".gGGGGGg.",
    "gGGGGGGGg",
    "gGGYeGYeG",
    "gGGYYGYYG",
    "gGGGGGGGG",
    ".gGGmWmGg",
    "..xggggx.",
]
I_HEAD_ANGRY = [
    "..gGGGg..",
    ".gGGGGGg.",
    "gGGeGGGeg",
    "gGGYeGYeG",
    "gGGGGGGGG",
    "gGGmmmmmG",
    ".gGmWWWmg",
    "..xggggx.",
]
I_HEAD_BACK = [
    "..gGGGg..",
    ".gGGGGGg.",
    "gGGGGGGGg",
    "gGGGGGGGg",
    "gGgGGGGgG",
    "ggGGGGGgg",
    ".xgGGGgx.",
    "..xgggx..",
]
I_EAR_L = ["g...", "Ggg.", ".gGg"]
I_EAR_R = ["...g", ".ggG", "gGg."]
I_TORSO_FRONT = [
    "lLBLBLl",
    "lLLBLLl",
    "lLLbLLl",
    "lLLVVLl",
    "lLLkVLl",
    "lLLLLLl",
]
I_TORSO_BACK = [
    "lLBBBLl",
    "lLLLLLl",
    "lLLLLLl",
    "lLLLLLl",
    "lLLLLLl",
    "lllllll",
]
I_TROUSERS = ["pPPPPPp", "pPp.pPp"]
I_MUG = ["MMM.", "McMM", "MMM."]


# --- Canvas helpers ------------------------------------------------------------------------------

def blank(w=FRAME, h=FRAME) -> Image.Image:
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def stamp(img, grid, x0, y0, pal):
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch == ".":
                continue
            put(img, x0 + x, y0 + y, pal[ch])


def put(img, x, y, col):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col + (255,))


def line(img, p0, p1, col):
    """A chunky 2x2-brush line, so arms read at 32 px."""
    (x0, y0), (x1, y1) = p0, p1
    steps = max(abs(x1 - x0), abs(y1 - y0), 1)
    for i in range(steps + 1):
        x = round(x0 + (x1 - x0) * i / steps)
        y = round(y0 + (y1 - y0) * i / steps)
        for dx in range(2):
            for dy in range(2):
                put(img, x + dx, y + dy, col)


def disc(img, cx, cy, r, col):
    for y in range(int(cy - r - 1), int(cy + r + 2)):
        for x in range(int(cx - r - 1), int(cx + r + 2)):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                put(img, x, y, col)


def outline(img: Image.Image) -> Image.Image:
    """1 px outline around the silhouette, dark and faintly tinted by the neighbour it borders."""
    out = img.copy()
    w, h = img.size
    src = img.load()
    dst = out.load()
    keyed = set(KEYS.values())
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3]:
                    n = src[nx, ny][:3]
                    c = OUTLINE if n in keyed else mix(OUTLINE, scale(n, 0.3), 0.35)
                    dst[x, y] = c + (255,)
                    break
    return out


# --- The contestant rig --------------------------------------------------------------------------

def contestant(view: str, pose: dict, body: str = "m") -> tuple[Image.Image, tuple[int, int]]:
    """One frame of the male (body "m") or female ("f") contestant. pose keys: bob, lean, legs (front_dx, front_lift, back_dx, back_lift),
    hand (front hand xy), back_hand, head_dx. Returns the frame, the front hand anchor and the gear
    anchors: the back hand, and each foot's boot area (back foot first) as (x, top, w, h), where top is
    where the leg starts or three rows above the shoe, whichever is lower, and the last two rows are
    the shoe (ActorSprite draws gloves on both hands and a boot on each foot from these)."""
    img = blank()
    pal = PLAYER_PAL
    bob = pose.get("bob", 0)
    lean = pose.get("lean", 0)
    fdx, flift, bdx, blift = pose.get("legs", (0, 0, 0, 0))
    sh_front = (20 + lean, 13 + bob)
    sh_back = (9 + lean, 13 + bob)
    hand = pose.get("hand", (21, 19))
    hand = (hand[0] + lean, hand[1] + bob)
    back_hand = pose.get("back_hand", (9, 19))
    back_hand = (back_hand[0] + lean, back_hand[1] + bob)
    front = view == "front"

    def arm(sh, hd, sleeve, skin):
        line(img, sh, hd, sleeve)
        put(img, hd[0], hd[1] + 1, skin)
        put(img, hd[0] + 1, hd[1] + 1, skin)
        put(img, hd[0], hd[1] + 2, scale(skin, 0.9))
        put(img, hd[0] + 1, hd[1] + 2, scale(skin, 0.85))

    feet = []
    for (lx, dx, lift) in ((12, bdx, blift), (16, fdx, flift)):
        x = lx + dx
        top = 23 + bob
        shoe_y = 27 - lift
        boot_top = max(top, shoe_y - 3)
        feet.append((x, boot_top, len(P_SHOE[0]), shoe_y + 2 - boot_top))
        for y in range(top, shoe_y):
            put(img, x, y, pal["n"])
            put(img, x + 1, y, pal["N"])
            put(img, x + 2, y, pal["N"])
        stamp(img, P_SHOE, x, shoe_y, pal)

    fem = body == "f"
    if front:
        arm(sh_back, back_hand, KEYS["q"], KEYS["s"])
        stamp(img, P_PANTS_FRONT, 11 + lean, 20 + bob, pal)
        stamp(img, P_TORSO_FRONT_F if fem else P_TORSO_FRONT, 11 + lean, 12 + bob, pal)
        stamp(img, P_HEAD_FRONT_F if fem else P_HEAD_FRONT, 11 + lean + pose.get("head_dx", 0), 3 + bob, pal)
        arm(sh_front, hand, KEYS["j"], KEYS["S"])
    else:
        arm(sh_back, back_hand, KEYS["q"], KEYS["s"])
        arm(sh_front, hand, KEYS["q"], KEYS["s"])
        stamp(img, P_PANTS_BACK, 11 + lean, 20 + bob, pal)
        stamp(img, P_TORSO_BACK_F if fem else P_TORSO_BACK, 11 + lean, 12 + bob, pal)
        stamp(img, P_HEAD_BACK_F if fem else P_HEAD_BACK, 11 + lean + pose.get("head_dx", 0), 3 + bob, pal)
    return img, (hand[0] + 1, hand[1] + 1), {"back_hand": (back_hand[0] + 1, back_hand[1] + 1), "feet": feet}


_contestant = contestant

# (front_dx, front_lift, back_dx, back_lift, bob) for the six run frames.
RUN_LEGS = [(2, 0, -2, 0, 0), (1, 0, -1, 1, 1), (0, 0, 0, 2, 0), (-2, 0, 2, 0, 0), (-1, 1, 1, 0, 1), (0, 2, 0, 0, 0)]


def contestant_frames(view: str, body: str = "m") -> dict[str, list[tuple[Image.Image, tuple[int, int]]]]:
    back = view == "back"
    anims: dict[str, list] = {}

    def contestant(v, pose):
        return _contestant(v, pose, body)

    anims["idle"] = [contestant(view, {"bob": b}) for b in (0, 0, 1, 1)]
    anims["run"] = [contestant(view, {"bob": bob, "legs": (fdx, fl, bdx, bl),
                                      "hand": (21 - fdx, 19), "back_hand": (9 - bdx, 19)})
                    for fdx, fl, bdx, bl, bob in RUN_LEGS]
    stance = (2, 0, -2, 0)
    if back:
        swings = [((16, 5), -1), ((23, 7), 1), ((24, 13), 1), ((21, 16), 0)]
    else:
        swings = [((16, 6), -1), ((24, 11), 1), ((24, 17), 1), ((21, 17), 0)]
    anims["attack"] = [contestant(view, {"legs": stance, "hand": h, "lean": lean}) for h, lean in swings]
    anims["cast"] = [contestant(view, {"legs": (1, 0, -1, 0), "hand": (23, 11 - i), "back_hand": (21, 10 - i)})
                     for i in range(2)]
    anims["hurt"] = [contestant(view, {"hand": (22, 15), "back_hand": (7, 15), "head_dx": -1, "lean": -1})]
    anims["roll"] = [roll_frame(i) for i in range(4)]
    anims["death"] = death_frames(lambda pose: contestant(view, pose)[0], 3, lambda pose: contestant(view, pose))
    return anims


def roll_frame(i: int):
    img = blank()
    cx, cy = 16, 22
    disc(img, cx, cy, 6, KEYS["q"])
    disc(img, cx - 0.5, cy - 0.5, 5, KEYS["j"])
    disc(img, cx - 1.5, cy - 1.5, 2.5, KEYS["J"])
    a = -math.pi / 2 + i * math.pi / 2
    hx, hy = cx + math.cos(a) * 5, cy + math.sin(a) * 5
    disc(img, hx, hy, 3, KEYS["S"])
    disc(img, hx + math.cos(a) * 1.2, hy + math.sin(a) * 1.2, 2.4, PLAYER_PAL["H"])
    fx, fy = cx - math.cos(a) * 5.5, cy - math.sin(a) * 5.5
    disc(img, fx, fy, 2, PLAYER_PAL["R"])
    bx, by = cx + math.cos(a + math.pi / 2) * 4, cy + math.sin(a + math.pi / 2) * 4
    disc(img, bx, by, 1.6, PLAYER_PAL["N"])
    return img, (cx, cy)


def death_frames(make, fall_drop, gear=None):
    """Stagger, kneel, topple (40 degrees) and lie flat (90), falling backwards. With gear (the pose ->
    full frame tuple), the stagger and kneel frames keep their gear anchors."""
    stagger_pose = {"hand": (22, 15), "back_hand": (7, 14), "head_dx": -1, "lean": -1}
    kneel_pose = {"bob": fall_drop, "legs": (1, 2, -1, 2), "hand": (20, 22), "back_hand": (10, 22)}
    stagger = make(stagger_pose)
    kneel = make(kneel_pose)
    standing = make({"hand": (21, 12), "back_hand": (8, 12)})
    topple = blank()
    topple.alpha_composite(standing.rotate(40, resample=Image.NEAREST, center=ORIGIN), (1, 0))
    flat = blank()
    lying = standing.transpose(Image.ROTATE_90)
    lying = lying.crop(lying.getbbox())
    flat.alpha_composite(lying, (16 - lying.width // 2, ORIGIN[1] - 1 - lying.height))
    if gear:
        return [gear(stagger_pose), gear(kneel_pose), (topple, (14, 22)), (flat, (16, 26))]
    return [(stagger, (22, 15)), (kneel, (20, 22)), (topple, (14, 22)), (flat, (16, 26))]


# --- The intern rig ------------------------------------------------------------------------------

def intern(view: str, pose: dict) -> tuple[Image.Image, tuple[int, int]]:
    img = blank()
    pal = INTERN_PAL
    bob = pose.get("bob", 0)
    lean = pose.get("lean", 0)
    fdx, flift, bdx, blift = pose.get("legs", (0, 0, 0, 0))
    front = view == "front"
    hand = pose.get("hand", (19, 23))
    hand = (hand[0] + lean, hand[1] + bob)
    back_hand = pose.get("back_hand", (12, 23))
    back_hand = (back_hand[0] + lean, back_hand[1] + bob)

    for (lx, dx, lift) in ((14, bdx, blift), (17, fdx, flift)):
        x = lx + dx
        for y in range(26 + bob, 28 - lift):
            put(img, x, y, pal["p"])
            put(img, x + 1, y, pal["P"])
        for sx in range(3):
            put(img, x + sx, 28 - lift, pal["n"])

    head = I_HEAD_FRONT if front else I_HEAD_BACK
    if pose.get("angry") and front:
        head = I_HEAD_ANGRY
    hx = 12 + lean + pose.get("head_dx", 0)
    hy = 10 + bob
    mug = pose.get("mug", True)
    if front:
        line(img, (13 + lean, 19 + bob), back_hand, pal["x"])
        if mug:
            stamp(img, I_MUG, back_hand[0] - 3, back_hand[1] - 1, pal)
        stamp(img, I_TROUSERS, 13 + lean, 24 + bob, pal)
        stamp(img, I_TORSO_FRONT, 13 + lean, 18 + bob, pal)
        stamp(img, I_EAR_L, hx - 3, hy + 2, pal)
        stamp(img, head, hx, hy, pal)
        stamp(img, I_EAR_R, hx + 8, hy + 2, pal)
        line(img, (18 + lean, 19 + bob), hand, pal["g"])
    else:
        line(img, (18 + lean, 19 + bob), hand, pal["x"])
        line(img, (13 + lean, 19 + bob), back_hand, pal["x"])
        if mug:
            stamp(img, I_MUG, back_hand[0] - 3, back_hand[1] - 1, pal)
        stamp(img, I_TROUSERS, 13 + lean, 24 + bob, pal)
        stamp(img, I_TORSO_BACK, 13 + lean, 18 + bob, pal)
        stamp(img, I_EAR_L, hx - 3, hy + 2, pal)
        stamp(img, I_EAR_R, hx + 8, hy + 2, pal)
        stamp(img, head, hx, hy, pal)
    return img, hand


def intern_frames(view: str):
    anims: dict[str, list] = {}
    anims["idle"] = [intern(view, {"bob": b}) for b in (0, 0, 1, 1)]
    run = []
    for fdx, fl, bdx, bl, bob in RUN_LEGS:
        k = 1 if fdx > 0 else (-1 if fdx < 0 else 0)
        run.append(intern(view, {"bob": bob, "legs": (k, min(fl, 1), -k, min(bl, 1)),
                                 "hand": (19 - k, 23), "back_hand": (12 + k, 23)}))
    anims["run"] = run
    anims["windup"] = [intern(view, {"bob": 1, "angry": True, "head_dx": s, "legs": (1, 0, -1, 0),
                                     "hand": (21, 14), "back_hand": (11, 15)}) for s in (0, -1)]
    anims["attack"] = [intern(view, {"lean": 2, "angry": True, "legs": (2, 0, -2, 1),
                                     "hand": (24, 20 + i), "back_hand": (22, 21 + i), "mug": i == 0})
                       for i in (0, 1)]
    anims["hurt"] = [intern(view, {"head_dx": -1, "lean": -1, "hand": (21, 18), "back_hand": (9, 18)})]
    anims["death"] = death_frames(lambda pose: intern(view, dict(pose, mug=False))[0], 2)
    return anims


# --- Sheets --------------------------------------------------------------------------------------

ANIM_FPS = {"idle": 5.0, "run": 12.0, "attack": 12.0, "cast": 6.0, "hurt": 1.0, "roll": 14.0,
            "death": 10.0, "windup": 10.0}
ANIM_LOOP = {"idle": True, "run": True, "roll": True, "windup": True, "cast": True}


def build_sheet(name: str, frames_fn) -> dict:
    views = ["front", "back"]
    per_view = {v: frames_fn(v) for v in views}
    anim_names = list(per_view["front"].keys())
    cols = max(len(f) for f in per_view["front"].values())
    rows = len(views) * len(anim_names)
    sheet = blank(cols * FRAME, rows * FRAME)
    meta = {"columns": cols, "rows": rows, "view_rows": len(anim_names), "anims": {}, "hands": {}}
    # Gear anchors (contestants): back hands (the front hand where a frame has none) and boot areas
    # per foot (empty where a frame has none: rolls, toppled frames), relative to the feet.
    gear = any(len(f) > 2 for fs in per_view["front"].values() for f in fs)
    if gear:
        meta["back_hands"] = {}
        meta["feet"] = {}
    for vi, view in enumerate(views):
        meta["hands"][view] = {}
        if gear:
            meta["back_hands"][view] = {}
            meta["feet"][view] = {}
        for ai, anim in enumerate(anim_names):
            row = vi * len(anim_names) + ai
            hands, back_hands, feet = [], [], []
            for fi, frame in enumerate(per_view[view][anim]):
                img, hand = frame[0], frame[1]
                extra = frame[2] if len(frame) > 2 else {}
                sheet.alpha_composite(outline(img), (fi * FRAME, row * FRAME))
                hands.append((hand[0] - ORIGIN[0], hand[1] - ORIGIN[1]))
                bh = extra.get("back_hand", hand)
                back_hands.append((bh[0] - ORIGIN[0], bh[1] - ORIGIN[1]))
                feet.append([(x - ORIGIN[0], y - ORIGIN[1], w, h) for (x, y, w, h) in extra.get("feet", [])])
            meta["hands"][view][anim] = hands
            if gear:
                meta["back_hands"][view][anim] = back_hands
                meta["feet"][view][anim] = feet
            if vi == 0:
                meta["anims"][anim] = {"row": ai, "count": len(per_view[view][anim]),
                                       "fps": ANIM_FPS.get(anim, 8.0), "loop": ANIM_LOOP.get(anim, False)}
    os.makedirs(SPRITES, exist_ok=True)
    sheet.save(os.path.join(SPRITES, name + ".png"))
    return meta


# --- Sewer tiles ---------------------------------------------------------------------------------

TW, TH = 32, 16
WALL_H, LOW_H = 24, 6
SEWER = {
    "stone": hexc("46525c"), "stone_hi": hexc("5a6873"), "stone_lo": hexc("37414a"),
    "grout": hexc("252d33"), "moss": hexc("4f6b34"), "moss_hi": hexc("6f8f3e"),
    "slime": hexc("7fbf3a"), "slime_hi": hexc("b6e35a"), "sludge": hexc("2f4a1c"), "sludge_deep": hexc("16240e"),
    "rust": hexc("a0522d"), "rust_lo": hexc("6b3420"), "iron": hexc("2a2f35"),
    "brick": hexc("6b5d52"), "brick_hi": hexc("7e6f62"), "brick_lo": hexc("4a3f37"), "brick_dk": hexc("3a312b"),
    "mortar": hexc("2b2420"), "cap": hexc("566068"), "cap_hi": hexc("6c7780"),
}


def in_diamond(x, y, cx=TW / 2, cy=TH / 2, w=TW, h=TH):
    return abs(x + 0.5 - cx) / (w / 2) + abs(y + 0.5 - cy) / (h / 2)


def h32(x, y, salt=0):
    v = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
    return (v ^ (v >> 13)) & 0xFFFF


def floor_tile(variant: int) -> Image.Image:
    img = blank(TW, TH)
    for y in range(TH):
        for x in range(TW):
            d = in_diamond(x, y)
            if d > 1.0:
                continue
            # Iso flagstones: 2x2 stones per tile, grout along both diagonals.
            u = (x + 0.5) / TW * 2 + (y + 0.5) / TH * 2 - 1.0
            v = (x + 0.5) / TW * 2 - (y + 0.5) / TH * 2 + 1.0
            fu, fv = u % 1.0, v % 1.0
            c = SEWER["stone"]
            if fu < 0.08 or fv < 0.08:
                c = SEWER["grout"]
            elif fu < 0.16 or fv > 0.92:
                c = SEWER["stone_hi"]
            elif fv < 0.16 or fu > 0.92:
                c = SEWER["stone_lo"]
            elif h32(x, y, variant) % 29 == 0:
                c = SEWER["stone_hi"]
            elif h32(x, y, variant + 7) % 31 == 0:
                c = SEWER["stone_lo"]
            if d > 0.94:
                c = scale(c, 0.85)
            img.putpixel((x, y), c + (255,))
    if variant == 1:
        # Moss creeping out of the grout, and a crack.
        for (mx, my, r) in ((9, 9, 3.2), (21, 6, 2.2)):
            for y in range(TH):
                for x in range(TW):
                    if in_diamond(x, y) <= 0.95 and (x - mx) ** 2 + ((y - my) * 2) ** 2 <= r * r * 2:
                        c = SEWER["moss_hi"] if h32(x, y, 3) % 3 == 0 else SEWER["moss"]
                        img.putpixel((x, y), c + (255,))
        for (x, y) in ((18, 9), (19, 10), (20, 10), (21, 11), (22, 11)):
            img.putpixel((x, y), SEWER["grout"] + (255,))
    elif variant == 2:
        # A rusty drain grate in the middle.
        for y in range(TH):
            for x in range(TW):
                d = in_diamond(x, y, w=18, h=9)
                if d <= 1.0:
                    if d > 0.75:
                        c = SEWER["rust"] if (x + y) % 5 else SEWER["rust_lo"]
                    else:
                        c = SEWER["iron"] if (x - 2 * y) % 4 < 2 else SEWER["sludge_deep"]
                    img.putpixel((x, y), c + (255,))
        img.putpixel((15, 7), SEWER["slime_hi"] + (255,))
    return img


def pit_tile() -> Image.Image:
    # Pits are usually several tiles wide, so no per-tile rim or vignette (it would draw a grid):
    # flat deep sludge with a few short ripples and the odd bubble.
    img = blank(TW, TH)
    for y in range(TH):
        for x in range(TW):
            if in_diamond(x, y) > 1.0:
                continue
            c = SEWER["sludge_deep"]
            n = h32(x // 3, y, 11) % 23
            if n == 0:
                c = mix(SEWER["sludge_deep"], SEWER["sludge"], 0.6)
            elif h32(x, y, 5) % 97 == 0:
                c = SEWER["slime"]
            img.putpixel((x, y), c + (255,))
    return img


## Wall variants (ArenaTiles.WALL, WALL_B..WALL_D): the same block, so runs of wall read as one
## structure, with different wear so they don't repeat: plain, slime drips, a rusty outflow pipe,
## and cracked, missing bricks.
WALL_VARIANTS = ("plain", "drips", "pipe", "cracked")


def cap_color(x, y, height, variant):
    # One continuous stone surface: no per-tile rim, so neighbouring caps join up. Coarse noise in
    # screen space (shared by every variant), so the seams between tiles are invisible.
    c = SEWER["cap"]
    n = h32(x // 3, y // 2, 21) % 9
    if n == 0:
        c = SEWER["cap_hi"]
    elif n == 1:
        c = mix(SEWER["cap"], SEWER["stone_lo"], 0.6)
    if height > 10 and variant in ("drips", "cracked") and h32(x, y, 31 + len(variant)) % 7 == 0:
        c = SEWER["moss"] if h32(x, y, 5) % 2 else SEWER["moss_hi"]
    return c


def face_color(u, vy, left, height, variant, salt):
    # Small bricks (6x3, running bond with a jittered offset per course) under a coping course.
    if height > 10 and vy < 3:
        c = SEWER["cap_hi"] if vy < 1 else SEWER["cap"]
        if (u + 2) % 10 == 0 and vy >= 1:
            c = SEWER["mortar"]
        return c if left else scale(c, 0.82)
    row = int((vy - (3 if height > 10 else 0)) // 3)
    shift = (row * 3 + h32(row, 0, salt) % 2) % 6
    rvy = (vy - (3 if height > 10 else 0)) % 3
    col = (u + shift) // 6
    mortar = rvy < 1 or ((u + shift) % 6) == 0
    base = (SEWER["brick_hi"], SEWER["brick"]) if left else (SEWER["brick"], SEWER["brick_lo"])
    k = h32(row, col, 2 + salt) % 7
    c = SEWER["mortar"] if mortar else (base[0] if k < 2 else (SEWER["brick_dk"] if k == 6 else base[1]))
    if not mortar and rvy >= 2 and k != 6:
        c = scale(c, 0.9)
    # Grime from the waterline.
    if vy > height - 3:
        c = mix(c, SEWER["sludge"], 0.55)
    elif vy > height - 6:
        c = mix(c, SEWER["sludge"], 0.2)
    if height <= 10:
        return c
    if variant == "drips":
        for (du, start) in ((4, 0.35), (11, 0.55)):
            if u == du and vy > height * start:
                c = SEWER["slime"] if int(vy) % 3 else SEWER["slime_hi"]
            if u == du + 1 and vy > height * start + 4:
                c = mix(c, SEWER["slime"], 0.5)
    elif variant == "pipe":
        # A rusty outflow pipe mid-face with a stain running down to the floor.
        cu, cv = 8, 10
        d = (u - cu) ** 2 + ((vy - cv) * 1.3) ** 2
        if d <= 9:
            c = SEWER["iron"] if d <= 3 else (SEWER["rust"] if (u + int(vy)) % 3 else SEWER["rust_lo"])
        elif abs(u - cu) <= 1 and vy > cv + 2:
            c = mix(c, SEWER["slime"] if u == cu else SEWER["rust_lo"], 0.7 if u == cu else 0.4)
    elif variant == "cracked":
        # A crack zig-zagging down, and a missing brick.
        crack = {5: 9, 6: 9, 7: 10, 8: 10, 9: 11, 10: 11, 11: 10, 12: 11, 13: 12, 14: 12, 15: 13, 16: 13}
        if int(vy) in crack and u == crack[int(vy)]:
            c = SEWER["mortar"]
        if 3 <= u <= 7 and 15 <= vy < 17:
            c = SEWER["mortar"] if vy < 16 else SEWER["brick_dk"]
    return c


def block_tile(height: int, variant: str = "plain") -> Image.Image:
    w, h = TW, TH + height
    img = blank(w, h)
    half = TH // 2
    salt = WALL_VARIANTS.index(variant)
    for y in range(h):
        for x in range(w):
            d = in_diamond(x, y, cy=half)
            if d <= 1.0:
                img.putpixel((x, y), cap_color(x, y, height, variant) + (255,))
                continue
            left = x < w // 2
            edge = half + (x * 0.5 if left else (w - x) * 0.5)
            if not (edge <= y + 0.5 < edge + height):
                continue
            vy = y + 0.5 - edge             # depth down the face
            u = x if left else (w - 1 - x)  # along the face
            img.putpixel((x, y), face_color(u, vy, left, height, variant, salt) + (255,))
    return img


## Wedges (ArenaTiles.WEDGE_*): half a block, cut along a diagonal of the diamond, for wall cells
## where the wall steps diagonally (angled room corners, corridor bends, notch ends), so a run of
## steps reads as one slanted wall. back: the far half stands, with a flat face toward the camera;
## front: the near half; west / east: the left / right half (the cut is seen edge-on).
WEDGES = ("back", "front", "west", "east")


def wedge_tile(height: int, kind: str) -> Image.Image:
    w, h = TW, TH + height
    img = blank(w, h)
    half = TH // 2
    for y in range(h):
        for x in range(w):
            d = in_diamond(x, y, cy=half)
            if d <= 1.0:
                keep = {"back": y < half, "front": y >= half, "west": x < w // 2, "east": x >= w // 2}[kind]
                if keep:
                    c = cap_color(x, y, height, "plain")
                    # A worn lip along the cut edge, so the slant reads.
                    if (kind == "back" and y == half - 1) or (kind == "west" and x == w // 2 - 1) \
                            or (kind == "east" and x == w // 2):
                        c = SEWER["cap_hi"]
                    img.putpixel((x, y), c + (255,))
                continue
            if kind == "back":
                # The cut face: a flat wall facing the camera along the diamond's middle.
                if not (half <= y + 0.5 < half + height):
                    continue
                vy = y + 0.5 - half
                c = face_color(x, vy, True, height, "plain", 1)
                img.putpixel((x, y), scale(c, 0.93) + (255,))
                continue
            left = x < w // 2
            if (kind == "west" and not left) or (kind == "east" and left):
                continue
            edge = half + (x * 0.5 if left else (w - x) * 0.5)
            if not (edge <= y + 0.5 < edge + height):
                continue
            vy = y + 0.5 - edge
            u = x if left else (w - 1 - x)
            img.putpixel((x, y), face_color(u, vy, left, height, "plain", 0) + (255,))
    return img


## Wall-base clutter (ArenaTiles.DECOR): a floor-sized overlay that piles along the edge a back
## wall stands on (nw: the wall up-left, ne: up-right), so the line where wall meets floor isn't
## ruler-straight. Variant 0: fallen bricks and rubble; 1: a slime seep with moss and pebbles.
def wall_base_decal(side: str, variant: int) -> Image.Image:
    img = blank(TW, TH)
    salt = (0 if side == "nw" else 50) + variant * 7

    def edge_point(t, inset):
        # t 0..1 along the edge from the side corner to the back corner; inset pixels into the tile.
        if side == "nw":
            return 0.5 + t * 15 + inset * 0.9, 8 - t * 8 + inset * 0.6
        return 31.5 - t * 15 - inset * 0.9, 8 - t * 8 + inset * 0.6

    def blob(cx, cy, r, col, hi=None):
        for y in range(TH):
            for x in range(TW):
                if in_diamond(x, y) > 0.98:
                    continue
                if (x + 0.5 - cx) ** 2 + ((y + 0.5 - cy) * 1.8) ** 2 <= r * r:
                    c = hi if hi and y + 0.5 < cy - r * 0.2 else col
                    img.putpixel((x, y), c + (255,))

    if variant == 0:
        stones = 7 + h32(salt, 1) % 3
        for i in range(stones):
            t = 0.12 + 0.76 * (i + (h32(salt, i) % 50) / 100) / stones
            inset = 1.0 + (h32(salt, i + 9) % 5)
            x, y = edge_point(t, inset)
            r = 1.8 + (h32(salt, i + 3) % 3) * 0.7
            blob(x + 0.5, y + 0.8, r + 0.5, SEWER["grout"])
            if i % 3 == 1:
                blob(x, y, r + 0.4, SEWER["brick_lo"], SEWER["brick_hi"])
            else:
                blob(x, y, r, SEWER["stone"], SEWER["cap_hi"])
    else:
        # A seep: green sludge pooling at the base, a moss fringe and a few pebbles.
        for i in range(4):
            t = 0.2 + i * 0.18
            x, y = edge_point(t, 2 + (i % 2))
            blob(x, y, 3.2 - (i % 2) * 0.6, SEWER["sludge"], SEWER["slime"])
        for i in range(6):
            t = 0.1 + i * 0.15
            x, y = edge_point(t, 0.6)
            blob(x, y, 1.0, SEWER["moss"], SEWER["moss_hi"])
        for i in range(3):
            x, y = edge_point(0.25 + i * 0.25, 5 + (h32(salt, i) % 2))
            blob(x, y, 0.9, SEWER["stone_hi"])
    return img

def build_tiles() -> list[tuple[int, int, int, int]]:
    tiles = [floor_tile(0), floor_tile(1), floor_tile(2), pit_tile(), block_tile(WALL_H), block_tile(LOW_H)]
    tiles += [block_tile(WALL_H, v) for v in WALL_VARIANTS[1:]]
    tiles += [wedge_tile(WALL_H, k) for k in WEDGES] + [wedge_tile(LOW_H, k) for k in WEDGES]
    tiles += [wall_base_decal(side, v) for side in ("nw", "ne") for v in (0, 1)]
    sheet = blank(TW * len(tiles), TH + WALL_H)
    rects = []
    for i, t in enumerate(tiles):
        sheet.alpha_composite(t, (i * TW, 0))
        rects.append((i * TW, 0, t.width, t.height))
    os.makedirs(TILES, exist_ok=True)
    sheet.save(os.path.join(TILES, "sewers.png"))
    return rects

# --- Metadata ------------------------------------------------------------------------------------

def gd_value(v) -> str:
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, int):
        return str(v)
    if isinstance(v, tuple) and len(v) == 2:
        return "Vector2i(%d, %d)" % v
    if isinstance(v, tuple) and len(v) == 4:
        return "Rect2i(%d, %d, %d, %d)" % v
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, list):
        return "[" + ", ".join(gd_value(x) for x in v) + "]"
    if isinstance(v, dict):
        return "{" + ", ".join('"%s": %s' % (k, gd_value(x)) for k, x in v.items()) + "}"
    raise TypeError(v)


def write_meta(sheets: dict, tilesets: dict, props: dict, loot: dict) -> None:
    lines = [
        "class_name SpriteMeta",
        "## GENERATED by art/make_slice.py: do not edit by hand. Frame layout, animations and front-hand",
        "## anchors (relative to the feet) for each sprite sheet, and the tile regions of each tileset.",
        "",
        "const FRAME := Vector2i(%d, %d)" % (FRAME, FRAME),
        "## The feet (actor origin) inside a frame.",
        "const ORIGIN := Vector2i(%d, %d)" % ORIGIN,
        "",
        "const SHEETS := {",
    ]
    for name, meta in sheets.items():
        meta = dict(meta, path="res://assets/sprites/%s.png" % name)
        lines.append('\t&"%s": %s,' % (name, gd_value(meta)))
    lines += [
        "}",
        "",
        "## Tile regions in ArenaTiles source order: floor A, B, C, pit, wall, low wall, wall B, C, D,",
        "## wedges back, front, west, east, then the same four low; wall-base decals nw A, B, ne A, B;",
        "## then the inner wall, the cracked wall and the cracked inner wall where a biome has them",
        "## (art/biome_art.py; an empty region is a source the biome doesn't have).",
        "const TILESETS := {",
    ]
    for name, regions in tilesets.items():
        lines.append('\t&"%s": {"path": "res://assets/tiles/%s.png", "regions": %s},' % (name, name, gd_value(regions)))
    lines += [
        "}",
        "",
        "## Props (art/biome_art.py): frame rect in the sheet, feet anchor in the frame, flame tips relative to the feet.",
        'const PROPS_PATH := "res://assets/sprites/props.png"',
        "const PROPS := {",
    ]
    for name, meta in props.items():
        lines.append('\t&"%s": %s,' % (name, gd_value(meta)))
    lines += [
        "}",
        "",
        "## Loot boxes (art/biome_art.py): one column per LootBox tier, row 0 closed, row 1 open (no lid), row 2 the lid.",
        'const LOOT_BOXES_PATH := "res://assets/sprites/loot_boxes.png"',
        "const LOOT_BOX_SIZE := Vector2i(%d, %d)" % loot["size"],
        "const LOOT_BOX_TIERS := %d" % loot["tiers"],
        "",
    ]
    with open(os.path.join(SPRITES, "sprite_meta.gd"), "w", newline="\n") as f:
        f.write("\n".join(lines))
    keys = ["// GENERATED by art/make_slice.py: the authored palette-swap key colours (see actor_sprite.gdshader)."]
    for name, ch in (("SKIN_LIGHT", "S"), ("SKIN_MID", "s"), ("SKIN_DARK", "k"), ("OUTFIT_LIGHT", "J"),
                     ("OUTFIT_MID", "j"), ("OUTFIT_DARK", "q"), ("ACCENT_LIGHT", "A"), ("ACCENT_DARK", "a")):
        keys.append("const vec3 KEY_%s = vec3(%d.0, %d.0, %d.0) / 255.0;" % ((name,) + KEYS[ch]))
    shaders = os.path.join(ROOT, "game", "assets", "shaders")
    os.makedirs(shaders, exist_ok=True)
    with open(os.path.join(shaders, "palette_keys.gdshaderinc"), "w", newline="\n") as f:
        f.write("\n".join(keys) + "\n")


def preview(out_dir: str, sheets: list[str]) -> None:
    os.makedirs(out_dir, exist_ok=True)
    for name in sheets:
        img = Image.open(os.path.join(SPRITES, name + ".png"))
        img.resize((img.width * 4, img.height * 4), Image.NEAREST).save(os.path.join(out_dir, name + "_x4.png"))
    tiles = Image.open(os.path.join(TILES, "sewers.png"))
    tiles.resize((tiles.width * 6, tiles.height * 6), Image.NEAREST).save(os.path.join(out_dir, "sewers_x6.png"))


def main() -> None:
    sheets = {
        "contestant": build_sheet("contestant", contestant_frames),
        "contestant_f": build_sheet("contestant_f", lambda v: contestant_frames(v, "f")),
        "unpaid_intern": build_sheet("unpaid_intern", intern_frames),
    }
    import enemy_art
    sheets.update(enemy_art.build(SPRITES))
    import biome_art
    tilesets, props, loot = biome_art.build(TILES, SPRITES)
    tilesets = dict({"sewers": build_tiles()}, **tilesets)
    import lot_art
    tilesets.update(lot_art.build(TILES, SPRITES))
    write_meta(sheets, tilesets, props, loot)
    import fx_art
    fx_art.build(SPRITES)

    import title_art  # last: it reads the sheets and tiles written above
    title_art.build()
    if "--preview" in sys.argv:
        preview(sys.argv[sys.argv.index("--preview") + 1], list(sheets))
    print("ok:", ", ".join(sheets), "+ tiles:", ", ".join(tilesets), "+ props:", ", ".join(props))


if __name__ == "__main__":
    main()
