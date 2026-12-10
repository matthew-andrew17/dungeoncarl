# Finisher animations (2026-12-10)

In-game captures of every finisher style at the top sponsorship tier, as of the pixel-art finisher pass,
recaptured after each style got its own prop (the skillet, The Algorithm's camera, a falling stage light, an
archery butt, a pyro rack and a confetti cannon).
Each style has a looping GIF (20 fps, cropped around the contestant) and an 8-frame strip; overview.png
shows six moments of each, one style per row.

| Style | Sponsor | Prop | Files |
|---|---|---|---|
| flambe | Chef Grimtooth, *Flambe Service* | a cast-iron skillet (copper at tier 3) | [gif](flambe.gif), [strip](flambe_strip.png) |
| viral | The Algorithm, *Going Viral* | a broadcast camera on a cable, tally light on | [gif](viral.gif), [strip](viral_strip.png) |
| slam | not signed yet | a stage light, shaken loose by the landing | [gif](slam.gif), [strip](slam_strip.png) |
| arrow_rain | not signed yet | a straw archery butt that takes strays | [gif](arrow_rain.gif), [strip](arrow_rain_strip.png) |
| fireworks | not signed yet | a pyro rack of mortar tubes | [gif](fireworks.gif), [strip](fireworks_strip.png) |
| confetti | not signed yet | a brass confetti cannon on a rope | [gif](confetti.gif), [strip](confetti_strip.png) |

The four unsigned styles are in `Finisher.KINDS` and wait for a sponsor; they air here under a plain name
with no billing. Floor 1 of seed 7 with no enemies in reach, so marks and volleys land on the ring.

Recapture (from `game/`, windowed):

```
godot --path . --fixed-fps 60 -- --seed=7 --players=0 --god --class=fighter --open=finisher --finisher=slam --screenshot=out/slam.png --screenshot-frames=200 --open-lead=4 --screenshot-burst=60 --screenshot-step=3
```
