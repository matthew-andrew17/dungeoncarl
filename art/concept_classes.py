#!/usr/bin/env python3
"""Concept boards for the base-class + subclass system (docs/CLASS_CONCEPTS.md): one board per base
class showing the accent ramp, the base's kit row, its three subclass silhouettes on the parametric
enemy rig (costume-only concepts, painted at the enemy's own scale) and the promotion flow.

    py art\\concept_classes.py        # writes docs/art/classes/*.png
"""
from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_slice as ms  # noqa: E402
import enemy_art as ea  # noqa: E402
from make_slice import hexc  # noqa: E402

OUT = os.path.join(ms.ROOT, "docs", "art", "classes")
FONT = os.path.join(os.environ.get("WINDIR", "C:/Windows/Fonts"), "segoeui.ttf")
FONT_B = os.path.join(os.environ.get("WINDIR", "C:/Windows/Fonts"), "bahnschrift.ttf")


def font(size, bold=False):
    try:
        return ImageDraw.Draw(Image.new("RGB", (1, 1))).font if False else __import__("PIL.ImageFont", fromlist=["truetype"]).truetype(FONT_B if bold else FONT, size)
    except OSError:
        return ImageDraw.Draw(Image.new("RGB", (1, 1))).font if False else __import__("PIL.ImageFont", fromlist=["truetype"]).truetype("arial.ttf", size)


# --- Subclass costume concepts: reuse the enemy rig's parts, recoloured and re-proped ----------------------------------------------------------------

def _recolor(spec: dict, sleeve, pants, shoes=None) -> dict:
    s = dict(spec)
    s["sleeve"] = sleeve
    s["legs"] = ("trousers", pants)
    if shoes is not None:
        s["shoes"] = shoes
    return s


def berserker():
    return _recolor(ea.middle_manager(), hexc("8a2a2a"), hexc("3a2420"), hexc("1c1410"))


def gladiator():
    return _recolor(ea.period_footman(), hexc("a03650"), hexc("561626"), hexc("2a1a14"))


def duelist():
    s = _recolor(ea.seasonal_temp(), hexc("e9e6dc"), hexc("2e3646"))
    return s


def sniper():
    return _recolor(ea.shift_supervisor(), hexc("4a5a3a"), hexc("3a4230"))


def beastmaster():
    return _recolor(ea.method_actor(), hexc("6a5a3a"), hexc("4a3c28"))


def poaker():
    return _recolor(ea.sewer_spitter(), hexc("4a6a4a"), hexc("2e3a30"))


def warcaller():
    return _recolor(ea.reply_all_slinger(), hexc("7a3a8a"), hexc("3a2a4a"))


def dissident():
    return _recolor(ea.script_doctor(), hexc("1c1c22"), hexc("14141a"))


def lorekeeper():
    return _recolor(ea.hr_rep(), hexc("3a4a6a"), hexc("2a3448"))


def shadow():
    return _recolor(ea.brand_safety_officer() if hasattr(ea, "brand_safety_officer") else ea.hr_rep(), hexc("101014"), hexc("0c0c10"))


def cutpurse():
    return _recolor(ea.rehired_intern() if hasattr(ea, "rehired_intern") else ea.seasonal_temp(), hexc("2e3646"), hexc("242a36"))


def acrobat():
    return _recolor(ea.background_extra() if hasattr(ea, "background_extra") else ea.seasonal_temp(), hexc("c85a2a"), hexc("3a3040"))


