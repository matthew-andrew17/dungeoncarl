# Reddit playtest post (2026-12-10)

Stills and clips for a post asking for playtesters, plus a draft of the post. All captured from the
current build by `art/reddit_capture.py` (run from the repo root; `py art\reddit_capture.py clip_` redoes
only the clips). Stills are 1920x1080 nearest-neighbour upscales of the 640x360 pixel-art viewport.

## Assets

| File | What it shows | Use |
|---|---|---|
| `clip_sewers_pyromancer.mp4` / `.gif` | Pyromancer bot in the Sewers: fire bolts, a level-up, a burning Pipe Rat (10 s) | **Lead video** |
| `clip_finisher.mp4` / `.gif` | A sponsored finisher (Slam): the leap, the stage light, the shockwave (2 s, 60 fps) | Second clip / comment |
| `clip_hollowmere.mp4` / `.gif` | Gravemark's Hollowmere Manor: darkness, candle light, a stealth ambush (10 s) | Gallery |
| `clip_coop_four.mp4` / `.gif` | Four bot players on one screen (local co-op groundwork) (10 s) | Roadmap / co-op subs |
| `01_title.png` | Title key art and logo | Gallery cover |
| `02_casting_call.png` | Casting Call: pick a class at the start of a season | Gallery |
| `03_sewers_fight.png` | A Sewers floor with a show quest | Gallery |
| `04_hollowmere_dark.png` | Hollowmere Manor in the dark, a hunting Rehired Intern | Gallery |
| `05_story_dialogue.png` | Story beat: the Gravemark show-runner opening Episode 1 | Gallery |
| `06_level_up.png` | Level-up cards (skills, ranks, perks) | Gallery |
| `07_inventory.png` | Paper-doll inventory with affixed loot | Gallery |
| `08_green_room_shop.png` | Green Room Concierge (gear tab) | Gallery |
| `09_skill_tree.png` | Field Guide skill tree | Gallery |
| `10_finisher.png` | Chef Grimtooth's Flambé finisher (the skillet) | Gallery |
| `11_the_lot.png` | The Lot: the hub on the space deck | Gallery |
| `12_tavern.png` | The Tavern, where retired contestants wait for work | Gallery |
| `13_victory.png` | "Renewed": the season-finale screen and retirement paperwork | Gallery |
| `14_coop_four.png` | Four players, four HUD panels | Gallery |

The large MP4/GIF clips are git-ignored (only the finisher GIF is committed); rerun the script to get
them back. Reddit takes the MP4s directly. Use the GIFs where video doesn't embed (Discord, forums).

**Suggested gallery order:** `clip_sewers_pyromancer.mp4` alone as a video post, then a gallery comment
or second post with 01, 05, 10, 11, 12, 06, 04, 13.

## Before posting

- **Don't put "Dungeon Crawler Carl" in the title, tags or images.** It's someone else's IP. Saying it
  inspired the tone in the body is fine; claiming any connection isn't.
- **Pick a signup route** and replace `[SIGNUP LINK]`: a Google Form or a Discord server works. Ask for
  OS and hardware, gamepad or keyboard, and the genres they play.
- **Check each subreddit's self-promotion rules first.** Good fits: r/playmygame, r/roguelites,
  r/IndieGaming (video), r/SteamDeck (the Deck angle), r/godot (the dev angle; use the variant
  below), r/IndieDev. Fan subs like r/DungeonCrawlerCarl usually forbid promotion: ask the mods.
- **The repo is public** at https://github.com/matthew-andrew17/dungeoncrawler (renamed from
  `dungeoncarl`; the history was scanned for secrets on 2026-12-10). Only you can push; outsiders fork
  and open pull requests, and CI runs on those with a read-only token. Decide whether you're happy for
  the art in `game/assets` to be GPL too (everything in the repo is covered by `LICENSE`; DCSS uses CC0 tiles, so a separate,
  more permissive art license is an option).
- **Lead with free and open source.** It's the main difference from the usual "wishlist my game" post,
  and it opens up r/opensourcegames and r/linux_gaming. Expect a Linux question; Godot exports
  to Linux easily.
- **Be ready for "is there audio?"**: there isn't yet (see the post).

---

## Post draft (r/roguelites, r/playmygame, r/IndieGaming)

**Title:** I'm making a free, open-source (GPL) isometric pixel-art action roguelite where you're a
contestant on a satirical dungeon game show. Looking for playtesters

**Body:**

You've been picked for a dungeon game show. The networks have opinions, the sponsors want a finisher,
and the System AI running the dungeon thinks you're an idiot and will tell you so.

It's an isometric pixel-art hack-and-slash roguelite: think Heroes of Hammerwatch or Diablo combat
with Hades-style runs, set on a satirical TV show. If you like the tone of Dungeon Crawler Carl or
Stone Soup's lore, you're who I'm making this for. It's meant to be fun and accessible, not easy and
not punishing: enemies fight in lots of different ways, and the game gives you the tools and safety
nets to learn them.

