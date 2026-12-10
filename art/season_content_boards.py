#!/usr/bin/env python3
"""Season-content visuals for every show-runner and every season (docs/CONCEPTS.md): one overview
poster per show (title, logo-style wordmark, accent, season list with premise lines, the season's
sets and their story justification) and one poster per new season's biome set.

Writes docs/art/20261209_seasoncontent/*.png

    py art\\season_content_boards.py
"""
from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_slice as ms  # noqa: E402
from make_slice import hexc  # noqa: E402

OUT = os.path.join(ms.ROOT, "docs", "art", "20261209_seasoncontent")
WD = os.environ.get("WINDIR", "C:/Windows/Fonts")


def font(size, bold=False):
    name = "bahnschrift.ttf" if bold else "segoeui.ttf"
    try:
        return ImageFont.truetype(os.path.join(WD, name), size)
    except OSError:
        return ImageFont.load_default()


def wrap(d, text, f, width):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=f) <= width:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines


# --- Show definitions --------------------------------------------------------------------------------

ARCS = {
    "velocorp": [
        ("S1", ["E1 The Offer (Sewers)", "E2 Going Over Their Heads (Sewers)", "E3 The Corner Office (Sewers)", "E4 The Poison Pill (Cubicle Farm)", "E5 Slide 47 (Cubicle Farm)"], "sewers"),
        ("S2", ["E1 The Empty Office (Docks)", "E2 Inventory (Docks)", "E3 The Last Pallet (Docks)", "E4 Follow the Arrows (Showroom)", "E5 Self-Serve (Showroom)"], "docks"),
    ],
    "gravemark": [
        ("S1", ["E1 The Letter (Manor)", "E2 Portrait No. 14 (Manor)", "E3 The Staff Ledger (Manor)", "E4 The Family Crypt (Ossuary)", "E5 Final Timesheet (Ossuary)", "E6 The Deed (Ossuary)"], "manor"),
        ("S2", ["E1 The Gates (The Grounds)", "E2 The Empty Grave (The Grounds)", "E3 The Reading (Manor)", "E4 Eleven Relatives (Manor)", "E5 Below Stairs (Kitchens)", "E6 The Washing Up (Kitchens)"], "hedge"),
    ],
    "bureau": [
        ("S1", ["E1 Form 7B (Archive)", "E2 Pre-Approved (Archive)", "E3 The Clerk's Desk (Archive)", "E4 Not On Any Map (Condemned Wing)", "E5 Shelf 9 (Condemned Wing)"], "archive"),
    ],
}

SET_COLORS = {
    "sewers": hexc("4a6a5a"), "cubicle": hexc("56677d"), "manor": hexc("6e1f2e"),
    "ossuary": hexc("8a7a5a"), "docks": hexc("e8b52a"), "showroom": hexc("2f6fd0"),
    "hedge": hexc("3c7a3a"), "kitchens": hexc("b06a2c"), "archive": hexc("3f6a52"), "condemned": hexc("d9c23a"),
}


def arc_strip(show: dict) -> Image.Image:
    """One row per season: the chapters as tiles, coloured by the set they are shot on."""
    arcs = ARCS[show["id"]]
    W = 1400
    rowh = 96
    H = 96 + len(arcs) * rowh + 50
    tw = (W - 110 - 40) // 6 - 12
    img = Image.new("RGB", (W, H), (10, 11, 16))
    d = ImageDraw.Draw(img)
    ac = show["accent"]
    d.text((40, 24), "%s — SEASON ARCS" % show["name"], font=font(30, True), fill=(240, 240, 245))
    d.text((40, 62), "one tile per floor; the colour is the set it is shot on (the story walks the sets)", font=font(15), fill=(150, 150, 165))
    y = 96
    for label, chapters, _ in arcs:
        d.text((40, y), label, font=font(20, True), fill=ac)
        x = 110
        for ch in chapters:
            # "E1 The Offer (Sewers)" -> title + set key
            title, _, setpart = ch.partition("(")
            setpart = setpart.rstrip(")")
            key = setpart.split(" ")[0].lower()
            col = SET_COLORS.get(key, hexc("444455"))
            d.rectangle((x, y, x + tw, y + 64), outline=(52, 55, 68), width=1, fill=(18, 20, 28))
            d.rectangle((x, y, x + tw, y + 4), fill=col)
            d.text((x + 8, y + 10), title, font=font(13, True), fill=(225, 225, 235))
            d.text((x + 8, y + 32), setpart, font=font(12), fill=col if isinstance(col, tuple) else col)
            x += tw + 12
        y += rowh
    # legend
    ly = H - 34
    x = 40
    d.text((40, ly), "SETS:", font=font(13, True), fill=(140, 140, 155))
    x = 100
    for key, col in SET_COLORS.items():
        d.rectangle((x, ly + 2, x + 14, ly + 16), fill=col)
        d.text((x + 20, ly), key.replace("_", " "), font=font(13), fill=(180, 180, 195))
        x += 30 + int(d.textlength(key.replace("_", " "), font=font(13))) + 24
    return img


