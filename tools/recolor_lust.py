"""Recolor alpine tiles into a gray windswept Lust palette.

Each pixel is sorted into a hue class (green, blue, warm, gray) and its
brightness is mapped onto that class's gradient, so shading survives but the
colors change: grass -> ash slate, water -> cold storm blue-gray,
dirt/rock/wood -> cool steel gray.

Run from the project root:  python3 tools/recolor_lust.py
"""

import colorsys
import os

from PIL import Image

ALPINE_DIR = "assets/tiles/Biome Tileset Pack D/ReShade/16x16/alpine/tilesets/"
OUTPUT_DIR = "assets/tiles/lust/"

SHEETS = [
	(ALPINE_DIR + "vectoraith_tileset_full_terrain_alpine_A_reshade.png", "lust_terrain.png"),
	(ALPINE_DIR + "vectoraith_tileset_terrain_3x3_alpine_reshade.png", "lust_terrain_3x3.png"),
	(ALPINE_DIR + "vectoraith_tileset_full_terrain_alpine_A_SPECIALS_reshade.png", "lust_terrain_specials.png"),
	(ALPINE_DIR + "vectoraith_tileset_details_alpine_reshade.png", "lust_details.png"),
]

# Cooler / grayer than Limbo — windswept stone storm vibe.
GRADIENTS = {
	"green": [(0.0, (48, 52, 54)), (0.4, (78, 84, 86)), (0.75, (108, 114, 116)), (1.0, (138, 142, 144))],
	"blue": [(0.0, (42, 50, 60)), (0.4, (68, 82, 96)), (0.7, (104, 118, 132)), (1.0, (150, 162, 174))],
	"warm": [(0.0, (34, 34, 38)), (0.35, (62, 62, 68)), (0.7, (98, 98, 104)), (1.0, (138, 136, 140))],
	"gray": [(0.0, (36, 38, 42)), (0.5, (92, 96, 102)), (1.0, (164, 168, 174))],
}


def classify(r, g, b):
	h, s, _ = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
	if s < 0.14:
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
