"""Itch.io cover, comic-book style: 630x500 (itch.io's recommended cover size), drawn at 315x250 and
scaled 2x. Flat coral background with halftone dots, a huge rift brute looming behind, the crowned
hero close up in front, mint energy splashes, a chunky outlined logo on an angled banner, an issue
badge (#2) and a barcode. Style reference: a comic cover the user picked (layout only, no copied art).
Run:  python3 tools/art/cover_comic.py [out_png]   (default: marketing/cover_itch_630x500.png)"""
import math, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *
from PIL import Image, ImageFilter

W, HH, SCALE = 315, 250, 2

BG = [H("#9c2b3f"), H("#c93a4f"), H("#e5505f"), H("#f27a7f")]     # coral background
MINT = [H("#1f6b52"), H("#3fae84"), H("#8ff0c2"), H("#eafff5")]    # energy splashes
BEAST = [H("#141a1c"), H("#232d2c"), H("#34433d"), H("#4d6352")]   # brute in shadow
BONE = [H("#8f8778"), H("#cfc6b0"), H("#f4efe3")]
HAIR = [H("#3a2418"), H("#5c3a26")]

FONT = {
    "A": [".111.", "1...1", "1...1", "11111", "1...1", "1...1", "1...1"],
    "C": [".1111", "1....", "1....", "1....", "1....", "1....", ".1111"],
    "D": ["1111.", "1...1", "1...1", "1...1", "1...1", "1...1", "1111."],
    "E": ["11111", "1....", "1....", "1111.", "1....", "1....", "11111"],
    "F": ["11111", "1....", "1....", "1111.", "1....", "1....", "1...."],
    "G": [".1111", "1....", "1....", "1..11", "1...1", "1...1", ".111."],
    "I": ["111", ".1.", ".1.", ".1.", ".1.", ".1.", "111"],
    "L": ["1....", "1....", "1....", "1....", "1....", "1....", "11111"],
    "M": ["1...1", "11.11", "1.1.1", "1.1.1", "1...1", "1...1", "1...1"],
    "N": ["1...1", "11..1", "1.1.1", "1..11", "1...1", "1...1", "1...1"],
    "O": [".111.", "1...1", "1...1", "1...1", "1...1", "1...1", ".111."],
    "P": ["1111.", "1...1", "1...1", "1111.", "1....", "1....", "1...."],
    "R": ["1111.", "1...1", "1...1", "1111.", "1.1..", "1..1.", "1...1"],
    "S": [".1111", "1....", "1....", ".111.", "....1", "....1", "1111."],
    "T": ["11111", "..1..", "..1..", "..1..", "..1..", "..1..", "..1.."],
    "W": ["1...1", "1...1", "1...1", "1.1.1", "1.1.1", "11.11", "1...1"],
    "X": ["1...1", "1...1", ".1.1.", "..1..", ".1.1.", "1...1", "1...1"],
    "2": [".111.", "1...1", "....1", "..11.", ".1...", "1....", "11111"],
    "#": [".1.1.", ".1.1.", "11111", ".1.1.", "11111", ".1.1.", ".1.1."],
    "*": [".....", ".....", ".....", ".11..", ".11..", ".....", "....."],
    " ": ["...", "...", "...", "...", "...", "...", "..."],
}


def text_mask(words, px, gap=1):
    """Text as a 1-bit mask image, each font pixel px x px."""
    width = sum((len(FONT[ch][0]) + gap) * px for ch in words) - gap * px
    m = Image.new("L", (width, 7 * px), 0)
    x = 0
    for ch in words:
        for r, row in enumerate(FONT[ch]):
            for c, bit in enumerate(row):
                if bit == "1":
                    m.paste(255, (x + c * px, r * px, x + (c + 1) * px, (r + 1) * px))
        x += (len(FONT[ch][0]) + gap) * px
    return m


def grow(mask, n):
    """Dilate a mask by n pixels (square)."""
    return mask.filter(ImageFilter.MaxFilter(2 * n + 1)) if n else mask


def paint_mask(img, mask, at, color_fn):
    for y in range(mask.height):
        for x in range(mask.width):
            if mask.getpixel((x, y)):
                X, Y = at[0] + x, at[1] + y
                if 0 <= X < W and 0 <= Y < HH:
                    img.putpixel((X, Y), color_fn(x, y, mask.height) + (255,))


def logo(img, words, px, y, fill_ramp, strokes, x=None):
    """Comic logo: letters filled with a vertical ramp, then layered strokes around them."""
    m = text_mask(words, px)
    pad = len(strokes)
    big = Image.new("L", (m.width + 2 * pad, m.height + 2 * pad), 0)
    big.paste(m, (pad, pad))
    x0 = (W - big.width) // 2 if x is None else x
    for i, col in reversed(list(enumerate(strokes))):
        paint_mask(img, grow(big, i + 1), (x0, y - pad), lambda *_: col)
    n = len(fill_ramp)
    paint_mask(img, big, (x0, y - pad),
               lambda xx, yy, h: fill_ramp[n - 1 - min(n - 1, int((yy - pad) / max(1, h - 2 * pad) * n))])