SHOWS = [
    dict(
        id="velocorp", name="VELOCORP PRODUCTIONS", showrunner="Chad, Executive Producer",
        accent=hexc("ff5a58"), genre="ACTION", genre_note="fast, open, readable, loot-forward",
        seasons=[
            dict(num=1, title="HOSTILE TAKEOVER", status="in game",
                 premise="Chad wants to buy Dungeon Management's dungeon after a rent increase; with head office locked, you go in the back way through the Sewers and up to the boardroom. (The one meta season.)",
                 sets=["The Sewers (the back way in)", "The Cubicle Farm (Management's head office)"],
                 why="Action: open floors, partitions for cover. The story climbs the org chart: drains, corner office, board meeting."),
            dict(num=2, title="ASSET RECOVERY", status="concept",
                 premise="Velocorp now owns everything Management owned: every chair, and 400 temps on lifetime contracts. Nobody told Facilities. Gordon, the Facilities Manager, is crating up head office and shipping it down to a liquidation sale in the Showroom. Get the chairs back before the last pallet is sold.",
                 sets=["The Loading Docks (new: freight level, open_plan)", "The Showroom (new: flat-pack warehouse, model rooms, arrows on the floor)"],
                 why="Follows S1's 'we bought the furniture'. A straight repo caper: follow the crates down. The brightest, most readable sets yet; display stock is loot. Boss: Gordon on the Reach Truck."),
        ],
    ),
    dict(
        id="gravemark", name="GRAVEMARK PICTURES", showrunner="Auteur Viktor Gravemark",
        accent=hexc("9e8cff"), genre="HORROR", genre_note="dark, closed, dread; the light is the mechanic",
        seasons=[
            dict(num=1, title="THE HOLLOWMERE INHERITANCE", status="in game",
                 premise="The Hollowmere curse keeps Lady Hollowmere alive until her runaway son Edmund signs for the house, its debts and its gravy boat. You go into the manor to find him.",
                 sets=["Hollowmere Manor (manor)", "The Ossuary Set (the family crypt)"],
                 why="Candle-lit dread; the story walks the estate from letter to deed."),
            dict(num=2, title="THE READING OF THE WILL", status="concept",
                 premise="Lady Hollowmere is dead, and furious about it. Her will leaves the house and the curse to whoever holds the gravy boat at dawn. The relatives gather at midnight and vanish one by one. You are the executor.",
                 sets=["The Grounds (new: open night lawns, lake and her grave)", "Hollowmere Manor (returns: the reading)", "The Kitchens (new: below stairs, the great sink)"],
                 why="A straight country-house mystery that picks up every S1 thread: no signature means a will, Edmund returns as a ghost, and the unwashed gravy holds the curse. Grounds, house, kitchens: the night in order. Boss: The Gravy."),
        ],
    ),
    dict(
        id="bureau", name="THE BUREAU OF SPECTACLE", showrunner="Assistant Commissioner Prudence Vellum",
        accent=hexc("5fd08a"), genre="PROCEDURAL", genre_note="public-access government TV; contracts pay big",
        seasons=[
            dict(num=1, title="THE ANNUAL INSPECTION", status="concept",
                 premise="Harold Bligh, the Office of Dungeon Safety's Senior Inspector, has never missed a filing in 31 years. Last week his forms stopped, halfway through the Archive. You are deputised as Acting Inspector: finish the inspection and follow his paperwork.",
                 sets=["The Archive (new: the records vault)", "The Condemned Wing (new: begun 1712, never signed off, on no map)"],
                 why="A missing-person procedural told through a paper trail. The twist: every inspection was stamped PASSED in advance by the Clerk of Records. Form 7B is both the story and the contracts rule. Satire of rubber-stamp bureaucracy; nothing about TV."),
        ],
    ),
]


