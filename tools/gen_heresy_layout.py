"""Generate Heresy as a central chamber with three short dead-end branches.

Run: python3 tools/gen_heresy_layout.py
"""

from pathlib import Path

W = H = 120
OUT = Path("levels/heresy/heresy_layout.txt")

HEADER = """# Heresy map layout: 120x120 — central tomb with three dead-end branches.
# Rebuild: Godot --headless --path . --script res://levels/heresy/build_heresy_map.gd
#   M  burning tomb wall (blocks movement)
#   :  ashen tomb floor
#   r  small tombstone / stone
#   Q  visible collectible reward
#   P  player spawn
# Structure: central room with short north, west and east dead-end branches.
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

	# Broad central arena.
	set_rect(grid, 38, 38, 82, 82, ":")

	# North branch and terminal reward chamber.
	set_rect(grid, 54, 12, 66, 38, ":")
	set_rect(grid, 48, 4, 72, 18, ":")

	# West branch and terminal reward chamber.
	set_rect(grid, 12, 54, 38, 66, ":")
	set_rect(grid, 4, 48, 18, 72, ":")

	# East branch and terminal reward chamber.
	set_rect(grid, 82, 54, 108, 66, ":")
	set_rect(grid, 102, 48, 116, 72, ":")

	# Sparse paired tombstones signal the branch entrances.
	for x, y in [
		(50, 40), (70, 40),
		(40, 50), (40, 70),
		(80, 50), (80, 70),
	]:
		set_cell(grid, x, y, "r")

	# Rewards sit visibly at the back of each dead-end chamber.
	set_cell(grid, 60, 8, "Q")
	set_cell(grid, 8, 60, "Q")
	set_cell(grid, 112, 60, "Q")

	set_cell(grid, 60, 60, "P")
	return grid


def main():
	grid = build()
	assert len(grid) == H and all(len(row) == W for row in grid)
	OUT.write_text(HEADER + "\n".join("".join(row) for row in grid) + "\n")
	flat = "".join("".join(row) for row in grid)
	print(f"wrote {OUT} ({W}x{H})")
	for char in "M:rQP":
		print(f"  {char!r}: {flat.count(char)}")


if __name__ == "__main__":
	main()