SUBS = {
    "mage": [("Pyromancer", "burn everything", "fire_wall branch, Ignite", "+mana regen", "-10% max health", hexc("ff7a15")),
             ("Geomancer", "control the floor", "Stone Spikes, quake root", "+4 armor, slow immune", "-8% move speed", hexc("8a7a5a")),
             ("Necromancer", "corpses are resources", "raise_ghoul, mana leech", "+20 mana, kills refund", "ally cap -1", hexc("6a4a8a"))],
    "fighter": [("Berserker", "hurt you, hurt me", "bloodletting aura, last_stand", "+15% damage, kill lifesteal", "-50% healing, -2 armor", hexc("c0392b")),
                ("Gladiator", "the crowd loves it", "spotlight taunt, finale upgrade", "+25% hype, +25% finisher", "shop prices +10%", hexc("d4af37")),
                ("Duelist", "one blade, one chance", "riposte parry, dash-strike", "+10% crit, +15% attack speed", "-15% max health", hexc("e9e6dc"))],
    "hunter": [("Sniper", "one shot, one roar", "headshot pierce, mark execute", "+40% charge damage, +20% vision", "-5% speed, no ammo drops", hexc("4a5a3a")),
               ("Beastmaster", "the Panda, promoted", "panda_army, handle_in taunt", "+30% ally damage, +50% leash", "-10% own damage", hexc("6a5a3a")),
               ("Poaker", "status everything", "venom vials, toxic quiver", "+50% status duration, slow immune", "ammo prices +15%", hexc("4a6a4a"))],
    "bard": [("Warcaller", "hype as a weapon", "battle hymn aura, encore reset", "+10% party damage, -10% cooldowns", "-10% self damage", hexc("7a3a8a")),
             ("Dissident", "the banned song", "dissonance fear, blackout silence", "+50% fear, +10% unseen bonus", "-25% hype gain", hexc("1c1c22")),
             ("Lorekeeper", "knowledge is loot", "field notes reveal, affix sight", "+10% loot quality, rarity reveal", "charisma growth 0", hexc("3a4a6a"))],
    "rogue": [("Shadow", "unseen bonus, personified", "shadow step, vanish aggro drop", "+50% ambush damage", "-20% dark vision", hexc("101014")),
              ("Cutpurse", "gold is the real loot", "pickpocket gold, midas burst", "+30% gold find", "-15% XP gain", hexc("d4af37")),
              ("Acrobat", "movement as a build", "wall run, roll through enemies", "+15% speed, -30% dodge cd", "-3 armor", hexc("c85a2a"))],
    "monk": [("Zen", "the quiet fist", "deflect (parry all), slow aura", "+i-frames, +aura slow", "-10% damage", hexc("e9e6dc")),
             ("Drunken Master", "the wobbling style", "sway (dodge through), sake bomb", "+25% dodge, random bonus", "random penalty (the paperwork)", hexc("8a6a3a")),
             ("Iron Palm", "break the set", "structure smash (wall damage), quake", "+50% vs walls/props", "-20% vs moving targets", hexc("6a6a72"))],
}

BASE_ACCENT = {
    "mage": hexc("ff7a15"), "fighter": hexc("ccd1e6"), "hunter": hexc("8ccc66"),
    "bard": hexc("c86ae0"), "rogue": hexc("5a6a8a"), "monk": hexc("e0c86a"),
}

BASE_ROWS = {
    "mage": ("Mage (ex-Pyromancer)", "Ranged caster, mana", "staff: Fire Bolt", "Blink", "Intellect 4 (+0.35/lvl)", "max_mana +15, mana_regen +0.25"),
    "fighter": ("Fighter", "Melee", "sword: Longsword combo", "Shoulder Check", "Might 3 / Vitality 2", "armor +3"),
    "hunter": ("Hunter", "Ranged", "bow: Shortbow (charge)", "Tumble", "Agility 4 (+0.35/lvl)", "move_speed +5%"),
    "bard": ("Bard (new)", "Support, crowd, hype", "lute: Power Chord", "Tumble", "Charisma 4 (+0.35/lvl)", "hype gain +15%"),
    "rogue": ("Rogue (new)", "Stealth, crits, mobility", "dagger: Sickening Steel", "Dodge Roll", "Agility 4 (+0.35/lvl)", "ambush damage +20%"),
    "monk": ("Monk (new)", "Unarmed brawler, status", "fists: Open Hand", "Shoulder Check", "Might 2 / Vitality 2", "status duration +25%"),
}

COSTUMES = {
    "fighter": {"Berserker": berserker, "Gladiator": gladiator, "Duelist": duelist},
    "hunter": {"Sniper": sniper, "Beastmaster": beastmaster, "Poaker": poaker},
    "bard": {"Warcaller": warcaller, "Dissident": dissident, "Lorekeeper": lorekeeper},
    "rogue": {"Shadow": shadow, "Cutpurse": cutpurse, "Acrobat": acrobat},
    "mage": {},
}


