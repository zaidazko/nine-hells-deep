extends Node2D

# Add new enemy scenes here; upgrade buttons follow leveling.gd automatically.
const ENEMIES := {
	"Swarmer": preload("res://enemies/swarmer.tscn"),
	"Slime": preload("res://enemies/slime.tscn"),
	"Orc": preload("res://enemies/orc.tscn"),
	"Skeleton Archer": preload("res://enemies/skeleton_archer.tscn"),
	"Demoness": preload("res://enemies/demoness.tscn"),
	"Demoness_A": preload("res://enemies/demoness_a.tscn"),
	"Hellhound": preload("res://enemies/hellhound.tscn"),
	"Warlock": preload("res://enemies/warlock.tscn"),
	"Hellbat": preload("res://enemies/hellbat.tscn"),
	"Werebear": preload("res://enemies/werebear.tscn"),
	"Werewolf": preload("res://enemies/werewolf.tscn"),
	"Greatsword Skeleton": preload("res://enemies/greatsword_skeleton.tscn"),
	"Armored Skeleton": preload("res://enemies/armored_skeleton.tscn"),
	"Elite Orc": preload("res://enemies/elite_orc.tscn"),
	"Skeleton": preload("res://enemies/skeleton.tscn"),
	"Bat": preload("res://enemies/bat.tscn"),
	"Orc Rider": preload("res://enemies/orc_rider_boss.tscn"),
	"Flame Golem": preload("res://enemies/flame_golem.tscn"),
	"Black Knight": preload("res://enemies/black_knight.tscn"),
	"Black Knight Elite": preload("res://enemies/black_knight_elite.tscn"),
	"Black Knight A": preload("res://enemies/black_knight_a.tscn"),
	"Black Knight B": preload("res://enemies/black_knight_b.tscn"),
}
const PLAYER := preload("res://player/player.tscn")
const TEST_PLAYER := preload("res://levels/developer/testing_player.gd")
const LEVELING := preload("res://levels/leveling.gd")
const LEVEL_UP_UI := preload("res://ui/level_up_ui.gd")
const KNIVES := preload("res://abilities/orbiting_knives.gd")
const HALF_SIZE := 1600
const UI_THEME := preload("res://assets/fonts/hud_candidates/tiny5/tiny5_ui_theme.tres")
## Match wave_controller / stage builds so lab foes aren't 5x main-game speed.
const ENEMY_SPEED_MULTIPLIER := 0.2

var player: CharacterBody2D
var leveling: Node
var level_up_ui: Node
var menu: PanelContainer
var status: Label
var enemy_choice: OptionButton
var spawn_count: SpinBox
var knives: Node2D
var upgrade_buttons := {}
var health_label: Label
var health_bar: ProgressBar
var coin_label: Label


func _ready() -> void:
	music.stop(0.0)
	_build_floor()
	player = PLAYER.instantiate()
	player.set_script(TEST_PLAYER)
	# Keep ability cooldown slots; lab supplies its own HP / death chrome.
	var hud := player.get_node("PlayerHUD")
	if hud.has_method("set_lab_mode"):
		hud.call("set_lab_mode", true)
	add_child(player)
	var camera := player.get_node("Camera2D") as Camera2D
	camera.limit_left = -HALF_SIZE
	camera.limit_top = -HALF_SIZE
	camera.limit_right = HALF_SIZE
	camera.limit_bottom = HALF_SIZE
	leveling = LEVELING.new()
	add_child(leveling)
	leveling.setup(player)
	# No XP drops or random upgrade popups in the lab — use the Level up tool instead.
	leveling.remove_from_group("leveling")
	level_up_ui = LEVEL_UP_UI.new()
	add_child(level_up_ui)
	level_up_ui.bind(leveling)
	leveling.levelUpDone.connect(_on_level_up_done)
	knives = KNIVES.new()
	player.add_child(knives)
	_build_menu()
	player.died.connect(func():
		menu.show()
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		status.text = "Player defeated. Reset arena to respawn."
	)
	add_child(preload("res://ui/crosshair.tscn").instantiate())
	toggle_menu()


