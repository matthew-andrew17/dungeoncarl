# Art Direction — M6 style guide

Status: **style locked 2026-12-17: A base + B broadcast UI/lighting + D impact FX, tweaked per biome**
(see "Locked style" below). Detailed numbers (master palette, outline colours) are filled in with the first
slice. The four options are kept below for reference.

All four concepts show the same scene so they compare fairly: a contestant (leather jacket,
folding chair; the boxers in the mockups were dropped in playtest 3 for trousers) against three goblin "unpaid interns" with lanyards and mugs, on a sewer TV set with a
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

### Biome concepts after the Sewers (2026-12-05)

Concept mockups and boards for the three biomes that follow the Sewers, rendered by `art/concept_biomes.py`
(`py art\concept_biomes.py`). Unlike the A–D concepts these are drawn at the real grid: 32×16 tiles, 24 px walls,
6 px front edges, the real contestant sheet, 1 px coloured outlines and the dial sheet above, so the tile painters
can move into `make_slice.py` when a biome is made for real. The Sewers mockup uses the shipped tiles, for
comparison. Each board has the palette ramps, all tiles at 4×, props, cast (with wind-up), impact FX and notes.

![Overview](art/biomes/overview.png)

| Biome | Mockup | Board | Key ideas |
|---|---|---|---|
| **The Cubicle Farm** (Velocorp, `open_plan`) | [mockup](art/biomes/cubicle_farm_mockup.png) | [board](art/biomes/cubicle_farm_board.png) | Carpet tiles where A and B are the same tile quarter-turned (random placement makes the office checkerboard); drywall walls with whiteboard / poster / vent variants; interior walls are shoulder-height fabric partitions; the pit is the raised-floor void with cables and LEDs; desks with CRTs, copier, cooler, plants; green evacuation arrows as a floor decal; floating memos; slide-deck lower third. Brightest biome. |
| **Hollowmere Manor** (Gravemark, `manor`) | [mockup](art/biomes/hollowmere_manor_mockup.png) | [board](art/biomes/hollowmere_manor_board.png) | Staggered parquet; damask wallpaper over wainscot with portrait (eyes follow you), candle-sconce and moonlit-window variants; front edges show only the wainscot; rugs as floor decals; candelabras are the light sources, moonbeams fall from the windows; dust-sheeted furniture; moths; ornate gold-bordered title-card chyron. |
| **The Ossuary Set** (Gravemark, `caverns`) | [mockup](art/biomes/ossuary_set_mockup.png) | [board](art/biomes/ossuary_set_board.png) | Uneven flagstones (bone chips, engraved grave slab); rough rock walls with skull niches, a candle niche with wax runs and stacked femurs; the Charnel Pit; candle clusters and every Candle-Lit Acolyte carry the only light; it is a film set, so a boom mic, director's chair and gaffer-tape 'T' marks tell the joke without text; letterbox, film grain and a REC bug. Darkest biome. |

**Implemented (2026-12-05).** The three tilesets, the props and the floor decoration are in the game:

