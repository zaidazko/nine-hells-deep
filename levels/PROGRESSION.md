# Progression

Maps retain the `WaveController` scene node and script path for compatibility.
There are no numbered waves or wave breaks. The controller continuously rolls
an enemy type per spawn.

## Run order

Nine circles, easiest to hardest (shop between each stage):

Limbo → Lust → Gluttony → Greed → Wrath → Heresy → Violence → Fraud → Treachery

Enemy health scales with `RunState.stage_index` (`1.0 + 0.50 * index`).

## Win modes

`WaveController` supports two win modes (Inspector / map builder):

| Mode | Maps | End condition |
| --- | --- | --- |
| `KILL_TARGET` (default) | Wrath, test map | Reach `kill_target` kills (default 100) |
| `SURVIVE_TIME` | Limbo, Lust, Gluttony, Greed, Heresy, Violence, Fraud, Treachery | Survive `level_duration` seconds (default 300 / 5:00) |

### Kill-target maps

- Two spawn attempts every 0.9 seconds by default; at most 14 living enemies.
- Kill budget: kills + living cannot exceed the target.
- Every 30% of the kill target, that map's stronger types' probabilities multiply
  by 1.5. Common types share the remainder. For a 100-kill map, milestones are
  30, 60, and 90 kills.
- Strong enemies are capped at 80% combined under custom settings.
- HUD: `KILLS x/y` and `ALIVE: n`.

### Survival maps (timed)

- Spawns only in a ring **off-camera** around the player (no on-screen pops).
- Pressure ramps with elapsed time (inspector-tunable). Authored ramps:
  - Limbo alive cap ~20 → 60, interval 1.0s → 0.35s
  - Lust alive cap ~30 → 80, interval 1.0s → 0.1s
  - Gluttony ~25 → 70, interval 1.0s → 0.2s
  - Greed ~28 → 75, interval 1.0s → 0.15s
  - Heresy / Violence ~30 → 80, interval 1.0s → 0.12s
  - Fraud ~32 → 85, interval 1.0s → 0.1s
  - Treachery ~35 → 90, interval 1.0s → 0.08s
  - batch size 2 → 6 on all timed maps
- Composition difficulty uses the same 30/60/90% steps against **time**, not kills
  (each map still uses its own enemy profile).
- At 5:00 spawning stops and the level completes; living enemies remain for the
  post-clear XP gather window, then the stage transition runs through the shop.
- HUD: `TIME M:SS`, `KILLS n`, and `ALIVE: n`.

## Enemy profiles

Each map chooses a `map_tier` profile. Unintroduced enemies are excluded from
random selection. Black Knight remains a boss, with 0% chance in the regular
spawn pool.

| Map | Common starting chances | Strong starting chances |
| --- | --- | --- |
| Limbo | Slime 50, Orc 38, Skeleton Archer 12 | Werebear 4, Orc Rider 4, Hellbat 2 |
| Lust / Gluttony / Greed | Swarmer 35, Skeleton Archer 25, Demoness 22 | Warlock 5, Hellbat 5, Werebear 4 |
| Wrath / Heresy / Violence / Fraud / Treachery | Slime 18, Orc 14, Skeleton Archer 14, Demoness 12, Hellhound 10, Warlock 8, Hellbat 8 | Flame Golem 5, Werebear 6, Orc Rider 5 |

Limbo opens on Slime/Orc only. Skeleton Archers unlock at **1:00**, strongs at **2:00**.
Testing mode halves those delays (0:30 / 1:00).

Weights are relative (normalized at spawn), not literal %.

The basic test map uses Limbo's enemy profile with **kill-target** win mode.
Wrath keeps kill-target + Black Knight gate. New circles temporarily reuse Lust
or Wrath pools until dedicated enemies land. The developer arena keeps manual
access to all implemented enemies, including the boss.

Kills only count from enemies owned by this controller that emit `died`.
Removing an enemy without killing it frees a slot without advancing kill count.
Failed safe-position searches retry on later intervals. Spawns avoid the visible
camera area, water, lava, world geometry, cover, and other enemy bodies.

Completion stops spawning. Timed maps show `LEVEL CLEARED - GATHER XP`, emit
`level_cleared`, and transition after the gather delay. Wrath opens `BossGate`
after a short delay (`THE GATE IS OPEN`); crossing `BossTrigger` seals the gate,
spawns the Black Knight with the boss bar, and `level_cleared` fires on boss death
(`WRATH CONQUERED`).

Run `Godot --headless --path . --script res://tests/progression_check.gd` to
check probabilities, selection, caps, kill accounting, completion, and map HUDs.
