# Developer arena

Press **0** (or numpad 0) from any scene to enter. This replaces the current run.
Press **0** again to return to the main menu.

- Click **Shop room** near the top of the tools menu to visit your painted shop.
  Walk up to the necromancer's counter and press **E** for the interaction popup.
  **Open shop** and **Talk to shop keeper** are placeholders. E / Escape closes it.
  Press **0** from the shop to return to the developer arena and its tools.

- **Tab / Escape**: open or close the tools menu; combat pauses while it is open.
- **1–9**: spawn the first nine entries in `ENEMIES` (Swarmer, Slime, Orc, Skeleton Archer, Demoness, Hellhound, Warlock, Hellbat, Werebear). Remaining types (Orc Rider, Flame Golem, Black Knight) spawn from the tools menu.

Black Knight is available only for manual testing; it is excluded from level spawning.
Black Knight A and B are also available from the tools menu. B has 3,360 HP,
movement speed 60, and the same sprite scale as A. He keeps his distance and
cycles through a traveling ground rupture, three rapid waves of five fireballs,
and a slowly sweeping fire laser that flashes a warning above or below the player
before holding his firing pose for two seconds. His ground wave raises a wall of
brown stone spikes that stays for 3.5 seconds, then sinks into the ground. The
player must roll through it; normal movement is blocked until the sinking begins.
Walls block the wave and laser.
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