func _build_floor() -> void:
	var image := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.18, 0.18, 0.2, 1.0))
	for i in 32:
		image.set_pixel(i, 0, Color(0.24, 0.24, 0.27, 1.0))
		image.set_pixel(0, i, Color(0.24, 0.24, 0.27, 1.0))
	var atlas := TileSetAtlasSource.new()
	atlas.texture = ImageTexture.create_from_image(image)
	atlas.texture_region_size = Vector2i(32, 32)
	atlas.create_tile(Vector2i.ZERO)
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(32, 32)
	tiles.add_source(atlas, 0)
	var floor_layer := TileMapLayer.new()
	floor_layer.name = "WhiteTileMap"
	floor_layer.tile_set = tiles
	floor_layer.z_index = -10
	for x in range(-50, 50):
		for y in range(-50, 50):
			floor_layer.set_cell(Vector2i(x, y), 0, Vector2i.ZERO)
	add_child(floor_layer)
	for side in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		var wall := StaticBody2D.new()
		wall.position = side * (HALF_SIZE + 16)
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(32, HALF_SIZE * 2 + 64) if side.x else Vector2(HALF_SIZE * 2 + 64, 32)
		shape.shape = rectangle
		wall.add_child(shape)
		add_child(wall)


func _build_menu() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 20
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)
	var hint := Label.new()
	hint.text = "DEV LAB | Tab: tools | L: level up | 1-9: spawn | C: clear CDs | 0: exit"
	hint.theme = UI_THEME
	hint.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	hint.position = Vector2(4, 2)
	ui.add_child(hint)
	UiFonts.register_themed_root(hint)
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(4, 14)
	health_bar.size = Vector2(90, 9)
	health_bar.show_percentage = false
	health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(health_bar)
	health_label = Label.new()
	health_label.position = Vector2(100, 12)
	health_label.theme = UI_THEME
	health_label.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	ui.add_child(health_label)
	player.health_changed.connect(_update_health)
	_update_health(player.current_health, player.max_health)
	var coin_icon := TextureRect.new()
	coin_icon.position = Vector2(198, 11)
	coin_icon.size = Vector2(8, 8)
	coin_icon.texture = preload("res://pickups/coin_icon.tres")
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(coin_icon)
	coin_label = Label.new()
	coin_label.position = Vector2(210, 12)
	coin_label.theme = UI_THEME
	coin_label.add_theme_color_override("font_color", Color(1.0, 0.83, 0.25))
	coin_label.text = "COINS 0"
	ui.add_child(coin_label)
	player.coins_changed.connect(func(total: int): coin_label.text = "COINS %d" % total)
	menu = PanelContainer.new()
	menu.position = Vector2(10, 28)
	menu.size = Vector2(300, 142)
	menu.theme = UI_THEME
	var menu_style := StyleBoxEmpty.new()
	menu_style.set_content_margin_all(10)
	menu.add_theme_stylebox_override("panel", menu_style)
	preload("res://ui/menu_frame.gd").apply(menu)
	ui.add_child(menu)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu.add_child(scroll)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	status = Label.new()
	status.text = "Tools paused | Damage enabled"
	rows.add_child(status)
	var shop_button := _button(rows, "Shop room", DeveloperMode.open_shop)
	shop_button.name = "ShopRoomButton"
	var spawn_row := HBoxContainer.new()
	rows.add_child(spawn_row)
	enemy_choice = OptionButton.new()
	for enemy_name in ENEMIES:
		enemy_choice.add_item(enemy_name)
	spawn_row.add_child(enemy_choice)
	spawn_count = SpinBox.new()
	spawn_count.min_value = 1
	spawn_count.max_value = 30
	spawn_count.value = 1
	spawn_row.add_child(spawn_count)
	_button(spawn_row, "Spawn", func():
		spawn_enemy(enemy_choice.selected, int(spawn_count.value), player.position + Vector2(90, 0))
	)
	var actions := HBoxContainer.new()
	rows.add_child(actions)
	_button(actions, "Clear", clear_arena)
	_button(actions, "Clear CDs", clear_cooldowns)
	_button(actions, "Heal", func():
		if player.current_health > 0:
			player.current_health = player.max_health
			player.health_changed.emit(player.current_health, player.max_health)
			status.text = "Health restored: %d" % player.max_health
	)
	var level_up_button := _button(actions, "Level up", force_level_up)
	level_up_button.name = "LevelUpButton"
	_button(actions, "Reset arena", func():
		get_tree().paused = false
		get_tree().reload_current_scene.call_deferred()
	)
	_button(actions, "Resume", toggle_menu)
	var god := CheckButton.new()
	god.text = "Invincibility"
	god.button_pressed = player.god_mode
	god.toggled.connect(func(enabled: bool): player.god_mode = enabled)
	rows.add_child(god)
	var orbit := CheckButton.new()
	orbit.text = "Orbiting knives (3)"
	orbit.toggled.connect(func(enabled: bool): knives.setStats(3 if enabled else 0, 3.0, 3.5))
	rows.add_child(orbit)
	for id in LEVELING.upgrades:
		var button := _button(rows, "", _upgrade.bind(id))
		upgrade_buttons[id] = button
		_update_upgrade_button(id)
	var note := Label.new()
	note.text = "1 Swarmer / 2 Demoness / 3 Knight\n4 Golem / 5 Hellhound / 6 Warlock / 7 Hellbat\nWASD move / mouse aim (auto-fire) / RMB rare ability / Space roll\nOne rare at a time. Reset clears upgrades. Entering lab ends the current run."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_child(note)
	for control: Control in [menu, health_label, coin_label]:
		UiFonts.register_themed_root(control)
	menu.hide()


