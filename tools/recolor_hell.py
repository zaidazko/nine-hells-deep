"""Recolor the boreal forest tiles into a hellish Wrath palette.

Each pixel is sorted into a hue class (green, blue, warm, gray) and its
brightness is mapped onto that class's gradient, so shading survives but the
colors change: grass -> cool slate, water -> glowing molten Styx,
dirt/rock/wood -> basalt shading up to warm stone, gray stone -> light basalt.

The world stays cool and mid-toned so the hot Styx, characters and bullets
stand out against it.

Also makes the magenta enemy bullet sheet from the player's bullet.

Run from the project root:  python3 tools/recolor_hell.py
"""

import colorsys
import os

from PIL import Image

SOURCE_DIR = "assets/tiles/Biome Tileset Pack A/ReShade/16x16/boreal_forest/tilesets/"
OUTPUT_DIR = "assets/tiles/wrath/"
SHEETS = {
    "vectoraith_tileset_full_terrain_boreal_forest_reshade.png": "wrath_terrain.png",
    "vectoraith_tileset_details_boreal_forest_reshade.png": "wrath_details.png",
}

# (brightness 0..1, rgb) stops. Brightness is normalized per class per sheet.
GRADIENTS = {
    "green": [(0.0, (46, 44, 60)), (0.5, (78, 76, 94)), (1.0, (116, 113, 132))],
    "blue": [(0.0, (120, 22, 12)), (0.35, (196, 52, 18)), (0.7, (246, 122, 36)), (1.0, (255, 222, 128))],
    "warm": [(0.0, (20, 18, 28)), (0.35, (48, 44, 60)), (0.7, (104, 88, 94)), (1.0, (172, 142, 118))],
    "gray": [(0.0, (34, 33, 46)), (0.5, (96, 96, 114)), (1.0, (174, 174, 190))],
}

BULLET_SOURCE = "assets/sprites/projectiles/Bullet.png"
ENEMY_BULLET_OUTPUT = "assets/sprites/projectiles/enemy_bullet.png"
## Enemy shots are the only magenta thing on screen, so danger reads instantly.
ENEMY_BULLET_GRADIENT = [(0.0, (70, 8, 60)), (0.5, (214, 40, 170)), (1.0, (255, 190, 245))]


def classify(r, g, b):
    h, s, _ = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if s < 0.16:
        return "gray"
    hue = h * 360
    if 70 <= hue < 170:
        return "green"
    if 170 <= hue < 260:
        return "blue"
    return "warm"


def luminance(r, g, b):
    return (0.299 * r + 0.587 * g + 0.114 * b) / 255


def sample(gradient, t):
    t = min(max(t, 0.0), 1.0)
    for (t0, c0), (t1, c1) in zip(gradient, gradient[1:]):
        if t <= t1:
            k = (t - t0) / (t1 - t0) if t1 > t0 else 0.0
            return tuple(round(a + (b - a) * k) for a, b in zip(c0, c1))
    return gradient[-1][1]


def recolor(path_in, path_out):
    im = Image.open(path_in).convert("RGBA")
    pixels = im.load()
    opaque = [(x, y) for y in range(im.height) for x in range(im.width) if pixels[x, y][3] > 0]

    ranges = {}
    for x, y in opaque:
        r, g, b, _ = pixels[x, y]
        cls = classify(r, g, b)
        lum = luminance(r, g, b)
        lo, hi = ranges.get(cls, (lum, lum))
        ranges[cls] = (min(lo, lum), max(hi, lum))

    for x, y in opaque:
        r, g, b, a = pixels[x, y]
        cls = classify(r, g, b)
        lo, hi = ranges[cls]
        t = (luminance(r, g, b) - lo) / (hi - lo) if hi > lo else 0.5
        pixels[x, y] = (*sample(GRADIENTS[cls], t), a)

    im.save(path_out)
    print("wrote", path_out)


def recolor_enemy_bullet():
    im = Image.open(BULLET_SOURCE).convert("RGBA")
    pixels = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = pixels[x, y]
            if a > 0:
                pixels[x, y] = (*sample(ENEMY_BULLET_GRADIENT, luminance(r, g, b)), a)
    im.save(ENEMY_BULLET_OUTPUT)
    print("wrote", ENEMY_BULLET_OUTPUT)


def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    for source, output in SHEETS.items():
        recolor(SOURCE_DIR + source, OUTPUT_DIR + output)
    recolor_enemy_bullet()


if __name__ == "__main__":
    main()
