"""Generate Fraud as a loop-based subterranean false city.

Run: python3 tools/gen_fraud_layout.py
"""

from pathlib import Path

W = H = 200
OUT = Path("levels/fraud/fraud_layout.txt")

HEADER = """# Fraud map layout: 200x200 — subterranean false city.
# Rebuild: Godot --headless --path . --script res://levels/fraud/build_fraud_map.gd
#   M  hewn city-block / dungeon wall
#   .  plaza or chamber floor
#   :  flagstone street
#   ~  sewer canal
#   r  authored rubble
#   C  false courthouse landmark
#   A  archive of lies landmark
#   K  counterfeit market landmark
#   T  tribunal landmark
#   P  player spawn
# Structure: central plaza, broad rectangular ring road, outer loop and four
# landmark districts. All primary routes reconnect; canals have wide crossings.
"""


def set_rect(grid, x0, y0, x1, y1, char):
	for y in range(max(0, y0), min(H, y1 + 1)):
		for x in range(max(0, x0), min(W, x1 + 1)):
			grid[y][x] = char


def set_cell(grid, x, y, char):
	if 0 <= x < W and 0 <= y < H:
		grid[y][x] = char


def carve_ring(grid, x0, y0, x1, y1, width, char):
	set_rect(grid, x0, y0, x1, y0 + width - 1, char)
	set_rect(grid, x0, y1 - width + 1, x1, y1, char)
	set_rect(grid, x0, y0, x0 + width - 1, y1, char)
	set_rect(grid, x1 - width + 1, y0, x1, y1, char)


def build():
	grid = [["M" for _ in range(W)] for _ in range(H)]

	# Outer patrol loop and central civic ring: both 14 tiles wide.
	carve_ring(grid, 12, 12, 187, 187, 14, ":")
	carve_ring(grid, 58, 58, 141, 141, 14, ":")

	# Central civic plaza and its four broad gates.
	set_rect(grid, 84, 84, 115, 115, ".")
	set_rect(grid, 92, 72, 107, 84, ":")
	set_rect(grid, 92, 115, 107, 154, ":")
	set_rect(grid, 45, 92, 84, 107, ":")
	set_rect(grid, 115, 92, 154, 107, ":")

	# Four landmark districts.
	set_rect(grid, 78, 18, 122, 50, ".")    # north courthouse
	set_rect(grid, 78, 150, 122, 182, ".")  # south tribunal
	set_rect(grid, 18, 78, 50, 122, ".")    # west archive
	set_rect(grid, 150, 78, 182, 122, ".")  # east market

	# Connect landmark rooms to the outer loop and civic ring.
	set_rect(grid, 92, 25, 107, 58, ":")
	set_rect(grid, 92, 141, 107, 174, ":")
	set_rect(grid, 25, 92, 58, 107, ":")
	set_rect(grid, 141, 92, 174, 107, ":")

	# Corner district L-routes create four additional loops around city blocks.
	set_rect(grid, 25, 43, 58, 54, ":")
	set_rect(grid, 43, 25, 54, 58, ":")
	set_rect(grid, 141, 43, 174, 54, ":")
	set_rect(grid, 145, 25, 156, 58, ":")
	set_rect(grid, 25, 145, 58, 156, ":")
	set_rect(grid, 43, 141, 54, 174, ":")
	set_rect(grid, 141, 145, 174, 156, ":")
	set_rect(grid, 145, 141, 156, 174, ":")

	# Small plazas at corner-route intersections keep spawn rings open.
	for x0, y0 in [(37, 37), (145, 37), (37, 145), (145, 145)]:
		set_rect(grid, x0, y0, x0 + 18, y0 + 18, ".")

	# Two district canals with wide bridges/gaps. They never surround a fight zone.
	set_rect(grid, 26, 31, 72, 36, "~")
	set_rect(grid, 44, 31, 56, 36, ":")
	set_rect(grid, 127, 163, 173, 168, "~")
	set_rect(grid, 144, 163, 157, 168, ":")

	# Landmark markers sit against each chamber's back wall.
	set_cell(grid, 100, 22, "C")
	set_cell(grid, 22, 100, "A")
	set_cell(grid, 160, 100, "K")
	set_cell(grid, 100, 160, "T")
	set_cell(grid, 100, 100, "P")

	# Sparse authored rubble at non-critical corners only.
	for x, y in [
		(80, 48), (120, 48), (48, 80), (48, 120),
		(152, 80), (152, 120), (80, 152), (120, 152),
	]:
		set_cell(grid, x, y, "r")

	return grid


def main():
	grid = build()
	assert len(grid) == H and all(len(row) == W for row in grid)
	OUT.write_text(HEADER + "\n".join("".join(row) for row in grid) + "\n")
	flat = "".join("".join(row) for row in grid)
	print(f"wrote {OUT} ({W}x{H})")
	for char in "M.:~rCAKTP":
		print(f"  {char!r}: {flat.count(char)}")


if __name__ == "__main__":
	main()