func _button(parent: Node, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _update_health(current: float, maximum: float) -> void:
	health_bar.max_value = maximum
	health_bar.value = current
	health_label.text = "HP %d / %d" % [ceili(current), ceili(maximum)]


func _upgrade(id: String) -> void:
	if not leveling.isAvailable(id):
		return
	var replaced := ""
	if leveling.upgrades[id].rarity == "rare":
		replaced = leveling.get_owned_rare()
		if replaced == id:
			replaced = ""
	leveling.grant(id)
	_update_upgrade_button(id)
	if replaced != "":
		_update_upgrade_button(replaced)


func force_level_up() -> void:
	if player.current_health <= 0.0:
		return
	if leveling.choosing:
		status.text = "Finish the open level-up first."
		return
	var any_open := false
	for id in LEVELING.upgrades:
		if leveling.isAvailable(id):
			any_open = true
			break
	if not any_open:
		status.text = "Every upgrade is already maxed."
		return
	# Hide tools so the real level-up picker owns the screen.
	menu.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	leveling.level += 1
	leveling.pendingLevelUps += 1
	leveling.offerChoices()
	if not leveling.choosing:
		status.text = "No upgrades left to offer."
		menu.show()
		return
	status.text = "Level up offered. Pick a card."


func _on_level_up_done() -> void:
	_refresh_upgrade_buttons()
	status.text = "Level %d | pick another with Level up, or Tab for tools." % leveling.level


func _refresh_upgrade_buttons() -> void:
	for id in upgrade_buttons:
		_update_upgrade_button(id)


func _update_upgrade_button(id: String) -> void:
	var data: Dictionary = LEVELING.upgrades[id]
	var current: int = leveling.upgradeLevels.get(id, 0)
	var cap: int = LEVELING.max_rank(id)
	var shown := LEVELING.display_name_for(id, maxi(current, 1)) if current > 0 else str(data.name)
	var button: Button = upgrade_buttons[id]
	button.text = "%s  %d/%d  [+]" % [shown, current, cap]
	button.disabled = current == cap


func toggle_menu() -> void:
	if player.current_health <= 0:
		return
	# Don't bury an open level-up picker under the tools panel.
	if leveling != null and leveling.choosing and not menu.visible:
		return
	menu.visible = not menu.visible
	get_tree().paused = menu.visible or (leveling != null and leveling.choosing)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if menu.visible or (leveling != null and leveling.choosing) else Input.MOUSE_MODE_HIDDEN
	if menu.visible:
		status.text = "Paused | HP %d/%d | Enemies %d" % [player.current_health, player.max_health, get_tree().get_nodes_in_group("enemies").size()]
	else:
		get_viewport().gui_release_focus()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# Keys 1-9 spawn the first nine ENEMIES entries; the rest use the menu.
	if event.keycode >= KEY_1 and event.keycode <= KEY_9:
		spawn_enemy(event.keycode - KEY_1, 1, get_global_mouse_position())
	elif event.keycode == KEY_C:
		clear_cooldowns()
	elif event.keycode == KEY_L:
		force_level_up()


func spawn_enemy(index: int, count: int, at: Vector2) -> void:
	const GLOBAL_MAX := 300
	var packed: PackedScene = ENEMIES.values()[index]
	var alive := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			if "current_health" in node and float(node.current_health) <= 0.0:
				continue
			alive += 1
	var room := maxi(0, GLOBAL_MAX - alive)
	var spawned := 0
	for i in mini(count, room):
		var enemy := packed.instantiate() as CharacterBody2D
		var offset := Vector2.RIGHT.rotated(TAU * i / maxi(count, 1)) * (24.0 if count > 1 else 0.0)
		enemy.position = (at + offset).clamp(Vector2.ONE * (-HALF_SIZE + 48), Vector2.ONE * (HALF_SIZE - 48))
		enemy.detection_range = INF
		_apply_main_game_enemy_speed(enemy)
		add_child(enemy)
		spawned += 1
	if spawned < count:
		status.text = "Spawned %d/%d %s (cap %d). Tab to resume." % [spawned, count, ENEMIES.keys()[index], GLOBAL_MAX]
	else:
		status.text = "Spawned %d %s. Tab to resume." % [spawned, ENEMIES.keys()[index]]


func _apply_main_game_enemy_speed(enemy: CharacterBody2D) -> void:
	if ENEMY_SPEED_MULTIPLIER == 1.0:
		return
	if "movement_speed" in enemy:
		enemy.movement_speed = float(enemy.movement_speed) * ENEMY_SPEED_MULTIPLIER
	for prop in ["pounce_speed", "rush_speed"]:
		if prop in enemy:
			enemy.set(prop, float(enemy.get(prop)) * ENEMY_SPEED_MULTIPLIER)


func clear_cooldowns() -> void:
	if player == null:
		return
	player.fire_cooldown = 0.0
	player._roll_cooldown_remaining = 0.0
	player._phantom_barrage_cooldown_remaining = 0.0
	player._rare_cooldown_remaining = 0.0
	player._ash_nova_cd_remaining = 0.0
	if player.aegis_regen_time > 0.0:
		player.aegis_ready = true
		player._aegis_regen_remaining = 0.0
		if player.has_method("_apply_aegis_visual"):
			player._apply_aegis_visual(true)
	status.text = "Cooldowns cleared."


func clear_arena() -> void:
	get_tree().call_group("combat_effects", "queue_free")
	get_tree().call_group("pickups", "queue_free")
	# Projectiles, dying enemies and footprints are root children too.
	for child in get_children():
		if (child is CharacterBody2D and child != player) or child is Area2D or child is ColorRect or child.get_script() == preload("res://projectiles/arc_wave.gd"):
			child.queue_free()
	status.text = "Arena cleared."


