"""Pixel-art helpers for Realm Protector 2 (Pillow). See tools/art/PIXEL_ART.md for the rules.

Typical use (write a small script per asset, output to a scratch folder first):

    from pixelart import *
    c = Canvas(40, 30, seed=1)
    c.box(4, 10, 30, 28, ST[2], ST[3], ST[1])      # shaded block
    c.blob(20, 8, 10, 6, GR)                        # leafy clump, lit top-left
    c.save("out/crate.png")
    preview(["out/crate.png", SPRITES + "/player_0.png"], "out/_check.png")
    check("out/crate.png")
"""
import math, os, random
from PIL import Image

PROJECT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPRITES = os.path.join(PROJECT, "assets", "sprites")


def H(s):
    return (int(s[1:3], 16), int(s[3:5], 16), int(s[5:7], 16))


# ---- palette (the same ramps as assets/sprites/_generator.py), dark -> light -----------------
O = H("#16131f")  # old outline colour; NOT used as an outer outline any more (see PIXEL_ART.md)
ST = [H("#1f2433"), H("#313850"), H("#47526d"), H("#687896"), H("#a3b4cc")]   # slate / metal
RU = [H("#4a2a20"), H("#7a3e2a"), H("#a8582f"), H("#cf7d45")]                 # rust
DI = [H("#2a1c14"), H("#46301f"), H("#674630"), H("#8a6143")]                 # dirt
WOOD = [H("#3e2617"), H("#6b4226"), H("#93613a")]
CON = [H("#3a3a44"), H("#55555f"), H("#76747c"), H("#9a97a0")]                # concrete
GR = [H("#1f3a17"), H("#3d6b24"), H("#6aa432"), H("#a6dc58")]                 # bright green
LEAF = [H("#1e3426"), H("#2a4a30"), H("#3c623a"), H("#55844a")]               # muted foliage
CY = [H("#155a73"), H("#22a6c4"), H("#5fe3f2"), H("#c8fbff")]                 # tech cyan / glass
PU = [H("#2a0f3d"), H("#5b1f8a"), H("#9a3fe0"), H("#e0a6ff")]                 # rift purple
YE, YE2, GD = H("#ffd84a"), H("#fff3a6"), H("#c98a1a")                         # coin / hazard gold
OR, OR2 = H("#f08a24"), H("#ffb347")
RED, CRIM = H("#ff3b3b"), H("#8e1e3a")
SK, SK2 = H("#e3a57a"), H("#b9744f")                                           # skin / tan leather
SILVER = [H("#9a97a0"), H("#c8d0dc"), H("#e8edf4"), H("#ffffff")]
GEM = [CRIM, H("#c23552"), RED, H("#ffc2c2")]                                   # crown gem / lifegem


