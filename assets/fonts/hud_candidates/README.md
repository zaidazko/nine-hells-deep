# HUD font candidates

The shopkeeper interaction UI and developer tools HUD now use **Press Start 2P**,
the same font as the intro cutscene, via `res://assets/fonts/press_start_2p/menu_theme.tres`.
Body text is 8px and the shopkeeper heading is 16px. The three downloaded candidates
remain available for comparison; Tiny5 is no longer selected for these interfaces.
The main gameplay HUD is unchanged.

| Choice | Font file | Official source |
| --- | --- | --- |
| 1. Silkscreen | `silkscreen/Silkscreen-Regular.ttf` | https://github.com/google/fonts/tree/main/ofl/silkscreen |
| 2. Pixelify Sans | `pixelifysans/PixelifySans.ttf` | https://github.com/google/fonts/tree/main/ofl/pixelifysans |
| 3. Tiny5 | `tiny5/Tiny5.ttf` | https://github.com/google/fonts/tree/main/ofl/tiny5 |

Each folder includes the original SIL Open Font License (OFL.txt). Preserve these
licenses with the fonts when distributing the game. Binary files are unchanged;
the two variable-font filenames have been shortened for easier use in Godot.
`sources.json` records the download URLs and SHA-256 hashes.

Preview: `res://docs/font_preview/hud_fonts_comparison.png`.
The preview uses Godot's font renderer with antialiasing, hinting, and subpixel
positioning disabled. All three use the same 16px and 10px samples. The 448 x 252
native image is enlarged 3x with nearest-neighbor scaling, matching the project's
default window scale. This does not alter project-wide font settings or the HUD.

The renderer can be rerun from the project root (a rendering display is required):

```powershell
& 'C:/Users/Basem/Downloads/Godot_v4.7.2-stable_win64_console.exe' --path . --rendering-method gl_compatibility --script res://tools/render_hud_font_preview.gd
```