**It's free and open source, and it always will be.** The code is GPL-3.0 and lives on GitHub:
https://github.com/matthew-andrew17/dungeoncrawler. This isn't a commercial project: no price, no Steam page, no wishlist ask. The goal is
to make a cool game that's fun to play, built with and for the community, the way Dungeon Crawl Stone
Soup has been for years. If you want to suggest a class, write a cursed item description, draw a
monster or send a pull request, you're welcome.

**What's playable now** (Windows, plays well on the Steam Deck, full gamepad support):

- **Two shows, each with its own rules and story.** *Velocorp* runs a fast office-satire action
  season through the Sewers and the Cubicle Farm. *Gravemark* runs a gothic horror season in a dark
  manor and an ossuary, where light, stealth and ambushes matter. Each show is a story season with
  episodes, a cast and a finale. Seasons you've won can come back as harder, better-paid reruns.
- **Builds:** 3 species, 3 classes (Fighter, Pyromancer, Hunter), 27 skills with ranks and breakpoints,
  level-up cards, and Diablo-style loot with affixes. Class-specific gear drops more often for your class.
- **The show itself:** a hype meter fills as you fight well and pays out in sponsored **finishers**.
  The Chef's flambé uses a real skillet. There are loot boxes, a shop in the Green Room, quests
  from the show-runner, and a strike clock.
- **Meta progression:** survive a season and your contestant retires. They become an NPC on **The
  Lot**, the hub, where you can hire them to staff the Merch Store, Craft Services or the Tavern. The
  Tavern's barman serves one power-up dish per season, paid for with Residuals.
- **Drop-in local co-op groundwork:** up to 4 players on one screen already works with bots. Proper
  co-op rules (reviving downed players, enemy scaling) are the next milestone.

**What's coming** (rough order):

1. **Local co-op done properly:** reviving downed players, scaling enemies to the party, loot for each player.
2. **Audio.** There is no in-game sound yet. That's the honest big gap.
3. **Season 2 of each show, and a third show-runner.** *Asset Recovery*: repossess Velocorp's
   furniture from its own Facilities department. *The Reading of the Will*: a ghost, her relatives and a
   cursed gravy boat. The Bureau of Spectacle's *The Annual Inspection*: find a missing safety inspector.
4. **Open outdoor sets:** not everything happens underground or indoors. Woods, fields, an estate at
   night and city streets, with ground that runs past the screen and buildings whose roofs fade as you
   walk in. They'll appear as floors in the regular seasons, not just the campaign.
5. **More classes with earned subclasses:** Mage, Bard, Rogue and Monk bases, each with three promotions.
6. **A campaign, *Last Call*:** a persistent character, death that sends you back for your own corpse
   (Diablo 2 style) and big hand-built levels. The System AI
   has decided to burn the whole dungeon down before it swallows a city, and it wants your help. How it
   ends is your choice.
7. Online co-op, eventually.

**What I'm looking for:** a handful of people to play a run or two (30-60 min) and tell me what's
confusing, boring or too hard. A Steam Deck or a gamepad is a bonus, not a requirement. Longer
term, I'd love contributors: ideas, writing, art and code all count.

**Sign up:** [SIGNUP LINK]

Happy to answer anything in the comments: design, the satire, the tech (it's Godot 4).

---

## Variant intro for r/godot / r/IndieDev

Swap the first two paragraphs for this, and keep the "What's playable" and "What's coming" sections:

> I've been building an isometric pixel-art action roguelite in Godot 4 (statically typed GDScript,
> no plugins). A few things that might interest other Godot devs: the walls are smoothed outlines cut
> from a grid that stays the truth for pathing, fog and the minimap. Every floor is seeded and
> deterministic, so bot smoke runs replay frame-exactly in CI. The finishers and flame effects are
> pixel-snapped particles drawn in code. The game is a contestant fighting through a satirical dungeon
> game show. It's free and GPL-3.0, a community project in the spirit of DCSS rather than a commercial
> one, so all of the above is there to read and borrow: https://github.com/matthew-andrew17/dungeoncrawler. I'm now looking for
> playtesters, and contributors are welcome.

## Short version (comment or Discord)

> Free, open-source (GPL) isometric pixel-art hack-and-slash roguelite on a satirical dungeon game
> show: a community project like DCSS, not a commercial one. Two shows with story
> seasons, sponsored finishers, loot with affixes, and winners who retire as NPCs that staff your hub.
> Windows and Steam Deck, gamepad-first. No audio yet. Source: https://github.com/matthew-andrew17/dungeoncrawler. Looking for
> playtesters: [SIGNUP LINK]
