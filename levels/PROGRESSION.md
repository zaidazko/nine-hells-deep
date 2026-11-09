# Kill-target progression

Maps retain the `WaveController` scene node and script path for compatibility,
but there are no numbered waves or wave breaks. The controller continuously
rolls an enemy type per spawn until the player reaches the map's kill target.

Defaults (editable on each map's controller in the Inspector):

- 100 kills; two spawn attempts every 0.9 seconds; at most 14 living enemies.
- Each map chooses a `map_tier` profile. Unintroduced enemies are excluded from
  random selection.
- Every 30% of the kill target, that map's stronger types' actual probabilities
  multiply by 1.5. Common types share the remainder in their original proportions.
  For a 100-kill map, milestones are 30, 60, and 90 kills.
- Strong enemies are capped at 80% combined under custom settings.
- Black Knight remains a boss, with 0% chance in the regular spawn pool.

| Map | Common starting chances | Strong starting chances |
| --- | --- | --- |
| Limbo | Swarmer 80% | Demoness 10%, Hellhound 10% |
| Lust | Swarmer 40%, Demoness 25%, Hellhound 20% | Warlock 8%, Hellbat 7% |
| Wrath | Swarmer 30%, Demoness 22%, Hellhound 20%, Warlock 12%, Hellbat 11% | Flame Golem 5% |

The basic test map uses Limbo's profile. Lust and Wrath explicitly select their
profiles in both the saved scenes and map generators. The developer arena keeps
manual access to all implemented enemies, including the boss. The old Chort test
enemy has been removed; `enemy.gd` remains the shared base for the other enemies.

Kills only count from enemies owned by this controller that emit `died`.
Removing an enemy without killing it frees a slot without advancing progress.
The number of kills plus living enemies cannot exceed the target, so reaching
the target leaves no remaining enemies from this encounter. Failed safe-position
searches retry on later intervals. Spawns avoid the visible camera area, water,
lava, world geometry, cover, and other enemy bodies.

The temporary probability HUD has been removed. The HUD retains kill progress,
living-enemy count, and coins. Probabilities remain available through
`spawn_chances()` for testing and balancing.

Completion stops spawning, displays `LEVEL CLEARED`, and emits `level_cleared`
on the map. No portal or scene transition is implemented. The former automatic
Wrath boss-gate flow is no longer connected to progression.

Run `Godot --headless --path . --script res://tests/progression_check.gd` to
check probabilities, selection, caps, kill accounting, completion, and map HUDs.
