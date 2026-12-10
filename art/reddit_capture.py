"""Stills and short clips of the game for a playtest-recruiting post (docs/art/20261210_redditpost).

Runs the windowed game once per shot (automated runs never touch the player's saves) and encodes
burst captures to MP4 (H.264) and a small GIF with ffmpeg. Run from the repo root:

    py art\\reddit_capture.py            # everything
    py art\\reddit_capture.py title lot  # only shots whose names contain these words
"""
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(ROOT, "game")
OUT = os.path.join(ROOT, "docs", "art", "20261210_redditpost")
GODOT = os.path.join(os.environ["LOCALAPPDATA"], "Programs", "Godot", "Godot_v4.7.2-stable_win64_console.exe")
FFMPEG = shutil.which("ffmpeg")
STILL_SIZE = (1920, 1080)

# name -> (game args, frames before the shot)
STILLS = {
    "01_title": (["--title"], 90),
    "02_casting_call": (["--seed=7", "--depth=1"], 200),
    "03_sewers_fight": (["--bot", "--seed=42", "--class=fighter"], 900),
    "04_hollowmere_dark": (["--bot", "--seed=13", "--org=gravemark", "--class=hunter", "--depth=2"], 700),
    "05_story_dialogue": (["--seed=13", "--org=gravemark", "--class=hunter", "--dialogue"], 200),
    "06_level_up": (["--seed=7", "--class=pyromancer", "--open=level_up"], 120),
    "07_inventory": (["--seed=7", "--class=fighter", "--items=12", "--open=inventory"], 120),
    "08_green_room_shop": (["--seed=7", "--class=hunter", "--open=shop_gear"], 120),
    "09_skill_tree": (["--seed=7", "--class=pyromancer", "--ranks=2", "--open=guide_tree"], 120),
    "10_finisher": (["--seed=7", "--class=fighter", "--open=finisher", "--finisher=flambe"], 80),
    "11_the_lot": (["--lot", "--demo-profile"], 120),
    "12_tavern": (["--lot", "--demo-profile", "--open=tavern_room"], 120),
    "13_victory": (["--seed=7", "--class=hunter", "--open=summary_win"], 120),
    "14_coop_four": (["--bot", "--seed=7", "--players=4"], 900),
}

# name -> (game args, frames before the first shot, shots, frame step). 60 game fps; shots every
# `step` frames play back at 60/step fps.
CLIPS = {
    "clip_sewers_pyromancer": (["--bot", "--seed=42", "--class=pyromancer", "--ranks=2"], 600, 300, 2),
    "clip_hollowmere": (["--bot", "--seed=13", "--org=gravemark", "--class=hunter", "--depth=2"], 500, 300, 2),
    "clip_coop_four": (["--bot", "--seed=7", "--players=4"], 600, 300, 2),
    "clip_finisher": (["--seed=7", "--class=fighter", "--open=finisher", "--finisher=slam"], 31, 110, 1),
}


def godot(args: list[str], shot: str, frames: int, burst: int = 1, step: int = 2) -> None:
    cmd = [GODOT, "--fixed-fps", "60", "--path", GAME, "--", *args, f"--screenshot={shot}",
           f"--screenshot-frames={frames}"]
    if burst > 1:
        cmd += [f"--screenshot-burst={burst}", f"--screenshot-step={step}"]
    subprocess.run(cmd, cwd=GAME, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=900)


def still(name: str, args: list[str], frames: int) -> None:
    tmp = os.path.join(tempfile.gettempdir(), f"rp_{name}.png")
    godot(args, tmp, frames)
    if not os.path.exists(tmp):
        print(f"  {name}: no screenshot")
        return
    # Nearest-neighbour keeps the pixel art crisp.
    Image.open(tmp).convert("RGB").resize(STILL_SIZE, Image.NEAREST).save(os.path.join(OUT, f"{name}.png"))
    os.remove(tmp)
    print(f"  {name}.png")


def clip(name: str, args: list[str], frames: int, shots: int, step: int) -> None:
    work = tempfile.mkdtemp(prefix="rp_")
    godot(args, os.path.join(work, "f.png"), frames, shots, step)
    pngs = sorted(f for f in os.listdir(work) if f.endswith(".png"))
    if len(pngs) < 2:
        print(f"  {name}: only {len(pngs)} frames")
        shutil.rmtree(work)
        return
    for i, f in enumerate(pngs):
        os.replace(os.path.join(work, f), os.path.join(work, f"s_{i:04d}.png"))
    fps = 60 // step
    src = ["-y", "-loglevel", "error", "-framerate", str(fps), "-i", os.path.join(work, "s_%04d.png")]
    subprocess.run([FFMPEG, *src, "-vf", "scale=1920:1080:flags=neighbor", "-c:v", "libx264", "-pix_fmt", "yuv420p",
                    "-crf", "18", "-movflags", "+faststart", os.path.join(OUT, f"{name}.mp4")], check=True)
    subprocess.run([FFMPEG, *src, "-vf", "fps=20,scale=640:360:flags=neighbor,split[a][b];[a]palettegen=max_colors=128[p];"
                    "[b][p]paletteuse=dither=none", os.path.join(OUT, f"{name}.gif")], check=True)
    shutil.rmtree(work)
    print(f"  {name}.mp4 / .gif ({len(pngs)} frames)")


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    pick = lambda n: not only or any(w in n for w in only)
    for name, (args, frames) in STILLS.items():
        if pick(name):
            still(name, args, frames)
    for name, (args, frames, shots, step) in CLIPS.items():
        if pick(name):
            clip(name, args, frames, shots, step)


if __name__ == "__main__":
    main()