def poster(show: dict) -> Image.Image:
    W, H = 1400, 980
    img = Image.new("RGB", (W, H), (10, 11, 16))
    d = ImageDraw.Draw(img)
    ac = show["accent"]
    # header band
    d.rectangle((0, 0, W, 150), fill=(16, 18, 26))
    d.rectangle((0, 146, W, 150), fill=ac)
    d.text((40, 30), show["name"], font=font(52, True), fill=(240, 240, 245))
    d.text((40, 96), "SHOW-RUNNER: %s   ·   GENRE: %s (%s)" % (show["showrunner"], show["genre"], show["genre_note"]),
           font=font(19), fill=(170, 170, 185))
    # accent chips
    x = W - 260
    for i in range(6):
        t = i / 5.0
        c = tuple(int(ac[j] * (0.4 + 0.6 * t)) for j in range(3))
        d.rectangle((x + i * 38, 40, x + i * 38 + 34, 74), fill=c)
    # season columns
    y = 180
    seasons = show["seasons"]
    colw = (W - 80 - (len(seasons) - 1) * 30) // len(seasons)
    for si, season in enumerate(seasons):
        x0 = 40 + si * (colw + 30)
        d.rectangle((x0, y, x0 + colw, H - 60), outline=(52, 55, 68), width=2, fill=(15, 17, 24))
        d.rectangle((x0, y, x0 + colw, y + 6), fill=ac)
        d.text((x0 + 18, y + 18), "SEASON %d" % season["num"], font=font(16, True), fill=(255, 211, 77))
        d.text((x0 + 18, y + 44), season["title"], font=font(30, True), fill=(240, 240, 245))
        d.text((x0 + 18, y + 84), season["status"].upper(), font=font(14, True),
               fill=(120, 200, 120) if season["status"] == "in game" else (220, 170, 90))
        yy = y + 116
        d.text((x0 + 18, yy), "PREMISE", font=font(14, True), fill=(140, 140, 155))
        yy += 24
        for ln in wrap(d, season["premise"], font(16), colw - 36):
            d.text((x0 + 18, yy), ln, font=font(16), fill=(215, 215, 225))
            yy += 24
        yy += 14
        d.text((x0 + 18, yy), "SETS", font=font(14, True), fill=(140, 140, 155))
        yy += 24
        for s in season["sets"]:
            for ln in wrap(d, "·  " + s, font(15), colw - 36):
                d.text((x0 + 18, yy), ln, font=font(15), fill=(200, 200, 212))
                yy += 22
            yy += 6
        yy += 10
        d.text((x0 + 18, yy), "WHY IT FITS (genre + story)", font=font(14, True), fill=(140, 140, 155))
        yy += 24
        for ln in wrap(d, season["why"], font(15), colw - 36):
            d.text((x0 + 18, yy), ln, font=font(15), fill=(190, 190, 205))
            yy += 22
        arc = ARCS[show["id"]][si] if si < len(ARCS[show["id"]]) else None
        if arc:
            yy += 16
            d.text((x0 + 18, yy), "CHAPTERS (one per floor)", font=font(14, True), fill=(140, 140, 155))
            yy += 26
            for ch in arc[1]:
                title, _, setpart = ch.partition("(")
                col = SET_COLORS.get(setpart.rstrip(")").split(" ")[0].lower(), hexc("444455"))
                d.rectangle((x0 + 18, yy + 4, x0 + 30, yy + 16), fill=col)
                d.text((x0 + 40, yy), title.strip(), font=font(15, True), fill=(225, 225, 235))
                d.text((x0 + 40 + d.textlength(title.strip() + "  ", font=font(15, True)), yy), setpart.rstrip(")"),
                       font=font(15), fill=col)
                yy += 24
    d.text((40, H - 40), "docs/CONCEPTS.md  ·  concepts only; Season 1 of Velocorp and Gravemark is in the game", font=font(14), fill=(110, 110, 125))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for show in SHOWS:
        img = poster(show)
        img.save(os.path.join(OUT, show["id"] + "_poster.png"), optimize=True)
        print("wrote", show["id"], "poster")
        arc = arc_strip(show)
        arc.save(os.path.join(OUT, show["id"] + "_arcs.png"), optimize=True)
        print("wrote", show["id"], "arcs")
    print("done")


if __name__ == "__main__":
    main()