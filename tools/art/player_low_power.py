"""Player without the lifegem: crown gem gone, hover platform in low power (bright orange and the
cyan nose light dimmed). Derived from the normal player sprites by colour mapping, so nothing
else changes. Also draws lifegem.png, the gem that drops.
Run:  python3 tools/art/player_low_power.py [out_dir]   (default: a scratch folder)
See tools/art/PIXEL_ART.md for the rules."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *
from PIL import Image

FRAMES = {"player_0": "player_low_0", "player_1": "player_low_1",
          "player_lean_0": "player_lean_low_0", "player_lean_1": "player_lean_low_1"}
PLATFORM_Y = 22  # rows from here down are the platform and the thruster flame

GEM_PX = RED                          # the one gem pixel in the crown
CROWN = YE
UPPER = {GEM_PX: CROWN}               # crown: the gem becomes plain gold
LOWER = {                             # platform + flame: low power
    OR: RU[1],                        # orange light strip / flame
    OR2: RU[1],
    YE: RU[2],                        # flame core
    YE2: RU[2],
    CY[2]: ST[3],                     # cyan nose light off
    CY[3]: ST[2],
}


def low_power(src):
    im = Image.open(src).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        table = LOWER if y >= PLATFORM_Y else UPPER
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and (r, g, b) in table:
                px[x, y] = table[(r, g, b)] + (a,)
    return im


def lifegem():
    """Small red crystal, lit from the top-left."""
    c = Canvas(5, 6, seed=7)
    rows = [".hhr.", "hrrrm", "rrrmm", "rrmmd", ".mmd.", "..d.."]
    col = {"h": GEM[3], "r": GEM[2], "m": GEM[1], "d": GEM[0]}
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                c.put(x, y, col[ch])
    return c


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/player_low_power"
    os.makedirs(out, exist_ok=True)
    for src, dst in FRAMES.items():
        p = os.path.join(out, dst + ".png")
        low_power(os.path.join(SPRITES, src + ".png")).save(p)
        check(p)
    check(lifegem().save(os.path.join(out, "lifegem.png")))
