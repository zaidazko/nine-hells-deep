"""Generate a Gluttony-unique 200x200 layout (not a Limbo clone).

Features:
  - Center: broken chapel courtyard (open plaza + two broken wall edges)
  - Upper left: crooked cemetery with gravestone rows + two wide exits
  - Right: flooded section with narrow plank (=) and wide route around
  - Lower: curved dirt road linking cemetery, courtyard, flood + open grass

Run:  python3 tools/gen_gluttony_layout.py
"""

from pathlib import Path

W = H = 200
OUT = Path("levels/gluttony/gluttony_layout.txt")

HEADER = """# Gluttony map layout: 200x200 — swamp chapel / cemetery / flood (not a Limbo clone).
# Rebuild: Godot --headless --path . --script res://levels/gluttony/build_gluttony_map.gd
#   .  swamp grass / peat
#   :  muddy path / courtyard floor / road
#   ~  flooded swamp water (≥2×2 bodies)
#   =  plank / muddy causeway through flood (walkable; interrupts water)
#   W  broken chapel wall
#   o  boulder / broken chapel masonry
#   r  small rock / gravestone
#   R  ruin / larger grave marker
#   T  gnarled swamp tree (top-left of 2×3; leave other cells clear)
#   P  player spawn
# Regions: UL cemetery, center broken chapel courtyard, right flood+plank, lower curved road.
"""


def blank():
	return [["." for _ in range(W)] for _ in range(H)]


def set_rect(g, x0, y0, x1, y1, ch):
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if 0 <= x < W and 0 <= y < H:
				g[y][x] = ch


def set_cell(g, x, y, ch):
	if 0 <= x < W and 0 <= y < H:
		g[y][x] = ch


def stamp_tree(g, x, y):
	"""Only mark top-left; builder expands to 2x3."""
	set_cell(g, x, y, "T")


def dirt_disk(g, cx, cy, rx, ry):
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			dx = (x - cx) / max(rx, 1)
			dy = (y - cy) / max(ry, 1)
			if dx * dx + dy * dy <= 1.05:
				set_cell(g, x, y, ":")


