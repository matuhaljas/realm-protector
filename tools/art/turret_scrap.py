"""Scrappy turret (turret lvl 1, before turret.png), canvas 26x44, gun faces right (turret.gd flips
it on the left side). Design: wooden scaffold (picked from 3 candidates: oil drums, wooden scaffold, tyre stack).
Also draws lock.png, the padlock shown on
upgrades that the town center level still locks.
Run:  python3 tools/art/turret_scrap.py [out_dir]   (default: a scratch folder)
See tools/art/PIXEL_ART.md for the rules."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *

W, HH = 26, 44
GROUND = HH - 1


def barrel(c, x0, y, x1):
    """Pipe gun barrel pointing right, 2 px thick, dark muzzle."""
    c.rect(x0, y, x1, y, ST[3])
    c.rect(x0, y + 1, x1, y + 1, ST[1])
    c.put(x1, y, ST[0]); c.put(x1, y + 1, ST[0])


def scrap_head(c, x0, y0, x1, y1):
    """Gun housing welded from scrap: slate box, rust patch, cyan sight slit, rivets."""
    c.box(x0, y0, x1, y1, ST[2], ST[3], ST[1])
    c.rect(x0 + 1, y1 - 3, x0 + 4, y1 - 1, RU[2])
    c.speckle(x0 + 1, y1 - 3, x0 + 4, y1 - 1, RU[1], .3)
    c.rect(x1 - 6, y0 + 3, x1 - 2, y0 + 3, CY[1])
    for p in ((x0 + 1, y0 + 1), (x1 - 1, y0 + 1)):
        c.put(*p, ST[4])


def antenna(c, x, y_top, y_base):
    c.rect(x, y_top + 1, x, y_base, CON[2])
    c.put(x, y_top, RED)


def plank(c, x0, y0, x1, y1):
    """A 2 px wide wooden beam between two points, light edge on top."""
    c.line(x0, y0, x1, y1, WOOD[2])
    c.line(x0 + 1, y0, x1 + 1, y1, WOOD[0])


def scaffold():
    """Wooden A-frame scaffold with a platform and a scrap cannon on top."""
    c = Canvas(W, HH, seed=52)
    plank(c, 3, GROUND, 10, 24)
    plank(c, 20, GROUND, 13, 24)
    c.box(5, 33, 19, 34, WOOD[1], WOOD[2], WOOD[0])  # cross plank
    c.put(6, 33, ST[3]); c.put(18, 33, ST[3])
    c.box(3, 22, 22, 24, WOOD[1], WOOD[2], WOOD[0])  # platform
    scrap_head(c, 6, 13, 16, 21)
    barrel(c, 17, 15, 25)
    c.rect(7, 12, 13, 12, ST[1])  # bent top plate
    antenna(c, 14, 7, 11)
    c.rect(2, GROUND, 23, GROUND, DI[1])
    return c


def lock():
    """Small padlock: steel shackle, gold body, dark keyhole."""
    c = Canvas(7, 8, seed=1)
    for x, y in ((2, 0), (3, 0), (4, 0), (1, 1), (5, 1), (1, 2), (5, 2)):
        c.put(x, y, ST[4] if x < 4 else ST[3])
    c.box(0, 3, 6, 7, YE, YE2, GD)
    c.put(3, 4, O); c.put(3, 5, O)
    return c


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/turret_scrap"
    check(scaffold().save(os.path.join(out, "turret_scrap.png")))
    check(lock().save(os.path.join(out, "lock.png")))
