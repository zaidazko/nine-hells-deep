# Progression

Maps retain the `WaveController` scene node and script path for compatibility.
There are no numbered waves or wave breaks. The controller continuously rolls
an enemy type per spawn.

## Win modes

`WaveController` supports two win modes (Inspector / map builder):

| Mode | Maps | End condition |
| --- | --- | --- |
| `KILL_TARGET` (default) | Wrath, test map | Reach `kill_target` kills (default 100) |
| `SURVIVE_TIME` | **Limbo**, **Lust** | Survive `level_duration` seconds (default 300 / 5:00) |

### Kill-target maps

- Two spawn attempts every 0.9 seconds by default; at most 14 living enemies.
- Kill budget: kills + living cannot exceed the target.
- Every 30% of the kill target, that map's stronger types' probabilities multiply
  by 1.5. Common types share the remainder. For a 100-kill map, milestones are
  30, 60, and 90 kills.
- Strong enemies are capped at 80% combined under custom settings.
- HUD: `KILLS x/y` and `ALIVE: n`.

### Limbo / Lust survival (timed)

- Spawns only in a ring **off-camera** around the player (no on-screen pops).
- Pressure ramps with elapsed time (inspector-tunable):
  - Limbo alive cap ~20 → 60, interval 1.0s → 0.35s
  - Lust alive cap ~30 → 80, interval 1.0s → 0.1s
  - batch size 2 → 6 on both
- Composition difficulty uses the same 30/60/90% steps against **time**, not kills
  (each map still uses its own enemy profile).
- At 5:00 spawning stops. Other enemies are cleared and the circle boss
  spawns (Limbo: Greatsword Skeleton, Lust: Minotaur). After that boss,
  spare or kill, then the shop. Wrath is still kill-target, then the gate,
  then the Black Knight.
- HUD: `TIME M:SS`, `KILLS n`, and `ALIVE: n`.

## Enemy profiles

Each map chooses a `map_tier` profile. Unintroduced enemies are excluded from
random selection. Black Knight remains a boss, with 0% chance in the regular
spawn pool.

| Map | Common starting chances | Strong starting chances |
| --- | --- | --- |
| Limbo | Slime 50, Orc 38, Skeleton Archer 12 | Werebear 4, Orc Rider 4, Hellbat 2 |
| Lust | Swarmer 35, Skeleton Archer 25, Demoness 22 | Warlock 5, Hellbat 5, Werebear 4 |
| Wrath | Slime 18, Orc 14, Skeleton Archer 14, Demoness 12, Hellhound 10, Warlock 8, Hellbat 8 | Flame Golem 5, Werebear 6, Orc Rider 5 |

Limbo opens on Slime/Orc only. Skeleton Archers unlock at **1:00**, strongs at **2:00**.
Testing mode halves those delays (0:30 / 1:00).

Weights are relative (normalized at spawn), not literal %.

The basic test map uses Limbo's enemy profile with **kill-target** win mode.
Wrath keeps kill-target for now. The developer arena keeps manual access to all
implemented enemies, including the boss.

Kills only count from enemies owned by this controller that emit `died`.
Removing an enemy without killing it frees a slot without advancing kill count.
Failed safe-position searches retry on later intervals. Spawns avoid the visible
camera area, water, lava, world geometry, cover, and other enemy bodies.

Completion stops spawning. Limbo/Lust show `THE CIRCLE ANSWERS`, then spawn
their boss. Wrath opens `BossGate` after a short delay (`THE GATE IS OPEN`);
crossing `BossTrigger` seals the gate, clears leftover enemies, and spawns the
Black Knight. Boss death opens the spare/kill screen (`WRATH CONQUERED` on the
knight). Limbo and Lust then go to the shop. Wrath goes to the ending.

Run `Godot --headless --path . --script res://tests/progression_check.gd` to
check probabilities, selection, caps, kill accounting, completion, and map HUDs.

## Cursed chests

Each combat map scatters 3 chests (gold blips on the minimap). Walk up and press E.

The chest offers 3 boons. Every boon is a strong buff with a downside, and each card can be rerolled once (Z/X/C or the button). A reroll will not show a card already on the table, or one you already passed on in that chest. The 4th option, Spark, is +30 XP and +40% move speed / +25% fire rate for 30s with no curse.

| Boon | Buff | Curse |
| --- | --- | --- |
| Second Eye | spare eyeball shoots the nearest enemy | fire rate -35% |
| Fire Pact | roll leaves a fire trail | the trail burns you if you walk back into it |
| Styx Bargain | walk on water and lava | -1 max hp, -12% move speed |
| Glass Soul | double damage dealt | double damage taken |
| Reckless Hands | fire rate +40% | roll cooldown +50% |
| Ashen Leap | roll distance +40% | move speed -18% |
| Cracked Ankle | move speed +25% | roll distance -30% |
| Coin Hunger | coins are worth double | half xp |
| Crowded Barrel | one extra shot per volley | all damage -30% |
| Blood Toll | damage +25% | lose 1 hp every 8s, stops at 1 |

Fire Pact's flames stretch with roll distance. Leaper and Ashen Leap make them longer. Cracked Ankle makes them shorter. Roll cooldown does not change the flames.

Boons carry across the shop. Spark's timer does too, and it keeps counting in the shop.
The chest itself is flat rectangles for now. Artist to replace.

## Circle bosses

Spawned by the level, not the wave pool. Other enemies are cleared so the fight is readable. Each one telegraphs, then cycles three attacks. They enrage on their own at half hp.

| Circle | Boss | HP | Attacks |
| --- | --- | --- | --- |
| Limbo | Greatsword Skeleton | 420 | cone swing, ring of bullets, summons up to 4 skeleton archers |
| Lust | Minotaur | 780 | charge, spiral of orbs, stomp |
| Wrath | Black Knight | 4800 | unchanged (lunge, arc, slam) |

Sprites are the Tiny RPG packs already in the repo. No new art.

After the boss dies the run pauses. Spare is +2 karma and 1 of 3 defensive cards. Kill is -3 karma and 1 of 3 epic/legendary cards (not Blood Regen or Second Chance). The number is hidden.

Karma starts at 0 and resets with the run.

| Karma | Next boss |
| --- | --- |
| -2 or higher | normal |
| -3 to -5 | 1.25x hp, shorter recover |
| below -5 | 1.45x hp, shorter recover, starts enraged |

One kill makes the next boss the middle tier. Two kills makes Wrath the last tier (4800 * 1.45). The knight is not doubled.

## Endings

After the Wrath choice, no shop. Heaven if spares outnumber kills, otherwise King of Hell, then the main menu.

## Safe room

The shop places a bench (existing furniture tile). E once per visit heals half the missing hp. Karma +4 or higher (two spares) also offers one free defensive card.

## Death

Normal mode: death or the pause-menu restart sends you to Limbo with a fresh build. Testing mode reloads the circle you were on.

## Orbiting Knives

Common, five ranks: 1 knife, 2 knives, 2 knives at +20% damage, 3 knives at +30% damage, 4 knives at +40% damage and a faster spin. It survives the shop snapshot. The shop itself does not spawn the knives.