def background(c):
    c.rect(0, 0, W - 1, HH - 1, BG[2])
    # Halftone: dot grid that gets denser toward the bottom-right and top-left corners.
    for y in range(0, HH, 3):
        for x in range((y // 3) % 2 * 2, W, 4):
            d1 = math.hypot(W - x, HH - y) / 260
            d2 = math.hypot(x, y) / 200
            if c.rng.random() > min(d1, d2):
                c.put(x, y, BG[1])
    for y in range(0, HH, 5):
        for x in range((y // 5) % 2 * 3, W, 6):
            if c.rng.random() < .08:
                c.put(x, y, BG[3])


def splash(c, cx, cy, r, drops=14, ang=None):
    """Mint energy splat like spilled ink: a ragged core, streaks that thin out, spatter dots.
    Flat fill, white-hot centre, darker lower-right edge."""
    m = set()
    def disc(x, y, rr):
        for yy in range(int(y - rr), int(y + rr) + 1):
            for xx in range(int(x - rr), int(x + rr) + 1):
                if (xx - x) ** 2 + (yy - y) ** 2 <= rr * rr:
                    m.add((xx, yy))
    for _ in range(6):
        disc(cx + c.rng.uniform(-r, r) * .5, cy + c.rng.uniform(-r, r) * .4, r * c.rng.uniform(.35, .6))
    for _ in range(drops):
        a = c.rng.uniform(0, 2 * math.pi) if ang is None else ang + c.rng.uniform(-.7, .7)
        rr, d = r * .35, r * .3
        while rr > .6:
            disc(cx + math.cos(a) * d, cy + math.sin(a) * d, rr)
            d += rr * 1.2; rr *= c.rng.uniform(.6, .85)
        disc(cx + math.cos(a) * (d + r * .5), cy + math.sin(a) * (d + r * .5), c.rng.choice([0.5, 1, 1.5]))
    for (x, y) in m:
        if (x + 1, y + 1) not in m:
            col = MINT[1]
        elif (x - 1, y - 1) not in m:
            col = MINT[3]
        elif math.hypot(x - cx, y - cy) < r * .3 + c.rng.uniform(0, 2):
            col = MINT[3]
        else:
            col = MINT[2]
        c.put(x, y, col)


def tendril(c, x, y, ang, length, curl):
    """Curling energy wisp, 2 px thick, mint with a light edge."""
    for i in range(length):
        ang += curl * (1 + i / length)
        x += math.cos(ang); y += math.sin(ang)
        c.put(int(x), int(y), MINT[2]); c.put(int(x) + 1, int(y), MINT[1])
        if i % 7 == 0:
            c.put(int(x), int(y) - 1, MINT[3])


def brute(c):
    """The rift brute, huge and in shadow: horned head, spiked back, open jaw, burning eyes."""
    # shoulders
    c.blob(150, 236, 124, 74, BEAST, jitter=.25)
    # head, lower so the horns clear the logo
    c.blob(150, 142, 74, 60, BEAST, jitter=.2)
    for x in range(96, 210, 12):  # jagged spikes along the top of the head
        h = 10 + (x * 7) % 9
        for k in range(h):
            w = (h - k) // 3
            c.rect(x - w, 90 - k + abs(x - 150) // 4, x + w, 90 - k + abs(x - 150) // 4, BEAST[1])
    c.speckle(80, 90, 220, 200, BEAST[2], .06, only=BEAST[1])
    # brow ridge
    c.rect(100, 116, 200, 122, BEAST[0])
    c.speckle(100, 116, 200, 122, BEAST[1], .25)
    # horns (steel caps like the sprite), out and curling up
    for side in (-1, 1):
        x, y = 150 + side * 60, 104
        for i in range(44):
            t = i / 44
            hx = int(x + side * i * 1.0)
            hy = int(y - t * t * 34 - i * .2)
            th = max(1, int(5 * (1 - t)))
            c.rect(hx - th, hy - th // 2, hx + th, hy + th // 2 + 1, ST[3] if i % 6 else ST[4])
            c.put(hx + th, hy + th // 2 + 1, ST[1])
    # eyes: burning orange, with glow
    for ex in (122, 178):
        c.ellipse(ex, 130, 9, 6, [RU[1], RU[2], OR, OR2])
        c.rect(ex - 3, 128, ex + 3, 131, OR2)
        c.rect(ex - 1, 129, ex + 1, 130, YE2)
    # jaw: wide open, dark mouth, bone teeth top and bottom
    c.blob(150, 180, 52, 32, [PU[0], H("#1a0a24"), PU[0], PU[1]], jitter=.1)
    for x in range(106, 195, 7):
        k = 9 + (3 if (x // 7) % 2 else 0)
        for i in range(k):
            w = (k - i) // 4
            c.rect(x - w, 152 + i, x + w, 152 + i, BONE[2] if i < 3 else BONE[1])
        k2 = 8 + (4 if (x // 7) % 2 == 0 else 0)
        for i in range(k2):
            w = (k2 - i) // 4
            c.rect(x + 3 - w, 210 - i, x + 3 + w, 210 - i, BONE[1] if i < 3 else BONE[0])
    # mint rim light on the left edge of the head (from the energy)
    for y in range(80, 230):
        for x in range(0, W):
            p = c.get(x, y)
            if p in BEAST:
                if c.rng.random() < .55:
                    c.put(x, y, MINT[0])
                break


def hero(img, scale=5):
    """The game's player sprite, enlarged as the close-up hero in the bottom-right, facing the brute.
    Mint rim light on its left edge (from the energy)."""
    spr = Image.open(os.path.join(SPRITES, "player_lean_0.png")).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
    a = spr.split()[3]
    rim = Image.new("RGBA", spr.size, (0, 0, 0, 0))
    for y in range(spr.height):
        for x in range(spr.width):
            if y > 15 and x < spr.width // 2 and a.getpixel((x, y)) and (x == 0 or not a.getpixel((x - 1, y))):  # not the face
                rim.putpixel((x, y), MINT[2] + (255,))
    spr.alpha_composite(rim)
    big = spr.resize((spr.width * scale, spr.height * scale), Image.NEAREST)
    img.alpha_composite(big, (W - big.width + 2, HH - big.height + 40))


def badge(img):
    """Issue badge top-left: dark disc with '#2'."""
    c = Canvas(40, 40)
    c.ellipse(20, 20, 18, 18, [O, O, O, O])
    c.ellipse(20, 20, 15, 15, [BONE[2]] * 4)
    c.ellipse(20, 20, 13, 13, [O] * 4)
    img.alpha_composite(c.image(), (8, 8))
    paint_mask(img, text_mask("#2", 2), (11, 21), lambda *_: BONE[2])


def barcode(img):
    c = Canvas(30, 44, seed=7)
    c.rect(0, 0, 29, 43, BONE[2])
    x = 3
    while x < 27:
        w = c.rng.choice([1, 1, 2])
        c.rect(x, 3, x + w - 1, 38, O)
        x += w + c.rng.choice([1, 2])
    img.alpha_composite(c.image(), (8, HH - 52))


def cover():
    c = Canvas(W, HH, seed=33)
    background(c)
    brute(c)
    splash(c, 34, 170, 26, 22, ang=-.6)
    splash(c, 18, 232, 20, 16)
    splash(c, 92, 236, 18, 14, ang=-1.2)
    splash(c, 268, 92, 16, 14)
    splash(c, 208, 132, 9, 10)
    tendril(c, 4, 248, -1.1, 90, .02)
    tendril(c, 130, 249, -1.7, 70, -.02)
    tendril(c, 300, 120, 2.6, 60, .035)
    img = c.image()
    hero(img)
    fx = Canvas(W, HH, seed=9)
    splash(fx, 214, 236, 12, 12, ang=-2.4)
    tendril(fx, 312, 249, -2.0, 50, -.03)
    img.alpha_composite(fx.image())

    # Logo: green angled banner, then the title with dark / white / dark strokes.
    ban = Canvas(W, HH)
    for y in range(24, 74):
        t = (y - 24) / 50
        x0, x1 = int(34 + 12 * t), int(284 - 12 * t)
        ban.rect(x0, y, x1, y, MINT[1] if y > 28 else MINT[2])
    ban.rect(44, 70, 274, 73, MINT[0])
    banner = ban.image()
    bmask = banner.split()[3]
    for i, col in ((3, O), (2, BONE[2]), (1, O)):
        paint_mask(img, grow(bmask, i), (0, 0), lambda *_, col=col: col)
    img.alpha_composite(banner)
    logo(img, "REALM", 7, 16, [GEM[0], GEM[1], RED, RED, H("#ff7b7b")], [O, BONE[2], O])
    logo(img, "PROTECTOR 2", 3, 70, [MINT[2], MINT[3], MINT[3]], [O, O])
    paint_mask(img, text_mask("PIXEL TOWN DEFENSE * GODOT", 1), (66, 4), lambda *_: O)
    badge(img)
    barcode(img)
    return img


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(PROJECT, "marketing", "cover_itch_630x500.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    big = cover().resize((W * SCALE, HH * SCALE), Image.NEAREST)
    big.convert("RGB").save(out)
    print(out, big.size)