def build():
	g = blank()

	# --- Sparse outer swamp trees (frame, not Limbo's dense grid) ---
	for x in range(6, 194, 14):
		stamp_tree(g, x, 4)
		stamp_tree(g, x + 3, 192)
	for y in range(18, 180, 16):
		stamp_tree(g, 4, y)
		stamp_tree(g, 192, y + 2)

	# --- Upper-left crooked cemetery (approx 12..58, 12..58) ---
	# Soft dirt under graves
	dirt_disk(g, 34, 34, 22, 20)
	# Two wide exits: south corridor and east corridor (clear of stones)
	# Gravestone rows — crooked offsets
	rows = [
		(18, 18, 8, 0),
		(17, 22, 9, 1),
		(19, 26, 8, 0),
		(16, 30, 10, 1),
		(18, 34, 9, 0),
		(17, 38, 8, 1),
		(20, 42, 7, 0),
		(16, 46, 9, 1),
	]
	for x0, y, count, stagger in rows:
		for i in range(count):
			x = x0 + i * 3 + (stagger if i % 2 else 0)
			# Leave gaps every few stones for cut-throughs
			if i in (2, 5):
				continue
			set_cell(g, x, y, "r")
			if i % 4 == 0:
				set_cell(g, x + 1, y + 1, "R")
	# A couple leaning markers / ruins near edges
	set_cell(g, 28, 20, "R")
	set_cell(g, 42, 44, "o")
	set_cell(g, 22, 48, "o")
	# Clear south exit (y 50-56, x 26-42) and east exit (x 50-58, y 26-42)
	for y in range(50, 57):
		for x in range(26, 43):
			if g[y][x] in "rRo":
				g[y][x] = ":"
			else:
				set_cell(g, x, y, ":")
	for y in range(26, 43):
		for x in range(50, 59):
			if g[y][x] in "rRo":
				g[y][x] = ":"
			else:
				set_cell(g, x, y, ":")

	# --- Center: broken chapel courtyard (dirt plaza + wall remnants) ---
	# Courtyard floor
	set_rect(g, 72, 68, 128, 122, ":")
	# Soften corners to feel broken, not a perfect square — nibble grass back in
	for x, y in [
		(72, 68), (73, 68), (72, 69),
		(128, 68), (127, 68), (128, 69),
		(72, 122), (73, 122), (72, 121),
		(128, 122), (127, 122), (128, 121),
	]:
		set_cell(g, x, y, ".")
	# North broken chapel wall with a wide center gap
	for x in range(76, 92):
		set_cell(g, x, 70, "W")
	for x in range(108, 124):
		set_cell(g, x, 70, "W")
	set_cell(g, 78, 71, "R")
	set_cell(g, 120, 71, "r")
	# South broken wall with offset gap (kite around)
	for x in range(80, 98):
		set_cell(g, x, 120, "W")
	for x in range(112, 126):
		set_cell(g, x, 120, "W")
	set_cell(g, 96, 119, "R")
	# Open east/west approaches into courtyard (no wall)
	# Sparse rubble inside for kite posts, not clutter
	set_cell(g, 88, 92, "r")
	set_cell(g, 112, 100, "r")
	set_cell(g, 100, 108, "R")

	# --- Right side flood (x ~140-188, y ~55-125) ---
	set_rect(g, 142, 58, 186, 124, "~")
	# Irregular edges — carve some grass notches
	for x, y in [
		(142, 58), (143, 58), (142, 59),
		(186, 58), (185, 58),
		(142, 124), (143, 124),
		(186, 124), (185, 124), (186, 123),
	]:
		set_cell(g, x, y, ".")
	# Narrow plank crossing (2-wide =) west→east through mid flood
	plank_y0, plank_y1 = 88, 89
	for x in range(140, 188):
		set_cell(g, x, plank_y0, "=")
		set_cell(g, x, plank_y1, "=")
	# Wide route around: north bank dirt strip + south bank
	for x in range(138, 190):
		set_cell(g, x, 52, ":")
		set_cell(g, x, 53, ":")
		set_cell(g, x, 54, ":")
		set_cell(g, x, 128, ":")
		set_cell(g, x, 129, ":")
		set_cell(g, x, 130, ":")
	# Link west side of flood to courtyard
	for x in range(128, 143):
		set_cell(g, x, plank_y0, ":")
		set_cell(g, x, plank_y1, ":")

	# --- Lower curved dirt road: cemetery → under courtyard → flood ---
	# Single polyline through open grass south of the chapel; shoulders stay . grass.
	# Control points: cemetery exit → south belt → under courtyard → flood bank.
	controls = [
		(34, 56),   # cemetery south exit
		(40, 90),
		(55, 130),
		(75, 148),
		(100, 156),  # under courtyard (deepest south)
		(125, 148),
		(145, 136),
		(165, 130),  # flood south bank
	]
	road_points = []
	for i in range(len(controls) - 1):
		x0, y0 = controls[i]
		x1, y1 = controls[i + 1]
		steps = max(abs(x1 - x0), abs(y1 - y0), 1)
		for s in range(steps + 1):
			u = s / steps
			road_points.append((int(x0 + (x1 - x0) * u), int(y0 + (y1 - y0) * u)))
	# Spur from deepest arc north into courtyard south gap
	for y in range(122, 157):
		road_points.append((100, y))

	for cx, cy in road_points:
		for dy in range(-2, 3):
			for dx in range(-1, 2):  # slightly narrower than before
				if abs(dx) + abs(dy) <= 3:
					x, y = cx + dx, cy + dy
					if 0 <= x < W and 0 <= y < H and g[y][x] not in "oRrT~=":
						set_cell(g, x, y, ":")

	# Sparse authored trees near the road shoulders, not random map-wide scatter.
	for x, y in [(55, 160), (100, 168), (135, 160), (175, 40), (160, 165)]:
		stamp_tree(g, x, y)

	# Player spawn on courtyard near south entrance / road spur
	set_cell(g, 100, 115, "P")
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx, dy) != (0, 0):
				c = g[115 + dy][100 + dx]
				if c in ".=":
					set_cell(g, 100 + dx, 115 + dy, ":")

	return g


def main():
	g = build()
	# Validate size
	assert len(g) == H and all(len(row) == W for row in g)
	lines = [HEADER] + ["".join(row) for row in g]
	OUT.write_text("\n".join(lines) + "\n")
	# Stats
	flat = "".join("".join(r) for r in g)
	print(f"wrote {OUT} ({W}x{H})")
	for ch in ".:~=WorRTP":
		print(f"  {ch!r}: {flat.count(ch)}")


if __name__ == "__main__":
	main()
