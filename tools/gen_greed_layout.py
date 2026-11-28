"""Generate Greed as a wide, library-style horizontal mine.

The player starts at the center of one narrow hall and must push east or west
when pressure builds. At 96,000 pixels wide, an edge is effectively unreachable
during a normal run.

Run: python3 tools/gen_greed_layout.py
"""

from pathlib import Path

W = 6000
H = 28
OUT = Path("levels/greed/greed_layout.txt")

HEADER = """# Greed map layout: 6000x28 — effectively endless library-style mine.
# Rebuild: Godot --headless --path . --script res://levels/greed/build_greed_map.gd
#   M  cave wall (blocks movement)
#   .  mine floor
#   :  worn stone / ore-vault floor
#   o  boulder pillar
#   r  small ore rock
#   R  large ore cluster (2x2 stamp)
#   P  player spawn
# Structure: one 20-tile-high east-west hall with sparse shelf-like wall breaks.
# Combat choice: push left or right from center as the hall fills.
"""


def set_rect(grid, x0, y0, x1, y1, char):
	for y in range(max(0, y0), min(H, y1 + 1)):
		for x in range(max(0, x0), min(W, x1 + 1)):
			grid[y][x] = char


def set_cell(grid, x, y, char):
	if 0 <= x < W and 0 <= y < H:
		grid[y][x] = char


def build():
	# Begin as solid cave and carve only deliberate combat routes.
	grid = [["M" for _ in range(W)] for _ in range(H)]
	center = W // 2

	# One 20-tile walkable hall framed by four rows of rock above and below.
	set_rect(grid, 6, 4, W - 7, 23, ".")

	# Worn floor sections provide restrained visual rhythm along the long hall.
	for marker_x in range(300, W - 300, 600):
		set_rect(grid, marker_x - 18, 7, marker_x + 18, 20, ":")

	# Paired shelf-like wall fingers leave a 12-tile central channel. They are
	# widely spaced, so the hall stays readable and movement remains horizontal.
	for shelf_x in range(500, W - 500, 700):
		if abs(shelf_x - center) < 120:
			continue
		set_rect(grid, shelf_x - 10, 4, shelf_x + 10, 7, "M")
		set_rect(grid, shelf_x - 10, 20, shelf_x + 10, 23, "M")

	# A tiny amount of authored ore punctuation; no random decor pass.
	for ore_x in range(900, W - 900, 1400):
		if abs(ore_x - center) < 100:
			continue
		set_cell(grid, ore_x, 9, "r")
		set_cell(grid, ore_x + 4, 18, "R")

	# Spawn at the center of the main east-west decision.
	set_cell(grid, center, 14, "P")
	return grid


def main():
	grid = build()
	assert len(grid) == H and all(len(row) == W for row in grid)
	OUT.write_text(HEADER + "\n".join("".join(row) for row in grid) + "\n")
	flat = "".join("".join(row) for row in grid)
	print(f"wrote {OUT} ({W}x{H})")
	for char in "M.:orRP":
		print(f"  {char!r}: {flat.count(char)}")


if __name__ == "__main__":
	main()
