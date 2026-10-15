"""Recolor the boreal forest tiles into a hellish Wrath palette.

Each pixel is sorted into a hue class (green, blue, warm, gray) and its
brightness is mapped onto that class's gradient, so shading survives but the
colors change: grass -> ash, water -> blood, dirt/rock/wood -> dark red earth,
gray stone -> basalt.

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
    "green": [(0.0, (22, 17, 19)), (0.5, (52, 43, 45)), (1.0, (96, 84, 82))],
    "blue": [(0.0, (48, 6, 10)), (0.45, (112, 16, 20)), (0.8, (176, 40, 28)), (1.0, (236, 118, 52))],
    "warm": [(0.0, (16, 7, 8)), (0.4, (58, 24, 22)), (0.75, (104, 48, 38)), (1.0, (160, 92, 70))],
    "gray": [(0.0, (16, 12, 14)), (0.5, (64, 54, 56)), (1.0, (150, 132, 128))],
}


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


def main():
    os.makedirs(OUTPUT_DIR, exist_ok=True)
    for source, output in SHEETS.items():
        recolor(SOURCE_DIR + source, OUTPUT_DIR + output)


if __name__ == "__main__":
    main()
