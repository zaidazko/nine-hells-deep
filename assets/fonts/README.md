# Pixel-perfect UI fonts

The game renders into a 448 x 252 base viewport and uses nearest filtering and
integer window scaling. Keep these settings for both windowed and fullscreen
play. The existing `expand` aspect mode is retained: wider/taller windows can
expose more logical canvas area. `UiFonts` sets a 448 x 252 minimum window size
so the OS cannot force a fractional downscale below the base viewport.

## Native sizes

These sizes are **font EM sizes**, not capital-letter heights. Measurements are
from the bundled files, not a similarly named font or a newer upstream release.

| Font | Native grid | Recommended sizes | Evidence |
| --- | --- | --- | --- |
| Press Start 2P | 8 px | 8, 16, 24, 32 | 1000 units/em, 125-unit grid; `press_start_2p/FONTLOG.txt` specifies multiples of 8. |
| Silkscreen Regular | 8 px | 8, 16, 24, 32 | 1000 units/em, 125-unit stems/advances; the author's recommended 8-unit grid. |
| Tiny5, default variable axes | 8 px | 8, 16, 24, 32 | 1024 units/em, 128-unit grid. Its capitals are 5 pixels high at 8px; 10px is not a native size. |
| `tiny_3x5.fnt` | 6 px | 6, 12, 18, 24 | Explicit BMFont size/line height 6, with 3 x 5 visible glyphs. |
| Pixelify Sans bitmap | 10 px bake | 10, 20, 30, 40 | The bundled regular TTF has irregular outline coordinates, not an exact practical pixel grid. The 574-glyph bitmap freezes a 10px rasterization. |

Pixelify's source TTF remains unchanged and licensed alongside the generated
`hud_candidates/pixelifysans/pixelify_10.fnt` and `.png`. It is no longer used
directly in the runtime font selector. Bake it again with:

```powershell
& 'C:/Users/Basem/Downloads/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tools/bake_pixelify_font.gd
```

The `.fnt.import` files use `scaling_mode=1` (integer-only bitmap scaling).
Godot imports each bitmap atlas into the font itself; the adjacent PNG importer
is consequently `skip`. Do not enable mipmaps or filtering on those atlases.

## Applying fonts

`ui/pixel_fonts.gd` is the shared grid policy. Sizes snap to the nearest positive
native multiple; halfway cases round up. `autoload/ui_fonts.gd` applies the
selected font and the corresponding size together. The original design size is
stored on each control, so repeated font switching cannot accumulate size drift.

For code-built text, call `UiFonts.apply_text_font(control, design_size)`. For
an entire selectable-font menu, call `UiFonts.register_themed_root(root)` after
building its children. Newly added dynamic text should use the helper as well.
It covers Label, Button (including OptionButton popups), LineEdit/SpinBox,
TextEdit and RichTextLabel base styles. If adding RichTextLabel BBCode with
explicit font sizes, use native multiples there too. Do not simulate italic or
bold by transforming a pixel font; provide a separately checked pixel face.

The project default and shared menu theme supply the selected menu font. Shop
conversation/exit prompts use their own Tiny5 theme at 8px; shop ability cards
still follow the menu font selection. Fixed HUD/boss counters use the 6px bitmap.

TrueType imports disable antialiasing, auto-hinting, hinting, subpixel positioning,
MSDF and mipmaps, with oversampling 1.0. Fractional glyph advance remainders and
system-font fallback are disabled. The runtime repeats these settings only for
dynamic fonts: changing rasterizer properties on a bitmap FontFile can clear its
irreplaceable glyph cache.

Control snapping and 2D transform snapping align layout and motion to viewport
pixels; custom button-shadow drawing rounds its origin explicitly. Text-bearing
controls stay at scale (1, 1) and zero rotation. Card purchase feedback retains
its flash and the stats panel retains its fade, without fractional text scaling.
Damage-number positions are rounded, and sold stamps are no longer rotated.

## Verification and trade-offs

`tests/pixel_fonts_check.gd` checks all four menu fonts, switches fonts on live
menus, verifies every ability description/rank in shop and level-up cards, checks
all shop dialogue, HUD, boss/damage text, controls/intro, stats, pause and menu
layouts, and rejects invalid font sizes or inherited text transforms. With a
rendering display it also compares native/2x sample rasters byte-for-byte against
nearest scaling, checks glyph alpha is binary, captures screens, and exercises
448x252, 896x504, 1000x700 and 1344x756 windows. Append `-- --fullscreen` to test
fullscreen and restoration to windowed mode. Captures go to `.godot/font_checks/`.
Tests change font choices in memory without saving user preferences.

Verified with the installed Godot 4.7.2 on Direct3D 12 / Forward+ and OpenGL
Compatibility. The main-menu, shopkeeper, stats-panel and roll-HUD regression
checks also pass. Stage preview bounds account for the selected font's line
height while retaining the existing card sizes.

```powershell
& 'C:/Users/Basem/Downloads/Godot_v4.7.2-stable_win64_console.exe' --path . --rendering-method gl_compatibility --script res://tests/pixel_fonts_check.gd -- --fullscreen
```

The font preview tool now uses each face's native and 2x sizes, not arbitrary
10px/16px samples. Existing colors, UI artwork, camera settings and base viewport
are preserved. Some text sizes necessarily change: Tiny5 10px becomes 8px,
Press Start's 18px main heading becomes 16px, and 12px HUD/intro headings become
16px. Long HUD messages wrap to stay inside the screen and above unlock messages.
Fractional window downscaling, skew/rotation, and arbitrary type sizes cannot
retain identical pixel shapes. Unsupported characters now show missing-glyph
boxes instead of silently mixing in a smooth system font. Future translations
need explicit pixel-font coverage checks.

References: [Godot FontFile](https://docs.godotengine.org/en/stable/classes/class_fontfile.html),
[Godot multiple resolutions](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html),
[Silkscreen author guidance](https://kottke.org/plus/type/silkscreen/),
[Tiny5 source](https://github.com/Gissio/font_Tiny5).
