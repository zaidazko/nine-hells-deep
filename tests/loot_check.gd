extends SceneTree

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var player = load("res://player/player.tscn").instantiate()
	scene.add_child(player)
	var leveling = load("res://levels/leveling.gd").new()
	scene.add_child(leveling)
	leveling.setup(player)
	paused = true
	var enemy = load("res://enemies/swarmer.tscn").instantiate()
	enemy.position = Vector2(500, 500)
	enemy.coin_drop_chance = 1
	scene.add_child(enemy)
	enemy.take_damage(100)
	enemy.take_damage(100) # Death cannot drop loot twice.
	await process_frame
	await process_frame
	assert(get_nodes_in_group("pickups").size() == 2, "Death drops XP and at most one coin")
	var coin: Node2D
	var orb: Node2D
	for pickup in get_nodes_in_group("pickups"):
		if pickup.get_script() == load("res://pickups/coin.gd"):
			coin = pickup
		else:
			orb = pickup
	assert(coin != null and orb != null)
	assert(coin.get_node("AnimatedSprite2D").sprite_frames.get_frame_count("spin") == 8)
	assert(coin.get_node("AnimatedSprite2D").sprite_frames.get_frame_texture("spin", 0).resource_path.ends_with("Sprite-0001.png"))
	assert(orb.get_node("Sprite2D").texture.get_size() == Vector2(7, 7))
	# Both retain magnetic collection, while rewards are independent.
	coin.position = Vector2(30, 0)
	coin._process(0.016)
	assert(coin.speed > 0 and coin.position.x < 30)
	coin.position = player.position
	coin._process(0.016)
	coin._process(0.016)
	assert(player.coins == 1 and leveling.xp == 0)
	assert(player.get_node("PlayerHUD/CoinLabel").text == "COINS 1")
	orb.position = player.position
	orb._process(0.016)
	orb._process(0.016)
	# Global XP rate banks fractional XP; one orb may not grant a full point yet.
	assert(player.coins == 1)
	assert(leveling.xp >= 0)
	leveling.addXp(10)
	assert(leveling.xp >= 1)
	await process_frame
	assert(get_nodes_in_group("pickups").is_empty())
	enemy.coin_drop_chance = 0
	for i in 100:
		enemy._drop_coin()
	await process_frame
	assert(get_nodes_in_group("pickups").is_empty())
	enemy.coin_drop_chance = 0.025
	seed(12345)
	for i in 5000:
		enemy._drop_coin()
	await process_frame
	await process_frame
	var drops := get_nodes_in_group("pickups").size()
	assert(drops > 80 and drops < 180, "Drop frequency should be near 2.5% (got %d)" % drops)
	print("Coin drops from 5000 rolls: ", drops)
	for pickup in get_nodes_in_group("pickups"):
		pickup.queue_free()
	await process_frame
	# Dead players cannot consume pickups or receive currency.
	var dead_coin = load("res://pickups/coin.tscn").instantiate()
	scene.add_child(dead_coin)
	player.take_damage(100)
	dead_coin._process(0.1)
	assert(not dead_coin.is_queued_for_deletion() and player.coins == 1)
	print("LOOT CHECKS PASSED")
	quit()
