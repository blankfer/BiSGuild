"""A painted picture -> the BiS tab's banner strip, Media/Banners/<name>.blp (512 x 64, DXT1, about 22 KB).

  python dev/bannerstrip.py <picture.png> <name> [--top 0.22]     the strip is the full width, 1/8 as tall, from --top

Pictures come from BiS Shell's dev/imagegen.py (classic WoW, Ghibli style; each batch costs money, Arn says yes first).
249 = Onyxia's Lair, cut from the boss app's painting (21 Dec 2026). hyjal / barrow / hall = one sheet of three bands,
BiSShell/dev/art/gen/guild-banners-sheet.png (22 Dec 2026), --top 0.093 / 0.462 / 0.771."""
import argparse
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), "BiSShell", "dev"))
import blp  # noqa: E402

ap = argparse.ArgumentParser()
ap.add_argument("picture")
ap.add_argument("name")
ap.add_argument("--top", type=float, default=0.22)
a = ap.parse_args()
im = Image.open(a.picture).convert("RGB")
h = round(im.width / 8)
y = min(int(im.height * a.top), im.height - h)
out = os.path.join(ROOT, "Media", "Banners", a.name + ".blp")
os.makedirs(os.path.dirname(out), exist_ok=True)
blp.write(im.crop((0, y, im.width, y + h)).resize((512, 64), Image.LANCZOS), out)
print(out, os.path.getsize(out))
