# XP and coins

- XP uses a 7x7 green orb (`xp_orb.svg`) and awards the enemy's existing XP value.
- Coins reuse all eight frames and the scale of the former XP pickup.
- Each enemy independently rolls a 10% chance to drop one coin on death.
  Coin rolls do not replace or reduce XP drops.
- Both pickups bob and magnetize toward a nearby living player. Each pickup
  awards its value only once. Pausing also pauses pickup movement.
- Coins are counted on the player and shown in the normal and developer HUDs.
  Restarting the level or resetting the testing arena resets the balance.
  Spending, saving currency, and carrying it between maps are not implemented.
- The developer arena still suppresses XP/level-up choices, but permits coin
  drops. Its Clear button removes all ground pickups.

Run `Godot --headless --path . --script res://tests/loot_check.gd` for reward,
magnet, duplicate collection, death, sprite, and drop-frequency checks.
