"""Generate Violence as an open crimson forest crossed by purposeful lava.

Run: python3 tools/gen_violence_layout.py
"""

import math
from pathlib import Path

W = H = 200
OUT = Path("levels/violence/violence_layout.txt")

HEADER = """# Violence map layout: 200x200 — open crimson forest and blood-lava.
# Rebuild: Godot --headless --path . --script res://levels/violence/build_violence_map.gd
#   .  red grass / blood-stained forest floor
#   :  dark ash path
#   ~  blood-lava channel
#   T  crimson dead tree (2x3 footprint)
#   G  muted green forest tree (2x3 footprint)
#   P  player spawn
# Structure: open center, authored outer groves, one western lava river and one
# southeastern lava channel. No procedural decor scatter or disconnected pools.
"""


def set_rect(grid, x0, y0, x1, y1, char):
	for y in range(max(0, y0), min(H, y1 + 1)):
		for x in range(max(0, x0), min(W, x1 + 1)):
			grid[y][x] = char


def set_cell(grid, x, y, char):
	if 0 <= x < W and 0 <= y < H:
		grid[y][x] = char


def paint_path(grid, points, radius=2):
	for cx, cy in points:
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if dx * dx + dy * dy <= radius * radius:
					x, y = cx + dx, cy + dy
					if 0 <= x < W and 0 <= y < H and grid[y][x] != "~":
						grid[y][x] = ":"


def tree(grid, x, y, char):
	# Leave the 2x3 sprite footprint clear and never overlap lava or the center.
	if x < 1 or y < 1 or x + 1 >= W or y + 2 >= H:
		return
	for yy in range(y, y + 3):
		for xx in range(x, x + 2):
			if grid[yy][xx] == "~" or (68 <= xx <= 132 and 68 <= yy <= 132):
				return
	grid[y][x] = char


def grove(grid, cx, cy, green_first):
	offsets = [
		(-18, -10), (-8, -14), (4, -12), (15, -6),
		(-15, 2), (-3, 0), (10, 3),
		(-10, 14), (3, 13), (17, 12),
	]
	for i, (dx, dy) in enumerate(offsets):
		# Roughly half green and half crimson, with a stable authored pattern.
		char = "G" if (i % 2 == 0) == green_first else "T"
		tree(grid, cx + dx, cy + dy, char)


def build():
	grid = [["." for _ in range(W)] for _ in range(H)]

	# Western blood-lava river. It meanders as one readable vertical feature.
	# Three broad stone crossings keep the open field navigable.
	crossings = [(42, 50), (94, 106), (148, 158)]
	for y in range(H):
		if any(a <= y <= b for a, b in crossings):
			continue
		center_x = 34 + round(5 * math.sin(y / 19.0))
		for x in range(center_x - 4, center_x + 5):
			set_cell(grid, x, y, "~")

	# Southeastern channel exits the map edge; it is a route hazard, not a pool.
	for x in range(118, W):
		if 158 <= x <= 168:  # one wide crossing
			continue
		center_y = 158 + round(4 * math.sin(x / 17.0))
		for y in range(center_y - 3, center_y + 4):
			set_cell(grid, x, y, "~")

	# Ash paths link the center to each meaningful crossing.
	paint_path(grid, [(x, 100) for x in range(36, 101)])
	paint_path(grid, [(100, y) for y in range(100, 159)])
	paint_path(grid, [(x, 158) for x in range(100, 171)])

	# Authored forest groves around the perimeter; center stays fully open.
	for args in [
		(72, 32, True), (126, 30, False), (165, 58, True),
		(66, 166, False), (104, 174, True), (166, 132, False),
	]:
		grove(grid, *args)

	# Sparse border trees frame the field without creating a wall.
	for x in range(10, 191, 20):
		tree(grid, x, 5, "T" if (x // 20) % 2 else "G")
		tree(grid, x + 6, 190, "G" if (x // 20) % 2 else "T")
	for y in range(22, 181, 28):
		tree(grid, 5, y, "G" if (y // 28) % 2 else "T")
		tree(grid, 190, y + 4, "T" if (y // 28) % 2 else "G")

	set_cell(grid, 100, 100, "P")
	return grid


def main():
	grid = build()
	assert len(grid) == H and all(len(row) == W for row in grid)
	OUT.write_text(HEADER + "\n".join("".join(row) for row in grid) + "\n")
	flat = "".join("".join(row) for row in grid)
	print(f"wrote {OUT} ({W}x{H})")
	for char in ".:~TGP":
		print(f"  {char!r}: {flat.count(char)}")


if __name__ == "__main__":
	main()
