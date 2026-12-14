"""Ringed gas giant hanging in the sky (planet.png, 44x26). day_night.gd puts it on the sky layer.
Muted purple body with cyan bands; a tilted ring whose back half goes behind the planet.
Run:  python3 tools/art/planet.py [out_dir]   (default: a scratch folder)
See tools/art/PIXEL_ART.md for the rules."""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *

W, HH = 44, 26
CX, CY_ = 22, 13
R = 9
TILT = -0.32  # ring slope (radians), rising to the right


def ring(c, front):
    """Ring as an ellipse outline (rx 20, ry 4), rotated by TILT. front=True: only the near half."""
    for i in range(360):
        a = math.radians(i)
        x, y = 20 * math.cos(a), 4.2 * math.sin(a)
        if (y > 0) != front:
            continue
        rx = x * math.cos(TILT) - y * math.sin(TILT)
        ry = x * math.sin(TILT) + y * math.cos(TILT)
        px, py = round(CX + rx), round(CY_ + ry)
        inside = (px + .5 - CX) ** 2 + (py + .5 - CY_) ** 2 <= R * R
        if front or not inside:
            c.put(px, py, ST[4] if math.cos(a) < 0 else ST[3])


def planet():
    c = Canvas(W, HH, seed=7)
    ring(c, front=False)
    c.ellipse(CX, CY_, R, R, PU[:3] + [H("#b88ad8")])
    for y, col in ((CY_ - 4, CY[1]), (CY_ + 1, PU[1]), (CY_ + 4, CY[0])):  # cloud bands
        for x in range(CX - R, CX + R + 1):
            if (x + .5 - CX) ** 2 + (y + .5 - CY_) ** 2 <= (R - .5) ** 2:
                c.put(x, y, col)
    c.speckle(CX - R, CY_ - R, CX + R, CY_ + R, PU[3], .04, only=PU[2])
    ring(c, front=True)
    return c


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/scratch"
    p = planet().save(os.path.join(out, "planet.png"))
    preview([p, os.path.join(SPRITES, "moon.png")], os.path.join(out, "_planet_check.png"))
    check(p)
