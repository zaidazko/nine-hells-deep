"""Recolor temperate + boreal forest tiles into a muted Limbo palette.

Each pixel is sorted into a hue class (green, blue, warm, gray) and its
brightness is mapped onto that class's gradient, so shading survives but the
colors change: grass -> ashen olive/slate, water -> pale cold gray-blue,
dirt/rock/wood -> washed brown-gray.

Run from the project root:  python3 tools/recolor_limbo.py
"""

import colorsys
import os

from PIL import Image

TEMPERATE_DIR = "assets/tiles/Biome Tileset Pack A/ReShade/16x16/temperate_forest/tilesets/"
BOREAL_DIR = "assets/tiles/Biome Tileset Pack A/ReShade/16x16/boreal_forest/tilesets/"
OUTPUT_DIR = "assets/tiles/limbo/"

SHEETS = [
	(TEMPERATE_DIR + "vectoraith_tileset_full_terrain_temperate_forest_reshade.png", "limbo_terrain.png"),
	(TEMPERATE_DIR + "vectoraith_tileset_details_temperate_forest_reshade.png", "limbo_details_temperate.png"),
	(BOREAL_DIR + "vectoraith_tileset_details_boreal_forest_reshade.png", "limbo_details_boreal.png"),
]

# (brightness 0..1, rgb) stops. Brightness is normalized per class per sheet.
GRADIENTS = {
	"green": [(0.0, (52, 54, 48)), (0.45, (88, 92, 72)), (0.75, (118, 122, 96)), (1.0, (148, 148, 124))],
	"blue": [(0.0, (48, 56, 64)), (0.4, (78, 92, 102)), (0.7, (118, 132, 140)), (1.0, (168, 178, 182))],
	"warm": [(0.0, (36, 32, 30)), (0.35, (68, 60, 52)), (0.7, (108, 96, 82)), (1.0, (148, 134, 112))],
	"gray": [(0.0, (40, 40, 44)), (0.5, (96, 96, 100)), (1.0, (158, 158, 160))],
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
	for source, output in SHEETS:
		recolor(source, OUTPUT_DIR + output)


if __name__ == "__main__":
	main()
