# Design your shop in Godot

Open **`res://levels/shop/shop_area.tscn`** to design your own room. It is deliberately
blank. Open **`shop_example.tscn`** for a small separate example of floors, walls,
a counter, a rug, and collisions. Both scenes can be run with **F6**; move with WASD.
The preview character uses your game's artwork and size, but has no combat or shop logic.

## How the shop works in a run

After beating any stage (Limbo, Lust, or Wrath's boss) and the 10-second XP grace window,
the player is sent here with their health, coins, level and abilities intact
(`RunState.enter_shop`). The **door** at `ExitSpot` continues the run: stand on it and press
**E** ("[E] Descend to Lust"). After Wrath the door reads "Leave the Hells" and ends the run
at the main menu. Purchases made here are carried into the next stage.

Approach the counter until **[E] Talk to shopkeeper** appears, then press E:

- **Open shop** shows four ability cards, picked completely at random from every rare,
  epic and legendary ability the player can still rank up. Prices: rare **4**, epic **8**,
  legendary **12** coins. Click a card or press **1-4** to buy it. Unaffordable cards
  shake and say how many more coins are needed. Bought cards are stamped **SOLD**; the
  stock is not refilled during the visit. Buying a second rare (or Shotgun vs. Split Gaze)
  asks before replacing the old one. **E**, **Escape** or **LEAVE** closes the shop.
- **Talk to shop keeper** shows a random one-liner from `QUIPS` in `shopkeeper.gd`.

Testing: open `shop_area.tscn` with F6, or press **0** in game and click **Shop room** in the
developer tools. Outside a run the player gets 40 coins to spend and the door returns to the
developer arena. Move `ShopkeeperSpot` to reposition the NPC and `ExitSpot` to move the door.
Checks: `tests/shopkeeper_check.gd` and `tests/shop_flow_check.gd`.

## Room edges and black background

The **gold outline** marks a **22 x 13 tile room (352 x 208 pixels)**, including its walls.
A faint 16-pixel grid is visible inside it in the editor even before you paint anything.
Paint inside the outline: map columns **3 through 24**, rows **2 through 14**.
Put the room's wall art inside that boundary too. The grid, label, and outline disappear
when running the scene. Artwork outside the boundary is covered in black in both views.

The camera stays centered on the whole room instead of following the player. The surrounding
screen is black, including on wider windows. Invisible solid edges keep the player inside
even before you paint walls. Continue using Blockers for furniture and your walls' inner
faces. RoomBounds is locked against accidental dragging in the editor; leave it in place.

## Start painting

The new **Medieval Dev Essentials** source is available on every visual layer using
`shop_tileset.tres`. Select Floor, Furniture, or Decor, open the bottom **TileMap**
panel, and choose **Medieval Dev Essentials** in the source list. Paint individual
tiles, drag-select a whole object, or use its **41 new stamps** in the Patterns tab.
See `MEDIEVAL_PATTERNS.md` for their names and indices. These tiles use the same
16 x 16 grid; add collision on Blockers wherever needed.

1. Open `shop_area.tscn` from Godot's FileSystem dock and switch to **2D**.
2. Select **Floor** in the Scene tree. Open **TileMap** in the bottom panel.
   Use **TileMap** to paint the room; **TileSet** edits the shared tile definitions.
3. In the tile source list choose **Floors**, then click a tile in the atlas.
   Select the paint tool and left-drag on the canvas. Right-click erases.
   Use the rectangle tool to fill a rectangular room. Start around the PlayerSpawn marker;
   fill within the gold 22 by 13 cell outline.
4. Select **Walls**, choose the **Walls** source, and drag-select a vertical group of
   **three tiles** in the atlas. Click on the map to place that entire 16 x 48 wall strip.
   Repeat the middle strip across the top edge; use the appropriate corner strips at its ends.
   The source pack's `Walls/README.md` explains the corner and doorway variants.
5. Select **Rugs**, choose **Carpets**, and drag-select a complete rug to stamp it.
6. Select **Furniture**, choose **Furniture** or **Chairs**, and drag-select the whole
   object in the atlas. Select **Decor** for bottles, signs, shelves, and wall ornaments.
   Placing a chair or rug on a separate layer preserves the floor beneath it.
7. Save with **Ctrl+S**. Press **F6** to run this scene, then use **WASD** to walk around.
   **F5** still runs the normal game. Stop the preview with **F8**.

The map uses a **16 x 16** grid with nearest-neighbor filtering. Leave the TileMapLayer
scale at `(1, 1)` so the artwork matches your existing levels and player.

## Which layer should I use?

| Node | Paint here |
| --- | --- |
| Floor | Base flooring and background |
| Rugs | Carpets on top of flooring |
| Walls | Room walls and exterior trim |
| Furniture | Counters, tables, bookcases, chairs |
| Decor | Items and ornaments over furniture/walls |
| Foreground | Artwork that should always cover the player |
| Blockers | Solid cells that stop the player |

These layers use fixed draw order. Furniture and Decor draw behind the player;
Foreground draws in front. For a tall object, you can place the lower part on Furniture
and the part that should hide the player on Foreground. Automatic walking in front of
and behind whole furniture objects would need per-object Y sorting; it is not configured
for these raw tile pieces.

## Paint solid walls and counters

Select **Blockers**, choose its single pink crossed tile, and paint every cell the player
must not enter. Cover the wall footprint and the bases of solid furniture. Leave paths
and door openings clear. The pink guide is visible while editing and becomes transparent
when you run the scene; its collision stays active on your existing **World** physics layer.
The outer room perimeter already blocks movement; paint the wall's inner footprint as needed.

The visual tiles have no automatic collisions. This lets you reuse the same art as either
a walkable decoration or a solid obstacle. There are no terrain/autotile rules: choose
corners and edges manually, or use stamps.

## Use complete-object stamps

The **Patterns** tab in the TileMap panel contains **136 reusable stamps**, including
wall strips, counters, furniture, doors, a fireplace, and rugs. Select a pattern, then
click on the map to place it. See `PATTERNS.md` for the index-to-name list.

To make your own stamp, paint the arrangement, switch to the selection tool, select it,
copy it with Ctrl+C, and paste it into the Patterns area with Ctrl+V. Patterns belong to
the shared TileSet and can be used on the other visual layers too. Keep the TileMap's
randomization option off when painting complete objects.

## Where the cut assets live

- `shop_tileset.tres`: ready-to-paint TileSet, **790 nonempty 16 x 16 tiles** in ten
  named sources: Floors, Walls, Carpets, Furniture, Chairs, Items, Wall Decor,
  Exterior Border, Background, and Medieval Dev Essentials.
- `res://assets/tiles/shop/cut_tiles/`: individual transparent PNG cuts grouped by
  category. `tile_03_02.png` means atlas column 3, row 2 (counting from zero).
- `cut_tiles/manifest.json`: original sheet and coordinates for every cut.
- `cut_tiles/medieval_dev_essentials/`: **384 new PNG cuts**, plus their own
  `manifest.json`. The original Medieval sheet is preserved; its promotional
  text and mascot are excluded from the tile palette.
- `res://assets/S Frisk - Fantasy Interior Tileset/`: original full sheets, separate
  variants, example images, and the author's readmes.

All smaller S Frisk variant sheets were checked against its nine main sheets: they introduce
no additional 16 x 16 artwork. Blank cells, the color palette, and promotional/example
images are not map tiles. The original sheets remain intact. Godot paints directly
from the atlases, so you do not need to drag hundreds of PNGs into the TileSet editor.

## Mark the future shop's important locations

Move **PlayerSpawn** to where the player should arrive. Move **ShopkeeperSpot** to the
counter and **ExitSpot** onto the painted door: ExitSpot *is* the exit, and E works within
30 pixels of it (`interaction_radius`). Keep the door's own cells on Blockers so the player
stands in front of it rather than inside the wall.

The room uses the real player (`shop_player.tscn`: walk-only, no shooting or rolling) and a
fixed camera. Do not append the shop to `RunState.STAGE_PATHS`, since the stage index also
controls difficulty; the shop is entered and left through `RunState.enter_shop/leave_shop`.
`shop_example.tscn` still uses the movement-only mannequin (`preview_player.gd`).

## Rebuilding and credits

The original archive in Downloads contained the real images; the initial project folder
contained only macOS `._` metadata. The images and readmes were recovered from that archive.

If needed, run the builder from the project root after Godot imports the images:

```powershell
& 'C:/Users/Basem/Downloads/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script res://tools/build_shop_tileset.gd
```

It regenerates the TileSet, patterns, collision resource, PNG cuts, and manifest. It does
**not** overwrite existing map scenes. TileSet-level manual changes would be replaced;
normal painted map layouts are preserved.

To re-add just the Medieval pack while preserving existing TileSet customization, run
`res://tools/add_medieval_shop_tiles.gd` with the same command instead. It adds source 9
and named patterns without replacing the other sources or changing any scene files.
Running it again refreshes this pack's named stamps without duplicating them; other
patterns remain intact.

Credit **S. Frisk — https://sfrisk.itch.io/** in the game. The original license is in the
S Frisk pack's `README.md`; it permits game use and modifications and prohibits redistribution
of the asset pack itself.
The Medieval PNG is a separate pack; the S Frisk license does not describe it.

Godot reference: [Painting TileMaps and using patterns](https://docs.godotengine.org/en/stable/tutorials/2d/using_tilemaps.html).
