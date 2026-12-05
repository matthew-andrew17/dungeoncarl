# Art Direction — M6 style guide

Status: **style locked 2026-12-17: A base + B broadcast UI/lighting + D impact FX, tweaked per biome**
(see "Locked style" below). Detailed numbers (master palette, outline colours) are filled in with the first
slice. The four options are kept below for reference.

All four concepts show the same scene so they compare fairly: Carl-alike (boxers, leather jacket,
folding chair) against three goblin "unpaid interns" with lanyards and mugs, on a sewer TV set with a
camera drone, a loot box and a lower-third chyron. They are AI mockups for *mood only*: the pixel grid,
proportions and text are not accurate. Final assets must be made or licensed separately.

Fixed constraints from the engine (any option must fit):

- Base viewport **640×360**, integer-scaled (1280×720 window = 2×; 1080p = 3×).
- Isometric 2:1 tiles, currently **32×16** (`ArenaTiles.TILE_SIZE`).
- Fog of war, cover silhouettes, light/dark (Gravemark) and per-show tinting already exist and must stay readable.
- Local co-op (M7): 2–4 players must be told apart at a glance.

---

## A — "Prime-Time 16-bit"

![A](art/concepts/a_prime_time_16bit.png)

SNES / *Heroes of Hammerwatch* look: saturated, clean, dark outlines, readable silhouettes.

| | |
|---|---|
| Palette | ~48 colours, 1 master palette + per-show accent ramps (Velocorp corporate blue/orange, Borant gold, Gravemark violet) |
| Character size | ~32 px tall (fits 32×16 tiles) |
| Tiles | keep 32×16 |
| Outline | 1 px dark coloured outline (not pure black), selective inner lines |
| UI | chunky bevelled panels, bright TV chyron |
| Pros | Most readable for hack-and-slash; cheapest per sprite; huge asset-pack ecosystem; fits the current camera |
| Cons | Safe/familiar; satire must come from content, not the look |
| Cost | Low–medium. Asset packs can seed tiles; characters made in Aseprite |

## B — "Grimy Late-Night Cable"

![B](art/concepts/b_late_night_cable.png)

Dark, neon accents, VHS/CRT overlay, REC timecode, trashy broadcast graphics.

| | |
|---|---|
| Palette | Dark low-saturation base + 3–4 neon accents per show |
| Character size | ~32 px |
| Tiles | 32×16 |
| Outline | Rim light instead of outline; neon edge glow on threats |
| UI | Broadcast overlay: REC dot, timecode, scrolling ticker, "LIVE" bug, scanlines (toggleable) |
| Pros | Strongest *satire of TV* identity; lighting does a lot of work (fits Gravemark stealth) |
| Cons | Readability risk in big fights and co-op; CRT filter tiring over long runs; needs lighting tech (Light2D / normal maps) |
| Cost | Medium. Fewer colours per sprite, but lighting and shader work |

## C — "HD pixel"

![C](art/concepts/c_hd_pixel.png)

*Hyper Light Drifter* / *Eastward*: painterly pixels, muted teal and rose, light shafts, atmosphere.

| | |
|---|---|
| Palette | ~64+ colours, soft gradients, atmospheric perspective |
| Character size | 48–64 px |
| Tiles | 64×32 (all level/collision tuning scales ×2, or the camera zooms out) |
| Outline | None/soft, lit by environment |
| UI | Minimal, elegant |
| Pros | Most beautiful; strong key-art potential |
| Cons | 3–4× the cost per sprite and animation; tone is melancholic, fights the comedy; biggest engine change |
| Cost | High. Likely needs a commissioned artist |

## D — "Saturday-morning cartoon"

![D](art/concepts/d_saturday_morning.png)

Thick black outlines, flat bright colours, big heads, squash and stretch, comic impact stars.

| | |
|---|---|
| Palette | ~24 colours, flat with 2-tone cel shading |
| Character size | ~32–40 px, chibi (head ≈ 1/3 of height) |
| Tiles | 32×16 |
| Outline | 2 px black outline on characters, 1 px on props |
| UI | Game-show scoreboard: rounded frames, star bursts, bold lower-thirds |
| Pros | Funniest; faces read at small size; very readable; cheap palette; impact FX sell hits (juice) |
| Cons | Can read as "kids' game" and undercut the cruder satire; thick outlines eat pixels at 32 px |
| Cost | Low–medium |

---

## Recommendation

**A as the base, with B's broadcast UI and lighting accents, and a pinch of D's impact FX.**

- A's readable 32 px sprites keep combat, co-op and the existing 32×16 maps unchanged.
- B's REC/timecode/ticker overlay and chyrons carry the satire in the UI, not the sprites, and it can
  vary per show-runner (Borant glossy game-show, Gravemark gothic late-night, Velocorp corporate webcast).
