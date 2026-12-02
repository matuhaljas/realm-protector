"""Chest, closed and open. Canvas 22x20 for both, so they swap in place.
Design: metal supply locker (picked from 3 candidates: wooden chest, metal locker, rusty scrap chest).
Closed: red lock light. Open: cyan light, glowing lid strip, gold inside.
Run:  python3 tools/art/chest.py [out_dir]   (default: a scratch folder; copy to assets/sprites when it looks right)
See tools/art/PIXEL_ART.md for the rules."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *

W, HH = 22, 20
GROUND = HH - 1
BODY_TOP = 11  # body rows 11..19, closed lid rows 6..10


def coins_inside(c, x0, x1, y):
    """Gold heap showing in the open chest, lit from the top-left."""
    c.blob((x0 + x1) / 2, y + 1, (x1 - x0) / 2, 2.2, [GD, GD, YE, YE2], jitter=.35)


def interior(c, x0, x1):
    """Dark inside of the open chest, seen over the front edge."""
    c.rect(x0, BODY_TOP - 1, x1, BODY_TOP, DI[0])


# ---- metal supply locker (sci-fi) ---------------------------------------------------------
def metal_body(c):
    c.box(1, BODY_TOP, 20, GROUND, ST[2], ST[3], ST[1])
    c.hazard(2, GROUND - 2, 19, GROUND - 1, YE, ST[0])
    c.rect(1, GROUND, 20, GROUND, ST[1])
    for p in ((2, BODY_TOP + 1), (19, BODY_TOP + 1)):
        c.put(*p, ST[4])  # rivets
    c.box(8, BODY_TOP + 1, 13, BODY_TOP + 4, ST[1], ST[2], ST[0])  # lock panel


def metal_closed():
    c = Canvas(W, HH, seed=42)
    metal_body(c)
    c.box(1, 7, 20, BODY_TOP - 1, ST[3], ST[4], ST[2])
    c.rect(3, 6, 18, 6, ST[3])
    c.rect(10, BODY_TOP + 2, 11, BODY_TOP + 3, RED)  # locked: red light
    return c


def metal_open():
    c = Canvas(W, HH, seed=42)
    c.box(2, 2, 19, 8, ST[1], ST[2], ST[0])
    c.rect(4, 4, 17, 4, CY[1])  # glow strip inside the lid
    interior(c, 2, 19)
    c.rect(3, BODY_TOP - 1, 18, BODY_TOP - 1, CY[0])  # cyan light from inside
    coins_inside(c, 4, 17, BODY_TOP - 2)
    metal_body(c)
    c.rect(10, BODY_TOP + 2, 11, BODY_TOP + 3, CY[2])  # open: cyan light
    return c


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/chest"
    check(metal_closed().save(os.path.join(out, "chest_closed.png")))
    check(metal_open().save(os.path.join(out, "chest_open.png")))
