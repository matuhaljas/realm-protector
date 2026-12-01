"""Scrappy wooden wall (cheapest wall: 1 coin, 5 HP). Canvas 34x40, the same as wall_lvl1.png.
Design: narrow scrap barricade (picked from 3 candidates: log palisade, scrap barricade, crate pile).
Run:  python3 tools/art/wall_wood.py [out_dir]   (default: a scratch folder; copy to assets/sprites when it looks right)
See tools/art/PIXEL_ART.md for the rules."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *

W, HH = 34, 40
GROUND = HH - 1


def dirt_base(c, x0=1, x1=32):
    """Low dirt heap the wall stands in; uses the bottom row."""
    c.blob((x0 + x1) / 2, GROUND + 1, (x1 - x0) / 2 + 1, 3, DI)


def plank_h(c, x0, y0, x1, h=4):
    """Horizontal plank, lit from the top-left, with a few grain pixels."""
    c.box(x0, y0, x1, y0 + h - 1, WOOD[1], WOOD[2], WOOD[0])
    c.speckle(x0 + 1, y0 + 1, x1 - 1, y0 + h - 2, DI[1], .08, only=WOOD[1])


def nail(c, x, y):
    c.put(x, y, ST[3])


def scrap_barricade():
    """Uneven nailed planks on two posts, an X brace and a rusty metal patch.
    Narrow: about 20 px wide, centred on the 34 px canvas."""
    c = Canvas(W, HH, seed=22)
    c.cylinder(9, 12, 11, GROUND, WOOD)
    c.cylinder(22, 14, 24, GROUND, WOOD)
    planks = [(8, 14, 25), (8, 19, 18), (7, 24, 26), (8, 29, 25), (8, 34, 26)]
    for x0, y, x1 in planks:
        plank_h(c, x0, y, x1)
        nail(c, 10, y + 1); nail(c, 23, y + 1)
    # the short plank is broken: jagged end
    for y, x in ((19, 19), (20, 20), (21, 19), (22, 21)):
        c.put(x, y, WOOD[2])
    # X brace between the posts
    c.line(12, 15, 21, 36, WOOD[2])
    c.line(12, 16, 21, 37, WOOD[0])
    c.line(21, 15, 12, 36, WOOD[2])
    c.line(21, 16, 12, 37, WOOD[0])
    # rusty metal sheet nailed over a hole
    c.box(17, 22, 23, 29, RU[2], RU[3], RU[0])
    c.speckle(18, 23, 22, 28, RU[1], .25)
    for p in ((18, 23), (22, 23), (18, 28), (22, 28)):
        c.put(*p, ST[3])
    dirt_base(c, 6, 27)
    return c


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/wall_wood"
    check(scrap_barricade().save(os.path.join(out, "wall_wood.png")))