- D's comic impact stars and squash-and-stretch on hits/finishers give juice without changing the base.
- C is best kept for key art (title screen, loading cards), not in-game sprites.

## Locked style

Picked: the recommendation, **plus per-biome tweaks**. The remaining choices take the recommended defaults
until the first slice proves otherwise:

| Decision | Locked as |
|---|---|
| Style | A "Prime-Time 16-bit" base; B broadcast overlay, chyrons and lighting accents; D impact stars and squash-and-stretch on hits and finishers; C only for key art |
| Character size | 32 px |
| Directions | 4 iso diagonals, 2 drawn (SE, NE) + mirror; add straight N/S only if motion reads badly |
| Outline | 1 px dark *coloured* outline (darkest ramp step of the sprite's colour, not black); threats get B's neon rim |
| Source | Self-made in Aseprite; asset packs allowed as a base for tiles and props, repainted to the master palette |

### Per-biome tweaks

One master palette and one sprite set for actors; each **biome** (set) changes only the dials below, so
enemies and players stay readable everywhere and a new biome is mostly a tileset plus a dial sheet.

| Dial | What it changes |
|---|---|
| Accent ramp | 2 ramps of ~6 colours added to the master palette for tiles, props and lights |
| Ambient + light | Overall tint (`CanvasModulate`), light colour and how dark unlit tiles get |
| Broadcast overlay | Strength of B's scanlines/grain/REC bug (0 = clean, 1 = full VHS); always player-toggleable |
| Chyron skin | Lower-third shape, font and colours (per show-runner, varied per biome) |
| Impact FX flavour | D's star bursts recoloured/reshaped (sparks, paper, bone dust, splinters) |
| Props + particles | Furniture, hazards and ambient particles |

| Biome (show) | Accent ramps | Ambient / light | Overlay | Chyron | Impacts | Props / particles |
|---|---|---|---|---|---|---|
| **The Sewers** (Velocorp) | slime green, rust orange | warm work-lamp pools over teal-grey murk | 0.3, "live feed" | corporate webcast bar, blue/orange | sludge splats + yellow stars | pipes, cones, hazard tape, drips, flies |
| **Cubicle Farm** (Velocorp) | beige, monitor blue | flat flicker of fluorescents, cold blue server room | 0.2, clean "all-hands" stream | slide-deck lower-third | paper and staples burst | desks, plants, coolers, copiers, floating memos |
| **Ossuary Set** (Gravemark) | bone ivory, candle amber | very dark, candle-lit amber pools | 0.6, film grain + letterbox | gothic serif card | bone dust + violet sparks | candles, skulls, coffins, dust motes |
| **Hollowmere Manor** (Gravemark) | burgundy, faded gold | moonlit violet with warm lamp pockets | 0.5, film grain | ornate prestige-drama title | splinters + rose petals | portraits, chandeliers, rugs, curtains, moths |

Rules: actors never take the biome tint at full strength (cap ~30%) and keep their outline, so
enemies read the same everywhere. Gravemark's light/dark uses the ambient dial; fog of war stays black,
so the two are never confused (fourth M4 playtest note).

## Decisions (resolved, kept for history)

1. **Style**: A, B, C, D, or a mix (recommended: A + B UI + D impacts).
2. **Character size**: 32 px (recommended) or 48 px.
3. **Directions**: 8 directions, or 4 + mirroring (recommended: 4 diagonal + mirror = 2 drawn for iso, plus 2 for up/down later).
4. **Outline**: coloured 1 px (A), none (B/C), or black 2 px (D).
5. **Source**: self-made in Aseprite, asset packs as a base, or a commissioned artist for the player + 6 enemies.

## Animation budget (per character, 32 px)

| Animation | Frames | Notes |
|---|---|---|
| Idle | 4 | breathing / fidget |
| Run | 6–8 | |
| Attack | 4–6 per weapon family | chair slam, sword arc, hammer wind-up, staff jab, bow draw |
| Cast | 4 | shared by spells |
| Dodge/roll | 4–6 | |
| Hurt | 2 | plus white flash (existing) |
| Death | 6 | plus a comedic "ratings" pose |

Weapons are separate sprites layered on a hand anchor, so classes don't need a sheet per weapon.

## Pipeline

1. Aseprite source files in `art/src/` (not shipped), one file per actor, tags per animation.
2. Export sprite sheets + JSON to `game/assets/sprites/` (CLI `aseprite -b --sheet ... --data ...`).
3. Import into `SpriteFrames` resources; actors move from code-drawn placeholders to `AnimatedSprite2D`
   inside `.tscn` scenes (planned since M0).
4. Tiles: a `TileSet` per biome with autotile terrains replacing the procedural decorate step.
5. Style guide locked here: master palette `.gpl`, sizes, outline rule, frame budgets, per-show accents.

The first slice after the pick: the player, the goblin intern, one Velocorp sewer tileset, and the chyron UI.