| Piece | Where |
|---|---|
| Tilesets (all 21 `ArenaTiles` sources: floors, pit, walls and variants, wedges, wall-base decor) | `art/biome_art.py`, called by `make_slice.py`; `game/assets/tiles/<biome>.png`; `tile_art` on each biome |
| **Inner walls**: a 22nd tile, `ArenaTiles.INNER_WALL`, used for a full wall block with floor on two opposite sides (`ArenaTiles.is_inner_wall`) when the sheet has one. The Cubicle Farm's is a 16 px fabric partition | `arena_tiles.gd`, `arena_map.gd` |
| **Cracked walls**: sources 22 `CRACKED_WALL` and 23 `CRACKED_INNER` (an empty region where a biome has none) for the '%' secret walls: a taped drywall hole with insulation and a ripped partition (cubicle), peeled wallpaper over lath (manor), a bricked-up arch with a skull (ossuary). Biomes without one (the Sewers) keep a plain wall with `SecretWall`'s drawn hairlines; those also flash on a hit everywhere | `arena_map.gd` `wall_tile_source`, `secret_wall.gd` |
| **Loot boxes**: a 48×48 painted prize box per `LootBox` tier (cardboard Bronze, gift-wrapped Silver, sponsor crate Gold, riveted Platinum chest, marquee-bulb Legendary), closed and open, used by `LootBoxReveal` and the shop's box rows | `game/assets/sprites/loot_boxes.png`, `SpriteMeta.LOOT_BOX_*` |
| **Prop sprites** (desk and its turned-round `desk_back`, plant, cooler, copier, archive box, dust sheet, skull pile, candelabra, candles) in one sheet, with flame tips | `game/assets/sprites/props.png`, `SpriteMeta.PROPS`; `PropSprite` draws them; a plan prop's `facing` picks `<skin>_back` when it looks away from the camera (`FloorBuilder.prop_skin`), so each desk's monitor faces its chair |
| Per-biome prop skins (`BiomeDefinition.prop_skins`: prop kind -> sprite; e.g. the office's desks; crates stay crates on every set so loot reads, playtest 2026-12-08) | `Breakable.skin` |
| **Prop lights**: `BiomeDefinition.lamp_style` swaps Gravemark's work light for a candelabra (manor) or a candle cluster (ossuary), with flickering flames; the stand stands beside the lamp cell, not on the player | `Lamp`, `main.gd` |
| **Floor decoration** (`BiomeDefinition.floor_decor`): rugs (manor), evacuation arrows that point at the exit (cubicle), gaffer-tape marks (ossuary). Placement is pure and hashed from the seed | `FloorDecor`, on the `FloorDecals` layer |

Screenshots: [Cubicle Farm](art/biomes/ingame_cubicle_farm.png), [Hollowmere Manor](art/biomes/ingame_hollowmere_manor.png),
[Ossuary Set](art/biomes/ingame_ossuary_set.png).

**Enemies** (2026-12-06): the fourteen later-biome enemies (Cubicle Farm: Middle Manager, Reply-All Slinger, Seasonal
Temp, HR Rep, the VP of Synergy; Manor: Brooding Heir, Grieving Governess, Period-Accurate Footman, Script
Doctor, the Ossuary Curator; Ossuary: Background Extra, Candle-Lit Acolyte, Method Actor, Lady Hollowmere) come from one
parametric rig in `art/enemy_art.py`: a costume per enemy (torso, head, legs or skirt, props) and an attack style
that picks the wind-up and strike poses (overhead slam, lunge, cleave, throw, the Footman's bow). Each is painted
at its own size, k = body radius / 6 (bosses 75 px frames), so nothing is scaled up in game: the sheet meta carries
`frame`, `origin` and `radius`, and `EnemyBase` scales by `body_radius / radius`. [Cast sheet](art/biomes/enemy_cast.png).
Bosses (k >= 2, or `volume=True` in a spec) go through the **volume pass** (`volume_figure`): each part is painted on
its own layer, lit from the upper left from its blurred silhouette's slope (rim light, core shadow, cool dark edge),
casts a soft contact shadow on the parts behind it, and the head is drawn at `HEAD_SCALE` pinned at the chin; legs are
two units longer and the frame has `headroom` above unit 0 (frames can be taller than wide). Flat round heads on
boxes read as paper cut-outs at 75 px; this keeps the shapes but gives them weight.

Still open: per-biome ambient tint and particles (memos, moths, dust), the
per-biome chyron skins, moonbeams, and **per-face wall variants** (a variant decorates both faces of a block, so
a corner block can show a portrait twice).

## Season 2 content-run concepts (2026-12-08)

Story, level and enemy concepts for the second seasons of Velocorp and Gravemark and a third
show-runner (The Bureau of Spectacle): see [CONCEPTS.md](CONCEPTS.md). Concept boards are rendered
by `art/concept_season2_enemies.py` into `docs/art/season2/` (Loading Docks board + mockup, and every
new set's roster, idle and wind-up, on the parametric rig at 3x); the tile painters there lift into
`biome_art.py` when a biome is made for real.

## UI style (2026-12-06)
Two voices, two looks (mockups in the project's `menu-styles` folder):
- **System Terminal** for every menu (title, pause pages, inventory, shop, Lot booths, options): the System AI's
  console. VT323, cyan on near-black, amber headings, thin rules with corner brackets, scanlines. `ui/term.gd`,
  `ui/term_box.gd`.
- **Broadcast Moments** for the show-runners' beats (run summary, level-up and Casting Call cards, tips): a LIVE
  bug, CANCELLED / RENEWED chyron with a slanted white tag, stat tiles, sponsor cards, ticker. Bebas Neue +
  Chakra Petch. `ui/broadcast.gd`.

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

**Now (first slice): a Python pixel rig.** `art/make_slice.py` (Python 3 + Pillow) is the source of the
slice art. Body parts are hand-pixelled character grids; a small rig places them per pose (head bob, arm
swing, leg stride, lean, topple), then an auto-outline adds the 1 px dark coloured outline. Run it from the
repo root after editing a grid or pose, then re-import in Godot (`dev.gd -- setup`):

```
py art\make_slice.py                       # writes the game assets
py art\make_slice.py --preview <folder>    # also writes 4x/6x preview PNGs
```

It writes (do not hand-edit; they are regenerated):

| Output | What |
|---|---|
| `game/assets/sprites/contestant.png`, `unpaid_intern.png` | 32×32 frames; columns are frames, rows are animations; front-view rows then back-view rows |
| `game/assets/sprites/<enemy>.png` (`art/enemy_art.py`) | the later biomes' enemies, same layout at the enemy's own frame size (`frame`/`origin`/`radius` in its `SpriteMeta.SHEETS` entry) |
| `game/assets/sprites/sprite_meta.gd` | `SpriteMeta`: frame size, feet origin (16, 29), per-sheet animations (row, frames, fps, loop), the front hand per frame, tile regions |
| `game/assets/tiles/sewers.png` | the Sewers tiles in `ArenaTiles` source order: floor A/B/C, pit, wall (32×40), low wall (32×22) |
| `game/assets/tiles/cubicle_farm.png`, `hollowmere_manor.png`, `ossuary_set.png` | the later biomes' tiles (painters in `art/biome_art.py`), same order plus the inner-wall and cracked-wall tiles (sources 21-23; an empty region where a biome has none) |
| `game/assets/sprites/loot_boxes.png` | loot boxes (`art/biome_art.py`): one 48×48 column per tier, row 0 closed, row 1 open |
| `game/assets/sprites/props.png` | prop sprites (48×64 frames, feet anchor), listed with their flame tips in `SpriteMeta.PROPS` |
| `game/assets/shaders/palette_keys.gdshaderinc` | the palette-swap key colours |

In the game:

- **`ActorSprite`** (`entities/actor_sprite.gd`, a `Sprite2D`) plays a sheet: two drawn views ("front",
  "back"), both facing right, mirrored for left (`set_facing`). Clock-driven animations `play`/`advance`;
  state-timed ones (attack phases, death) use `show_progress`. `hand_anchor()` is where the weapon goes.
- **`actor_sprite.gdshader`** swaps the key ramps (skin, outfit, accent; a light/mid/dark ramp each) for
  per-actor colours, and does the status tint and white hit flash. The contestant's jacket is the player
  colour, the skin the species', the collar the class accent; one sheet covers every player and species.
- **Weapons** are still drawn in code, on a layer that follows the hand anchor and goes behind the body
  when facing away or raised overhead. Every weapon base has its own drawing (`PlayerCharacter.WEAPON_LOOKS`:
  longsword, katana, claw hammer, sledgehammer, tire iron, chair, mop staff, selfie stick, hobby bow,
  compound bow, crossbow). Swings ease through a pull-back, a fast sweep and an overshoot, with a smear
  that trails the weapon's head (`_swing_angle`, `_draw_smear`); backhand combo steps play the attack
  frames in reverse. At rest blades and clubs are carried low, staves upright; casts thrust the weapon,
  buffs raise it with a shout ring, finishers raise it overhead. Weapon sprites per family are the next step.
- **Enemies** opt in with `EnemyDefinition.sprite`; the rest stay code-drawn. Sprite enemies' corpses keep
  the last death frame.
- **Tiles**: `BiomeDefinition.tile_art` names a sheet in `SpriteMeta.TILESETS`; biomes without one keep
  the procedural placeholder colours.

**Later:** move to Aseprite sources in `art/src/` (one file per actor, a tag per animation, exported with
`aseprite -b --sheet ... --data ...`) when the actor count makes the Python rig slow to work with, and add
autotile terrains (wall corners, floor edges) per biome. Species-specific heads and silhouettes, the 2
extra (up/down) views and a master palette `.gpl` are open.

## First slice status (2026-12-17)

| Piece | State |
|---|---|
| Contestant (all players, all species) | ✅ idle 4, run 6, attack 4, cast 2, hurt 1, roll 4, death 4; front and back views; palette swap; weapon on hand anchor |
| Unpaid Intern (goblin) | ✅ idle 4, run 6, wind-up 2 (red flicker on the telegraph), attack 2, hurt 1, death 4; corpse uses the last death frame |
| Sewers tileset | ✅ flagstone, moss and crack, rusty grate, sludge pit, brick wall with mossy cap and slime drips, low wall |
| Chyron | ✅ broadcast lower third: red LIVE tab with a blinking dot, show-runner in the org accent, accent rule |
| Screenshots | [Sewers](art/slice/slice1_sewers.png), [co-op fight](art/slice/slice1_coop_fight.png) |
| Known compromises | Species height squashes the sprite vertically (uneven pixel rows on goblins and dwarves); mirroring flips asymmetric details (the intern's mug); weapons are still code-drawn |

## Title key art (2026-12-08)

Four mockups were made from the shipped sprites and tiles at the native 640×360 (Prime Time, System Boot, The Long
Way Up, Management; files in the project's `title-key-art` folder). Matt picked **Prime Time**:

![Title screen](art/title_key_art.png)

| Piece | Where |
|---|---|
| The set: Sewers floor and walls from the shipped tiles, lit by one work lamp with Bayer-dithered light bands; the left third is dark for the logo and menu | `art/title_art.py` → `game/assets/title/backdrop.png` |
| The hero: the contestant's attack frame 0 with a plain sword, 1 px coloured outline, baked at 3× | `hero.png` |
| The logo: Bebas Neue drawn without anti-aliasing, a five-step gold-to-rust ramp, a two-step coloured outline and a hard drop shadow | `logo.png` |
| Placement: hero feet, lamp, and each intern's sheet, feet, facing, animation and baked light level | `title_art_meta.gd` (`TitleArtMeta`) |
| In game: interns play their own sheets (wind-ups, idles) at 2× with their light level as a modulate; the lamp cone flickers every few seconds; dust drifts through the beam | `ui/title_backdrop.gd` (`TitleBackdrop`), added first by `TitleScreen` |

Run `py art\title_art.py` after changing the contestant, intern sheets or Sewers tiles (make_slice.py also runs it
last), then `dev.gd -- setup`. Keep the hero and interns clear of the info panel (bottom right, y ≥ 222) and the
menu column (x < 260). The show itself stays out of the picture (no ON AIR sign, no cameras), per the story guide.
