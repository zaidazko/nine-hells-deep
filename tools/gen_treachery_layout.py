"""Generate Treachery as a snow tower: one tall north–south ice corridor.

The player starts mid-tower and can retreat up or down until pressure from both
poles cuts off the direction they were heading.

Run: python3 tools/gen_treachery_layout.py
"""

from pathlib import Path

W = 28
H = 6000
OUT = Path("levels/treachery/treachery_layout.txt")

HEADER = """# Treachery map layout: 28x6000 — snow tower corridor.
# Rebuild: Godot --headless --path . --script res://levels/treachery/build_treachery_map.gd
#   M  ice wall (blocks movement)
#   .  snow / ice floor
#   :  packed snow path
#   ~  frozen pool (side alcove)
#   o  ice boulder pillar
#   r  small ice rock
#   R  large ice cluster (2x2 stamp)
#   P  player spawn
# Structure: one 20-tile-wide north-south tower shaft with sparse ledge fingers.
# Combat choice: push up or down from center as both poles fill in.
"""


def set_rect(grid, x0, y0, x1, y1, char):
	for y in range(max(0, y0), min(H, y1 + 1)):
		for x in range(max(0, x0), min(W, x1 + 1)):
			grid[y][x] = char


def set_cell(grid, x, y, char):
	if 0 <= x < W and 0 <= y < H:
		grid[y][x] = char


def build():
	grid = [["M" for _ in range(W)] for _ in range(H)]
	center = H // 2

	# One 20-tile walkable shaft framed by four columns of ice wall east and west.
	set_rect(grid, 4, 6, 23, H - 7, ".")

	# Packed-snow landings give vertical rhythm and readable “floors.”
	for marker_y in range(300, H - 300, 600):
		set_rect(grid, 7, marker_y - 10, 20, marker_y + 10, ":")

	# Paired ledge fingers leave a 12-tile central channel. Widely spaced so the
	# tower stays readable while creating brief choke moments.
	for ledge_y in range(500, H - 500, 700):
		if abs(ledge_y - center) < 120:
			continue
		set_rect(grid, 4, ledge_y - 8, 7, ledge_y + 8, "M")
		set_rect(grid, 20, ledge_y - 8, 23, ledge_y + 8, "M")

	# Frozen side pools sit in shallow wall niches — never across the shaft.
	for pool_y in range(850, H - 850, 1100):
		if abs(pool_y - center) < 150:
			continue
		set_rect(grid, 4, pool_y - 3, 6, pool_y + 3, "~")
		set_rect(grid, 21, pool_y + 40, 23, pool_y + 46, "~")

	# Sparse ice punctuation; no procedural scatter.
	for rock_y in range(900, H - 900, 1400):
		if abs(rock_y - center) < 100:
			continue
		set_cell(grid, 9, rock_y, "r")
		set_cell(grid, 16, rock_y + 40, "R")

	# Spawn at the center of the north–south decision.
	set_cell(grid, 14, center, "P")
	return grid


def main():
	grid = build()
	assert len(grid) == H and all(len(row) == W for row in grid)
	OUT.write_text(HEADER + "\n".join("".join(row) for row in grid) + "\n")
	flat = "".join("".join(row) for row in grid)
	print(f"wrote {OUT} ({W}x{H})")
	for char in "M.:~orRP":
		print(f"  {char!r}: {flat.count(char)}")


if __name__ == "__main__":
	main()