class Canvas:
    """A sprite being drawn. Pixels are a dict (x, y) -> rgb; later draws cover earlier ones."""

    def __init__(s, w, h, seed=1, wrap=False):
        s.w, s.h, s.px, s.rng, s.wrap = w, h, {}, random.Random(seed), wrap

    def put(s, x, y, c):
        if s.wrap:
            x %= s.w  # tileable strips (backgrounds): draw past the edge, it wraps around
        if c is not None and 0 <= x < s.w and 0 <= y < s.h:
            s.px[(x, y)] = c

    def get(s, x, y):
        return s.px.get((x, y))

    def rect(s, x0, y0, x1, y1, c):
        """Filled rectangle, corners inclusive."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                s.put(x, y, c)

    def box(s, x0, y0, x1, y1, mid, light, dark):
        """Shaded block: light top/left edge, dark bottom/right edge (light comes from the top-left)."""
        s.rect(x0, y0, x1, y1, mid)
        s.rect(x0, y0, x1, y0, light); s.rect(x0, y0, x0, y1, light)
        s.rect(x0, y1, x1, y1, dark); s.rect(x1, y0, x1, y1, dark)

    def line(s, x0, y0, x1, y1, c, w=1):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x, y = round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)
            for d in range(w):
                s.put(x + d, y, c)

    def ellipse(s, cx, cy, rx, ry, ramp, top_only=False):
        """Shaded ellipse lit from the top-left. ramp = 3-4 colours dark -> light."""
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                if dx * dx + dy * dy > 1 or (top_only and y > cy):
                    continue
                s.put(x, y, _lit(ramp, -(dx * .6 + dy * .8)))

    def blob(s, cx, cy, rx, ry, ramp, jitter=.2):
        """Like ellipse but with noisy shading and a ragged edge: foliage, bushes, rubble heaps."""
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                dx, dy = (x + .5 - cx) / rx, (y + .5 - cy) / ry
                if dx * dx + dy * dy > 1 - s.rng.uniform(0, .12):
                    continue
                s.put(x, y, _lit(ramp, -(dx * .6 + dy * .8) + s.rng.uniform(-jitter, jitter)))

    def cylinder(s, x0, y0, x1, y1, ramp):
        """Vertical cylinder (trunks, pipes, posts): light column on the left, dark on the right."""
        w = x1 - x0 + 1
        for i in range(w):
            s.rect(x0 + i, y0, x0 + i, y1, ramp[min(len(ramp) - 1, len(ramp) - 1 - int(i / w * len(ramp)))])

    def speckle(s, x0, y0, x1, y1, c, chance, only=None):
        """Random single pixels (rust, cracks, stars, glints). `only`: replace just this colour."""
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x, y) in s.px and (only is None or s.px[(x, y)] == only) and s.rng.random() < chance:
                    s.px[(x, y)] = c

    def hazard(s, x0, y0, x1, y1, a=YE, b=O):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                s.put(x, y, a if (x + y) % 4 < 2 else b)

    def image(s):
        img = Image.new("RGBA", (s.w, s.h), (0, 0, 0, 0))
        for (x, y), c in s.px.items():
            img.putpixel((x, y), c[:3] + ((c[3],) if len(c) > 3 else (255,)))
        return img

    def save(s, path):
        os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
        s.image().save(path)
        return path


def _lit(ramp, light):
    """Pick a ramp colour from a light value (about -1 .. 1)."""
    steps = [.7, .2, -.4] if len(ramp) >= 4 else [.25, -.35]
    for i, t in enumerate(steps):
        if light > t:
            return ramp[len(ramp) - 1 - i]
    return ramp[0]


def preview(paths, out, scale=6, background="sky_day.png"):
    """Put sprites side by side on a background, bottom-aligned (like on the ground), scaled up.
    Always include an existing sprite (player_0.png, a wall...) for scale and style."""
    ims = [Image.open(p).convert("RGBA") for p in paths]
    W = sum(i.width + 8 for i in ims) + 8
    Hh = max(i.height for i in ims) + 8
    bg = Image.open(os.path.join(SPRITES, background)).convert("RGBA").resize((W, Hh), Image.NEAREST)
    x = 8
    for i in ims:
        bg.alpha_composite(i, (x, Hh - 4 - i.height))
        x += i.width + 8
    bg.resize((W * scale, Hh * scale), Image.NEAREST).save(out)
    return out


def check(path):
    """Quick sanity report: size, colour count, outer-outline pixels, bottom row used."""
    im = Image.open(path).convert("RGBA")
    W, Hh = im.size
    px = im.load()
    solid = lambda x, y: 0 <= x < W and 0 <= y < Hh and px[x, y][3] > 0
    colours = {px[x, y][:3] for x in range(W) for y in range(Hh) if px[x, y][3]}
    edge_dark = sum(1 for x in range(W) for y in range(Hh) if solid(x, y) and px[x, y][:3] == O
                    and any(not solid(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))))
    bottom = any(px[x, Hh - 1][3] for x in range(W))
    print(f"{os.path.basename(path)}: {W}x{Hh}, {len(colours)} colours, outer-outline px={edge_dark} "
          f"(should be 0), bottom row used={bottom}")


def strip_outline(img):
    """Remove an outer #16131f outline (the pass that was run on all sprites). Run once only:
    a second run would eat the next dark ring."""
    img = img.convert("RGBA")
    px = img.load(); W, Hh = img.size
    solid = lambda x, y: 0 <= x < W and 0 <= y < Hh and px[x, y][3] > 0
    edge = [(x, y) for y in range(Hh) for x in range(W) if px[x, y][3] and px[x, y][:3] == O
            and any(not solid(x + a, y + b) for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    for p in edge:
        px[p] = (0, 0, 0, 0)
    return img
