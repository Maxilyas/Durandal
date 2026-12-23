#!/usr/bin/env python3
"""Makes the logo, the images of the description and the gallery again.

Usage: python3 publication/source/build.py      (needs Pillow, and Node with Playwright)

captures/   parts of the game's screen at their real size, framed so that no
            player's name shows. Another capture of the same shape can take
            the place of one of them.
logo.html   the logo                -> ../logo.png
desc.html   images 840 px wide      -> ../images/
page.html   gallery, 1920 x 1080    -> ../gallery/
The animation (../images/combat.gif) comes from a video and is not made here.
"""
import os
import subprocess
import tempfile

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.dirname(HERE)
DESC = {"top": "top", "alerts": "alerts", "look": "look", "bless": "blessings", "builds": "builds"}
GALLERY = {"hero": "01-durandal-hud", "alerts": "02-alerts", "bless": "03-blessings", "click": "04-click-your-hud", "look": "05-size-and-colours"}
SHOOT = """
const {chromium} = require('playwright');
const [page, width, height, out, ...ids] = process.argv.slice(1);
(async () => {
  const browser = await chromium.launch();
  const p = await browser.newPage({viewport: {width: +width, height: +height}});
  await p.goto('file://' + page);
  await p.evaluate(() => document.fonts.ready);
  for (const id of ids) await p.locator('#' + id).screenshot({path: `${out}/${id}.png`});
  await browser.close();
})();
"""


def shoot(name, size, folder, ids):
    subprocess.run(["node", "-e", SHOOT, os.path.join(HERE, name), str(size[0]), str(size[1]), folder, *ids], check=True)


def save(image, path, width):
    image = image.convert("RGB")
    if image.width != width:
        image = image.resize((width, round(image.height * width / image.width)), Image.LANCZOS)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, quality=90, optimize=True)
    print(os.path.relpath(path, OUT), image.size)


with tempfile.TemporaryDirectory() as work:
    shoot("logo.html", (1024, 1024), work, ["logo"])
    save(Image.open(os.path.join(work, "logo.png")), os.path.join(OUT, "logo.png"), 512)
    shoot("desc.html", (1600, 2600), work, list(DESC))
    for key, name in DESC.items():
        save(Image.open(os.path.join(work, key + ".png")), os.path.join(OUT, "images", name + ".jpg"), 840)
    save(Image.open(os.path.join(HERE, "captures", "win.png")), os.path.join(OUT, "images", "click.jpg"), 840)
    shoot("page.html", (1920, 1080), work, list(GALLERY))
    for key, name in GALLERY.items():
        save(Image.open(os.path.join(work, key + ".png")), os.path.join(OUT, "gallery", name + ".jpg"), 1920)
