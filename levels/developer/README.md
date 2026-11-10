# Developer arena

Press **0** (or numpad 0) from any scene to enter. This replaces the current run.
Press **0** again to return to the main menu.

- Click **Shop room** near the top of the tools menu to visit your painted shop.
  Walk up to the necromancer's counter and press **E** for the interaction popup.
  **Open shop** and **Talk to shop keeper** are placeholders. E / Escape closes it.
  Press **0** from the shop to return to the developer arena and its tools.

- **Tab / Escape**: open or close the tools menu; combat pauses while it is open.
- **1–9**: spawn the first nine entries in `ENEMIES` (Swarmer, Slime, Orc, Skeleton Archer, Demoness, Hellhound, Warlock, Hellbat, Werebear). Remaining types (Orc Rider, Flame Golem, Black Knight, Greatsword Skeleton, Minotaur) spawn from the tools menu.

Black Knight, Greatsword Skeleton and Minotaur are manual-only in here. They are not in the random spawn pool.
- **C**: clear enemies and projectiles.
- The menu can spawn batches of 1–30 enemies, heal, toggle invincibility or
  orbiting knives, and apply each upgrade one rank at a time.
- Reset arena restores the default player, removes upgrades and enemies, and
  leaves damage enabled. Use it to respawn after dying.

Damage is enabled by default. The health bar and HP count stay visible during
combat and update on damage, healing, regeneration, and health upgrades.
Invincibility can still be enabled from the tools menu.

The arena uses a generated 100 × 100 dark-gray TileMapLayer with subtle grid lines
and boundary walls. No wave progression or XP selection runs here.

Add future enemy scenes to `ENEMIES` in `developer_arena.gd`. Upgrade buttons
automatically follow the upgrade catalog in `levels/leveling.gd` and use its
normal application logic. The testing player subclass keeps invincibility
isolated from normal gameplay.

Smoke check:
`Godot --headless --path . --script res://tests/developer_arena_check.gd`
