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
        ("S2", ["E1 The Audit Notice (Docks)", "E2 Badge In (Docks)", "E3 The Freight Elevator (Docks -> Cathedral)", "E4 Performance Improvement (Cathedral)", "E5 Synergy Check (Cathedral)"], "docks"),
    ],
    "gravemark": [
        ("S1", ["E1 The Letter (Manor)", "E2 Portrait No. 14 (Manor)", "E3 The Staff Ledger (Manor)", "E4 The Family Crypt (Ossuary)", "E5 Final Timesheet (Ossuary)", "E6 The Deed (Ossuary)"], "manor"),
        ("S2", ["E1 The Call Sheet (Cathedral)", "E2 Table Read (Cathedral)", "E3 The Green Room Tapes (Cathedral -> Screening)", "E4 Residuals (Screening)", "E5 The Stunt Double (Screening)", "E6 Production Monday (Screening)"], "cathedral"),
    ],
    "famework": [
        ("S1", ["E1 The Hold Music (Archive)", "E2 Brand Safety (Archive)", "E3 The Development Slate (Archive -> Screening)", "E4 Actors and Reasons (Screening)", "E5 The Cancellation Policy (Cancellation Vault)"], "archive"),
    ],
}

SET_COLORS = {
    "sewers": hexc("4a6a5a"), "cubicle_farm": hexc("56677d"), "manor": hexc("6e1f2e"),
    "ossuary": hexc("8a7a5a"), "docks": hexc("e8b52a"), "cathedral": hexc("3b6fd1"),
    "screening": hexc("c9a24a"), "archive": hexc("3f6a52"), "vault": hexc("8e2a20"), "writers": hexc("7a3a8a"),
}


def arc_strip(show: dict) -> Image.Image:
    """One row per season: the chapters as tiles, coloured by the set they are shot on."""
    arcs = ARCS[show["id"]]
    W = 1400
    rowh = 120
    H = 90 + len(arcs) * rowh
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
            key = setpart.split(" ")[0].lower().replace(" ", "_")
            col = SET_COLORS.get(key, hexc("444455"))
            d.rectangle((x, y, x + 200, y + 64), outline=(52, 55, 68), width=1, fill=(18, 20, 28))
            d.rectangle((x, y, x + 200, y + 4), fill=col)
            d.text((x + 8, y + 10), title, font=font(13, True), fill=(225, 225, 235))
            d.text((x + 8, y + 32), setpart, font=font(12), fill=col if isinstance(col, tuple) else col)
            x += 212
            if x > W - 220:
                x = 110
                y += 74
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
                 premise="Chad wants to buy Dungeon Management's dungeon after a rent increase; with head office locked, the player infiltrates via the Sewers and advances to the boardroom.",
                 sets=["The Sewers (entry-level position)", "The Cubicle Farm (head office)"],
                 why="Action genre: the office is the arena — open floor plans, partitions for cover, the raised-floor void as the pit. The story walks the player up the org chart: sewers -> drain office -> corner office -> board meeting."),
            dict(num=2, title="SYNERGY CHECK", status="concept",
                 premise="After the takeover, Velocorp owns the dungeon — and the dungeon owns Velocorp's payroll. Chad's first act as owner is a company-wide 'synergy audit'; the staff respond by unionising in the freight elevator.",
                 sets=["The Loading Docks (new: freight level, open_plan)", "The Server Cathedral (new: the dungeon's brain, shared with Gravemark S2)"],
                 why="The docks are where the audit happens (every role arrives as a crate) and where the strike gathers: the widest, brightest set yet — pure Velocorp action, no darkness. The Server Cathedral is the payoff floor: the audit's numbers live in the dungeon's own brain."),
        ],
    ),
    dict(
        id="gravemark", name="GRAVEMARK PICTURES", showrunner="Auteur Viktor Gravemark",
        accent=hexc("9e8cff"), genre="HORROR", genre_note="dark, closed, dread; the lights are the mechanic",
        seasons=[
            dict(num=1, title="THE HOLLOWMERE INHERITANCE", status="in game",
                 premise="The Hollowmere curse keeps Lady Hollowmere alive until her runaway son Edmund signs for the house and its debts; the player must find him.",
                 sets=["Hollowmere Manor (manor)", "The Ossuary Set (caverns; the family crypt)"],
                 why="Horror genre: the manor's candle-only lighting and the crypt's skull niches are the dread; the light/dark mechanic is the season's core tension. The story walks the estate: letter -> portrait -> ledger -> crypt -> timesheet -> deed."),
            dict(num=2, title="THE PRODUCTION", status="concept",
                 premise="Having survived the inheritance, the contestant is under contract: Viktor wants a production, not a haunting. The Manor's estate has been quietly renting out its cellars — and the cellars are the dungeon's old mainframe.",
                 sets=["The Server Cathedral (new: rack-walled caverns, LED-only light)", "The Screening Room (later concept: a haunted set)"],
                 why="Horror genre, carried: the Ossuary's candle-only dread becomes LED-only dread (cold, clinical). The racks are the estate's ledger — the machine that counts the Hollowmere debts. The Screening Room is the horror of being watched, played straight; Lady Hollowmere resurfaces as a residual claimant."),
        ],
    ),
    dict(
        id="famework", name="FAMEWORK NETWORK PICTURES", showrunner="The Network President (voice on hold music)",
        accent=hexc("5fd08a"), genre="PAPERWORK AS HORROR", genre_note="bureaucratic comedy; the feeling is still dread",
        seasons=[
            dict(num=1, title="THE HOLD MUSIC", status="concept",
                 premise="The network that buys everything wants the dungeon as Q3 content. Its show-runner is a voice on a hold-music loop, always 'just off a call'; the season is an approval quota: file every floor's compliance form to greenlight the slate.",
                 sets=["The Archive (new: filing-cabinet walls, paper-mountain pits)", "The Screening Room / The Writers' Room / The Cancellation Vault (later concepts)"],
                 why="Paperwork-as-horror genre: the cabinets are the walls, the paper mountains the pit, and the red-tape barriers are the season's light/dark equivalent (they open when you file the floor's form). The Archive shelves every season the network ever cancelled — including the dungeon's own acquisition paperwork: the through-line, literally filed."),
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
    d.text((40, H - 40), "docs/CONCEPTS.md  ·  concepts only; nothing here is in the game yet", font=font(14), fill=(110, 110, 125))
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