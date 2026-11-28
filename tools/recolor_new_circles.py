"""Recolor biome sheets for Gluttony, Greed, Heresy, Violence, Fraud, Treachery.

Run from the project root:  python3 tools/recolor_new_circles.py
"""

import colorsys
import os

from PIL import Image

PACK_A = "assets/tiles/Biome Tileset Pack A/ReShade/16x16/"
PACK_C = "assets/tiles/Biome Tileset Pack C/ReShade/16x16/"
PACK_D = "assets/tiles/Biome Tileset Pack D/ReShade/16x16/"

# name -> (output_dir, [(src_path, out_name)], gradients)
CIRCLES = {
	"gluttony": {
		"out": "assets/tiles/gluttony/",
		"sheets": [
			(PACK_C + "wetland/tilesets/vectoraith_tileset_full_terrain_wetland_reshade.png", "gluttony_terrain.png"),
			(PACK_C + "wetland/tilesets/vectoraith_tileset_details_wetland_reshade.png", "gluttony_details.png"),
		],
		# Swamp: sickly olive grass, murky green water, mud browns
		"gradients": {
			"green": [(0.0, (40, 48, 28)), (0.45, (72, 88, 48)), (0.75, (104, 118, 62)), (1.0, (138, 148, 88))],
			"blue": [(0.0, (28, 44, 36)), (0.4, (48, 78, 58)), (0.7, (72, 110, 78)), (1.0, (110, 140, 108))],
			"warm": [(0.0, (36, 28, 22)), (0.35, (68, 52, 36)), (0.7, (108, 84, 54)), (1.0, (148, 120, 82))],
			"gray": [(0.0, (36, 40, 36)), (0.5, (84, 88, 80)), (1.0, (140, 144, 132))],
		},
	},
	"greed": {
		"out": "assets/tiles/greed/",
		"sheets": [
			(PACK_D + "cave/tilesets/vectoraith_tileset_full_terrain_cave_reshade.png", "greed_terrain.png"),
			(PACK_D + "cave/tilesets/vectoraith_tileset_details_cave_reshade.png", "greed_details.png"),
			(PACK_D + "cave/tilesets/vectoraith_tileset_full_terrain_cave_SPECIALS_reshade.png", "greed_terrain_specials.png"),
			(PACK_D + "cave/tilesets/vectoraith_tileset_terrain_3x3_cave_reshade.png", "greed_terrain_3x3.png"),
		],
		# Mine: warm stone, gold-tinged rock, dark water
		"gradients": {
			"green": [(0.0, (44, 42, 38)), (0.5, (88, 78, 58)), (1.0, (148, 128, 78))],
			"blue": [(0.0, (24, 28, 36)), (0.4, (40, 48, 62)), (0.7, (64, 78, 96)), (1.0, (110, 128, 148))],
			"warm": [(0.0, (32, 24, 16)), (0.35, (78, 56, 28)), (0.7, (148, 112, 48)), (1.0, (212, 176, 88))],
			"gray": [(0.0, (28, 28, 30)), (0.5, (86, 84, 88)), (1.0, (160, 156, 148))],
		},
	},
	"heresy": {
		"out": "assets/tiles/heresy/",
		"sheets": [
			(PACK_A + "temperate_forest/tilesets/vectoraith_tileset_full_terrain_temperate_forest_reshade.png", "heresy_terrain.png"),
			(PACK_A + "temperate_forest/tilesets/vectoraith_tileset_details_temperate_forest_reshade.png", "heresy_details_temperate.png"),
			(PACK_A + "boreal_forest/tilesets/vectoraith_tileset_details_boreal_forest_reshade.png", "heresy_details_boreal.png"),
		],
		# Burning tomb: neutral ash/stone with restrained ember accents
		"gradients": {
			"green": [(0.0, (42, 43, 46)), (0.5, (82, 84, 88)), (1.0, (136, 138, 142))],
			"blue": [(0.0, (72, 48, 44)), (0.35, (116, 72, 58)), (0.7, (164, 106, 72)), (1.0, (210, 160, 108))],
			"warm": [(0.0, (30, 29, 32)), (0.35, (62, 61, 65)), (0.7, (108, 105, 108)), (1.0, (166, 160, 158))],
			"gray": [(0.0, (34, 35, 39)), (0.5, (94, 96, 102)), (1.0, (170, 172, 178))],
		},
	},
	"violence": {
		"out": "assets/tiles/violence/",
		"sheets": [
			(PACK_A + "boreal_forest/tilesets/vectoraith_tileset_full_terrain_boreal_forest_reshade.png", "violence_terrain.png"),
			(PACK_A + "boreal_forest/tilesets/vectoraith_tileset_details_boreal_forest_reshade.png", "violence_details.png"),
			(PACK_A + "temperate_forest/tilesets/vectoraith_tileset_details_temperate_forest_reshade.png", "violence_details_temperate.png"),
		],
		# Blood forest: dark reds, hot lava water, dead greens
		"gradients": {
			"green": [(0.0, (40, 28, 32)), (0.5, (78, 48, 52)), (1.0, (120, 78, 72))],
			"blue": [(0.0, (90, 12, 18)), (0.35, (170, 28, 28)), (0.7, (230, 70, 36)), (1.0, (255, 180, 90))],
			"warm": [(0.0, (28, 14, 16)), (0.35, (72, 28, 30)), (0.7, (140, 52, 48)), (1.0, (196, 100, 80))],
			"gray": [(0.0, (32, 28, 32)), (0.5, (88, 72, 76)), (1.0, (160, 140, 140))],
		},
		# Temperate details remain a muted forest-green counterpoint to the
		# crimson terrain and boreal dead trees.
		"sheet_gradients": {
			"violence_details_temperate.png": {
				"green": [(0.0, (24, 38, 28)), (0.5, (52, 78, 48)), (1.0, (96, 124, 76))],
				"blue": [(0.0, (52, 30, 34)), (0.5, (98, 48, 48)), (1.0, (158, 82, 66))],
				"warm": [(0.0, (30, 22, 22)), (0.5, (76, 48, 38)), (1.0, (132, 92, 66))],
				"gray": [(0.0, (32, 34, 34)), (0.5, (82, 86, 82)), (1.0, (142, 148, 136))],
			},
		},
	},
	"fraud": {
		"out": "assets/tiles/fraud/",
		"sheets": [
			(PACK_D + "cave/tilesets/vectoraith_tileset_full_terrain_cave_B_reshade.png", "fraud_terrain.png"),
			(PACK_D + "cave/tilesets/vectoraith_tileset_details_cave_reshade.png", "fraud_details.png"),
			(PACK_D + "cave/tilesets/vectoraith_tileset_full_terrain_cave_B_SPECIALS_reshade.png", "fraud_terrain_specials.png"),
			(PACK_D + "cave/tilesets/vectoraith_tileset_terrain_3x3_cave_B_reshade.png", "fraud_terrain_3x3.png"),
		],
		# Off-white false city: ivory stone, bone floors, muted slate canals
		"gradients": {
			"green": [(0.0, (72, 70, 66)), (0.5, (138, 134, 126)), (1.0, (198, 192, 180))],
			"blue": [(0.0, (58, 68, 80)), (0.4, (102, 116, 132)), (0.7, (148, 162, 176)), (1.0, (188, 198, 208))],
			"warm": [(0.0, (64, 56, 48)), (0.35, (118, 104, 88)), (0.7, (168, 152, 128)), (1.0, (212, 198, 172))],
			"gray": [(0.0, (78, 74, 70)), (0.35, (140, 134, 126)), (0.7, (186, 178, 168)), (1.0, (224, 216, 204))],
		},
	},
	"treachery": {
		"out": "assets/tiles/treachery/",
		"sheets": [
			(PACK_A + "tundra/tilesets/vectoraith_tileset_full_terrain_tundra_reshade.png", "treachery_terrain.png"),
			(PACK_A + "tundra/tilesets/vectoraith_tileset_details_tundra_reshade.png", "treachery_details.png"),
			(PACK_A + "tundra/tilesets/vectoraith_tileset_full_tundra_SPECIALS_reshade.png", "treachery_terrain_specials.png"),
		],
		# Frozen: ice blues, pale snow, cold stone
		"gradients": {
			"green": [(0.0, (52, 60, 68)), (0.5, (110, 124, 132)), (1.0, (188, 198, 204))],
			"blue": [(0.0, (36, 56, 88)), (0.4, (72, 112, 160)), (0.7, (128, 176, 214)), (1.0, (200, 228, 246))],
			"warm": [(0.0, (40, 40, 48)), (0.35, (78, 80, 92)), (0.7, (130, 134, 148)), (1.0, (190, 194, 204))],
			"gray": [(0.0, (48, 52, 60)), (0.5, (128, 136, 148)), (1.0, (220, 226, 232))],
		},
	},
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


def recolor(path_in, path_out, gradients):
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
		pixels[x, y] = (*sample(gradients[cls], t), a)

	im.save(path_out)
	print("wrote", path_out)


def main():
	for name, cfg in CIRCLES.items():
		os.makedirs(cfg["out"], exist_ok=True)
		for src, out_name in cfg["sheets"]:
			if not os.path.exists(src):
				raise SystemExit(f"missing source for {name}: {src}")
			gradients = cfg.get("sheet_gradients", {}).get(out_name, cfg["gradients"])
			recolor(src, cfg["out"] + out_name, gradients)
	print("all circles recolored")


if __name__ == "__main__":
	main()