def board(base: str) -> Image.Image:
    W, H = 1600, 900
    img = Image.new("RGB", (W, H), (12, 13, 18))
    d = ImageDraw.Draw(img)
    accent = BASE_ACCENT[base]
    title, role, weapon, dodge, attrs, mods = BASE_ROWS[base]
    d.text((40, 28), title.upper(), font=font(44, True), fill=(240, 240, 245))
    d.text((40, 86), "BASE CLASS CONCEPT  ·  subclass promotions are earned in the dungeon", font=font(18), fill=(150, 150, 165))
    # accent ramp
    x = 40
    d.text((40, 140), "ACCENT", font=font(16, True), fill=(255, 211, 77))
    for i in range(6):
        t = i / 5.0
        c = tuple(int(accent[j] * (0.45 + 0.55 * t)) for j in range(3))
        d.rectangle((x + i * 34, 168, x + i * 34 + 30, 196), fill=c)
    x = 280
    d.text((x, 140), "KIT", font=font(16, True), fill=(255, 211, 77))
    d.text((x, 168), f"{role}   ·   {weapon}   ·   dodge: {dodge}", font=font(18), fill=(210, 210, 220))
    d.text((x, 196), f"attributes: {attrs}   ·   modifiers: {mods}", font=font(16), fill=(170, 170, 185))
    # promotion flow
    fy = 250
    d.text((40, fy), "PROMOTION FLOW", font=font(16, True), fill=(255, 211, 77))
    boxes = [("CASTING CALL", "pick the base"), ("CLEARED FLOOR 3", "the show offers a promo"),
             ("SUBCLASS CARD", "3 cards + stay base"), ("PERMANENT", "saved, guild, stars +1")]
    bx = 40
    for i, (t, s) in enumerate(boxes):
        d.rectangle((bx, fy + 30, bx + 250, fy + 92), outline=accent, width=2, fill=(20, 22, 30))
        d.text((bx + 12, fy + 40), t, font=font(18, True), fill=(235, 235, 240))
        d.text((bx + 12, fy + 66), s, font=font(14), fill=(160, 160, 175))
        if i < 3:
            d.line((bx + 250, fy + 61, bx + 290, fy + 61), fill=accent, width=3)
            d.polygon([(bx + 290, fy + 61), (bx + 278, fy + 54), (bx + 278, fy + 68)], fill=accent)
        bx += 290
    # subclass columns
    cy = 400
    d.text((40, cy - 36), "SUBCLASSES (3, all earned)", font=font(16, True), fill=(255, 211, 77))
    subs = SUBS[base]
    costumes = COSTUMES.get(base, {})
    cx = 40
    for (name, fantasy, skills, bonus, downside, sc) in subs:
        d.rectangle((cx, cy, cx + 480, cy + 300), outline=(60, 62, 74), width=2, fill=(18, 20, 28))
        d.rectangle((cx, cy, cx + 480, cy + 8), fill=sc)
        d.text((cx + 16, cy + 20), name.upper(), font=font(26, True), fill=(240, 240, 245))
        d.text((cx + 16, cy + 56), fantasy, font=font(16), fill=(sc[0], sc[1], sc[2]) if isinstance(sc, tuple) else sc)
        y = cy + 92
        for label, text in (("NEW SKILLS", skills), ("BONUS", bonus), ("DOWNSIDE", downside)):
            d.text((cx + 16, y), label, font=font(13, True), fill=(140, 140, 155))
            d.text((cx + 16, y + 20), text, font=font(15), fill=(210, 210, 220))
            y += 56
        # silhouette: the enemy rig's costume where one matches, else a flat tint block
        make = costumes.get(name)
        if make is not None:
            try:
                spec = make()
                frame = ea.build_enemy_sheet.__wrapped__ if False else None
                sheet_img = _silhouette(spec)
                if sheet_img is not None:
                    big = sheet_img.resize((sheet_img.width * 3, sheet_img.height * 3), Image.NEAREST)
                    img.paste(big, (cx + 360, cy + 20), big)
            except Exception:
                pass
        else:
            d.rectangle((cx + 380, cy + 40, cx + 440, cy + 160), fill=(30, 32, 42), outline=sc if isinstance(sc, tuple) else hexc("444455"))
            d.text((cx + 384, cy + 170), "concept", font=font(12), fill=(120, 120, 135))
        cx += 520
    return img


def _silhouette(spec: dict):
    """Paint the costume spec's front idle frame at 1x and return it as an image (or None)."""
    try:
        views = ea.frames(spec, "front")
        anims = list(views.keys())
        if "idle" not in anims:
            return None
        frame, _hand = views["idle"][0]
        return frame
    except Exception:
        return None


def main():
    os.makedirs(OUT, exist_ok=True)
    for base in ("mage", "fighter", "hunter", "bard", "rogue", "monk"):
        img = board(base)
        img.save(os.path.join(OUT, base + "_board.png"), optimize=True)
        print("wrote", base)
    # overview strip
    boards = [Image.open(os.path.join(OUT, b + "_board.png")) for b in ("mage", "fighter", "hunter", "bard", "rogue", "monk")]
    strip = Image.new("RGB", (1600, 900 * 3), (0, 0, 0))
    for i, b in enumerate(boards):
        strip.paste(b.resize((800, 450), Image.LANCZOS), ((i % 2) * 800, (i // 2) * 450))
    strip.save(os.path.join(OUT, "overview.png"), optimize=True)
    print("wrote overview")


if __name__ == "__main__":
    main()