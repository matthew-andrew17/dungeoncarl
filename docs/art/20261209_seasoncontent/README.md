# Season content: concept visuals (2026-12-09)

Concept art for every show-runner season in [CONCEPTS.md](../../CONCEPTS.md) and for the *Last Call*
campaign in [CAMPAIGN.md](../../CAMPAIGN.md). It's painted on the game's own palette, tile geometry and enemy rig, but none of it is final art.

Start with [overview.png](overview.png).

| File | What |
|---|---|
| `overview.png` | Every show, season and campaign act, with a thumbnail of each set it uses |
| `story_velocorp_s1.png`, `story_velocorp_s2.png` | Velocorp *Hostile Takeover* and *Asset Recovery*: cast, one panel per floor (objective, prop, beat), finale |
| `story_gravemark_s1.png`, `story_gravemark_s2.png` | Gravemark *The Hollowmere Inheritance* and *The Reading of the Will* |
| `story_bureau_s1.png` | The Bureau of Spectacle *The Annual Inspection* |
| `story_campaign_last_call.png` | The campaign: Prologue and Acts 1-4, cast (Vask, Ashby, Mabel Thresh, Calloway), the player-chosen ending |
| `enemies_velocorp.png`, `enemies_gravemark.png`, `enemies_bureau.png` | Rosters per show: Season 1 from the in-game sheets, new seasons on the concept rig (idle + wind-up) |
| `enemies_campaign.png` | The outdoor sets' enemies: Wychwood, Lowfield, Ashgate streets |
| `sets_overview.png` | The six new roguelike sets (two per show) |
| `outdoor_sets.png` | The open outdoor sets: The Grounds (Gravemark S2), Wychwood, Lowfield, Ashgate streets |
| `sets/<set>_mockup.png` | A full in-game mockup (HUD, System AI box, chyron) of each of the 13 sets |
| `<show>_poster.png`, `<show>_arcs.png` | One poster per show with every season, and a season-arc strip with a tile per floor |

**Outdoor means open.** The Grounds, Wychwood, Lowfield and Ashgate are drawn as ground that runs past the
screen edge. Tree lines, water and buildings bound them, and trees, stones and stalls give cover. They are not
walled rooms with grass on the floor. (A hedge maze is enclosed even outdoors, which is why the Grounds replaced
Gravemark S2's Hedge Maze.) They need the `wilds` layout described in CAMPAIGN.md §4.

## Regenerate
From the repo root (Python 3 with Pillow):
```
py art\season_content_visuals.py      # everything in this folder (~2 min)
py art\outdoor_sets.py [set ...]      # quick preview of the outdoor mockups into %TEMP%\scv
```
Sources: `art/season_content_visuals.py` (storyboards, rosters, boards, overview, campaign portraits),
`art/season_sets.py` (the six new indoor sets), `art/outdoor_sets.py` (outdoor sets and campaign enemies),
`art/concept_biomes.py` (shared renderer, Season 1 sets), `art/concept_season2_enemies.py` (season 2 rig)
and `art/season_content_boards.py` (posters and arcs).
