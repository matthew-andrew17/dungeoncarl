# Finisher animations (2026-12-10)

In-game captures of every finisher style at the top sponsorship tier, as of the pixel-art finisher pass.
Each style has a looping GIF (20 fps, cropped around the contestant) and an 8-frame strip; overview.png
shows six moments of each, one style per row.

| Style | Sponsor | Files |
|---|---|---|
| flambe | Chef Grimtooth, *Flambe Service* | [gif](flambe.gif), [strip](flambe_strip.png) |
| viral | The Algorithm, *Going Viral* | [gif](viral.gif), [strip](viral_strip.png) |
| slam | not signed yet | [gif](slam.gif), [strip](slam_strip.png) |
| arrow_rain | not signed yet | [gif](arrow_rain.gif), [strip](arrow_rain_strip.png) |
| fireworks | not signed yet | [gif](fireworks.gif), [strip](fireworks_strip.png) |
| confetti | not signed yet | [gif](confetti.gif), [strip](confetti_strip.png) |

The four unsigned styles are in `Finisher.KINDS` and wait for a sponsor; they air here under a plain name
with no billing. Floor 1 of seed 7 with no enemies in reach, so marks and volleys land on the ring.

Recapture (from `game/`, windowed):

```
godot --path . --fixed-fps 60 -- --seed=7 --players=0 --god --class=fighter --open=finisher --finisher=slam --screenshot=out/slam.png --screenshot-frames=200 --open-lead=4 --screenshot-burst=60 --screenshot-step=3
```
