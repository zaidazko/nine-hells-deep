extends Node2D

## The shop between stages. Restores the run saved by the beaten stage, lets the
## player buy abilities from the shopkeeper, and continues the run through ExitSpot.
## After Treachery the door starts the final necromancer confrontation instead.

const LEVELING := preload("res://levels/leveling.gd")
const SHOP_INVENTORY := preload("res://levels/shop/shop_inventory.gd")
const FINAL_VOID_PATH := "res://levels/shop/necromancer_void.tscn"
## Spending money when the room is opened from developer tools, outside a run.
const DEVELOPER_COINS := 40
## The player scene draws its sprite at the body origin; the old shop mannequin
## drew it 23px lower, so PlayerSpawn was placed for that.
const SPAWN_OFFSET := Vector2(0, 23)

@onready var player: CharacterBody2D = $ShopPlayer

var leveling: Node
var inventory
var _leaving := false


func _ready() -> void:
	# Keep purchased ranks, but never spawn the aura while shopping.
	player.cinder_aura_enabled = false
	# Keep physical walls active while hiding the editor's pink paint guide.
	$Blockers.self_modulate.a = 0.0
	player.global_position = $PlayerSpawn.global_position + SPAWN_OFFSET
	$Camera2D.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# Mid-run shops duck the circle theme. Final shop (and off-run lab visits) use menu music.
	if RunState.in_shop and not RunState.next_stage_name().is_empty():
		music.duck_for_shop(1.0)
	else:
		music.playTrack("main", 1.0)

	leveling = LEVELING.new()
	leveling.name = "Leveling"
	# No XP or Blood Regen ticks while shopping; the regen timer carries over untouched.
	leveling.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(leveling)
	leveling.xpChanged.connect(player.get_node("PlayerHUD").update_xp)
	leveling.setup(player)
	if RunState.has_pending_restore:
		RunState.restore(leveling, player)
	elif not RunState.in_shop:
		player.coins = DEVELOPER_COINS
		player.coins_changed.emit(player.coins)
	# Refill after restoring upgrades so Vitality and other max-health gains count.
	player.refill_at_shop()

	inventory = SHOP_INVENTORY.new()
	inventory.setup(leveling, player)
	inventory.roll_stock()
	$ShopkeeperSpot/Shopkeeper.setup(player, inventory)

	$ExitSpot.setup(player, _exit_text())
	$ExitSpot.exit_requested.connect(leave)


func _process(_delta: float) -> void:
	# Combat scenes hide the system pointer. The shop always uses a visible pointer,
	# including after focus changes and after closing its interaction menu.
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_text() -> String:
	if not RunState.in_shop:
		return "Back to the lab"
	var next := RunState.next_stage_name()
	return "Leave the Hells" if next.is_empty() else "Descend to " + next


## Saves everything bought here and walks out to the next stage.
## After the final circle the door refuses, and the necromancer collects.
func leave() -> void:
	if _leaving or SceneFader.is_fading():
		return
	if RunState.in_shop and RunState.next_stage_name().is_empty():
		_begin_final_confrontation()
		return
	_leaving = true
	player.set_interaction_locked(true)
	var path := RunState.leave_shop(leveling, player)
	if path.is_empty():
		path = DeveloperMode.ARENA
	await SceneFader.change_scene(path)


func _begin_final_confrontation() -> void:
	_leaving = true
	player.set_interaction_locked(true)
	$ExitSpot.process_mode = Node.PROCESS_MODE_DISABLED
	$ExitSpot.hide()
	var keeper = $ShopkeeperSpot/Shopkeeper
	await keeper.play_final_transaction()
	if not is_inside_tree():
		return
	# Carry the shop build into the void duel, then leave the shop behind.
	RunState.capture(leveling, player)
	RunState.in_shop = false
	await SceneFader.change_scene(FINAL_VOID_PATH, 1.0)
