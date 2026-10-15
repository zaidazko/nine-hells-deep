"""Builds a 3x5 pixel bitmap font for small HUD text.

Press Start 2P can't go below 8px and stay crisp at our 320x180 viewport, so
counters and bar numbers use this instead. Writes an AngelCode BMFont (.fnt),
which Godot imports directly as a font.

Run from the project root:
    python3 tools/make_tiny_font.py
"""

from PIL import Image

OUTPUT_DIR = "assets/fonts/tiny"
NAME = "tiny_3x5"
GLYPH_W, GLYPH_H = 3, 5
CELL_W, CELL_H = GLYPH_W + 1, GLYPH_H + 1

GLYPHS = {
    "0": ["###", "#.#", "#.#", "#.#", "###"],
    "1": [".#.", "##.", ".#.", ".#.", "###"],
    "2": ["###", "..#", "###", "#..", "###"],
    "3": ["###", "..#", ".##", "..#", "###"],
    "4": ["#.#", "#.#", "###", "..#", "..#"],
    "5": ["###", "#..", "###", "..#", "###"],
    "6": ["###", "#..", "###", "#.#", "###"],
    "7": ["###", "..#", ".#.", ".#.", ".#."],
    "8": ["###", "#.#", "###", "#.#", "###"],
    "9": ["###", "#.#", "###", "..#", "###"],
    "A": [".#.", "#.#", "###", "#.#", "#.#"],
    "B": ["##.", "#.#", "##.", "#.#", "##."],
    "C": [".##", "#..", "#..", "#..", ".##"],
    "D": ["##.", "#.#", "#.#", "#.#", "##."],
    "E": ["###", "#..", "##.", "#..", "###"],
    "F": ["###", "#..", "##.", "#..", "#.."],
    "G": [".##", "#..", "#.#", "#.#", ".##"],
    "H": ["#.#", "#.#", "###", "#.#", "#.#"],
    "I": ["###", ".#.", ".#.", ".#.", "###"],
    "J": ["..#", "..#", "..#", "#.#", ".#."],
    "K": ["#.#", "#.#", "##.", "#.#", "#.#"],
    "L": ["#..", "#..", "#..", "#..", "###"],
    "M": ["#.#", "###", "###", "#.#", "#.#"],
    "N": ["##.", "#.#", "#.#", "#.#", "#.#"],
    "O": [".#.", "#.#", "#.#", "#.#", ".#."],
    "P": ["##.", "#.#", "##.", "#..", "#.."],
    "Q": [".#.", "#.#", "#.#", "##.", ".##"],
    "R": ["##.", "#.#", "##.", "#.#", "#.#"],
    "S": [".##", "#..", ".#.", "..#", "##."],
    "T": ["###", ".#.", ".#.", ".#.", ".#."],
    "U": ["#.#", "#.#", "#.#", "#.#", "###"],
    "V": ["#.#", "#.#", "#.#", "#.#", ".#."],
    "W": ["#.#", "#.#", "###", "###", "#.#"],
    "X": ["#.#", "#.#", ".#.", "#.#", "#.#"],
    "Y": ["#.#", "#.#", ".#.", ".#.", ".#."],
    "Z": ["###", "..#", ".#.", "#..", "###"],
    "/": ["..#", "..#", ".#.", "#..", "#.."],
    ":": ["...", ".#.", "...", ".#.", "..."],
    "-": ["...", "...", "###", "...", "..."],
    "!": [".#.", ".#.", ".#.", "...", ".#."],
    ".": ["...", "...", "...", "...", ".#."],
    " ": ["...", "...", "...", "...", "..."],
}


def main() -> None:
    chars = list(GLYPHS)
    sheet = Image.new("RGBA", (CELL_W * len(chars), CELL_H), (0, 0, 0, 0))
    entries = []
    for index, char in enumerate(chars):
        x0 = index * CELL_W
        for y, row in enumerate(GLYPHS[char]):
            for x, pixel in enumerate(row):
                if pixel == "#":
                    sheet.putpixel((x0 + x, y), (255, 255, 255, 255))
        codes = [ord(char)]
        if char.isalpha():
            codes.append(ord(char.lower()))
        for code in codes:
            entries.append(
                f"char id={code} x={x0} y=0 width={GLYPH_W} height={GLYPH_H} "
                f"xoffset=0 yoffset=0 xadvance={CELL_W} page=0 chnl=15"
            )

    sheet.save(f"{OUTPUT_DIR}/{NAME}.png")
    lines = [
        f'info face="{NAME}" size={CELL_H} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0',
        f"common lineHeight={CELL_H} base={GLYPH_H} scaleW={sheet.width} scaleH={sheet.height} pages=1 packed=0",
        f'page id=0 file="{NAME}.png"',
        f"chars count={len(entries)}",
        *entries,
    ]
    with open(f"{OUTPUT_DIR}/{NAME}.fnt", "w") as file:
        file.write("\n".join(lines) + "\n")
    print(f"wrote {OUTPUT_DIR}/{NAME}.fnt ({len(entries)} glyphs)")


if __name__ == "__main__":
    main()
