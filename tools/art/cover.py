"""Itch.io cover image: 630x500 (itch.io's recommended cover size), drawn at 210x167, scaled 3x
and cropped to 500 high.
Night scene from the game sprites: the crowned player with a guard at the town wall and turret
(left), enemies coming out of a rift portal (right), title on top.
Run:  python3 tools/art/cover.py [out_png]   (default: marketing/cover_itch_night_630x500.png)"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from pixelart import *
from cover_comic import FONT
from PIL import Image

W, HH, SCALE = 210, 167, 3
G = 148  # ground line (y of the dirt top surface)



def sprite(name):
    return Image.open(os.path.join(SPRITES, name)).convert("RGBA")


def stand(img, name, x, flip=False):
    """Paste a sprite with its bottom row on the ground line."""
    s = sprite(name)
    if flip:
        s = s.transpose(Image.FLIP_LEFT_RIGHT)
    img.alpha_composite(s, (x, G - s.height + 1))
    return s


def text(img, words, y, px, ramp, shadow):
    """Blocky title text, centred. Each font pixel is px x px; top rows light, bottom rows dark."""
    width = len(words) * 6 * px - px
    x0 = (W - width) // 2
    for i, ch in enumerate(words):
        for r, row in enumerate(FONT[ch]):
            for c, bit in enumerate(row):
                if bit != "1":
                    continue
                x, yy = x0 + (i * 6 + c) * px, y + r * px
                col = ramp[2] if r < 2 else ramp[1] if r < 5 else ramp[0]
                for dx in range(px):
                    for dy in range(px):
                        img.putpixel((x + dx + 1, yy + dy + 1), shadow + (255,))
                        img.putpixel((x + dx, yy + dy), (ramp[3] if (dx == 0 and dy == 0 and r < 3) else col) + (255,))


def cover():
    img = Image.new("RGBA", (W, HH), (0, 0, 0, 255))
    sky = sprite("sky_night.png")
    img.alpha_composite(sky.resize((sky.width, HH), Image.NEAREST).crop((0, 0, W, HH)))  # stretch rows only
    img.alpha_composite(sprite("moon.png"), (108, 74))
    img.alpha_composite(sprite("bg_mountains_night.png").crop((0, 0, W, 90)), (0, G - 88))
    img.alpha_composite(sprite("bg_ruins_night.png").crop((0, 0, W, 80)), (0, G - 76))

    # Town side (left).
    stand(img, "turret_lvl2.png", 2)
    stand(img, "wall_lvl3.png", 28)
    stand(img, "npc_guard_0.png", 64)
    stand(img, "player_lean_0.png", 74)

    # Rift side (right): portal and enemies moving left toward the town.
    stand(img, "rift_portal.png", 172)
    stand(img, "enemy_ranged_0.png", 158)
    stand(img, "enemy_brute_0.png", 134)
    stand(img, "enemy_0.png", 114)
    img.alpha_composite(sprite("bullet.png"), (106, G - 14))
    img.alpha_composite(sprite("acid_spit.png"), (98, G - 26))
    img.alpha_composite(sprite("coin.png"), (102, G - 4))

    # Ground strip.
    top, fill = sprite("ground_top.png"), sprite("ground_fill.png")
    for x in range(0, W, 32):
        img.alpha_composite(top, (x, G - 1))
        img.alpha_composite(fill, (x, G + 31))

    text(img, "REALM", 8, 5, [GD, YE, YE2, H("#fffbe0")], O)
    text(img, "PROTECTOR 2", 48, 3, [CY[0], CY[1], CY[2], CY[3]], O)
    return img


if __name__ == "__main__":
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(PROJECT, "marketing", "cover_itch_night_630x500.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    big = cover().resize((W * SCALE, HH * SCALE), Image.NEAREST).crop((0, 0, 630, 500))
    big.convert("RGB").save(out)
    print(out, big.size)
