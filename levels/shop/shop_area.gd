extends Node2D

## The shop between stages. Restores the run saved by the beaten stage, lets the
## player buy abilities from the shopkeeper, and continues the run through ExitSpot.

const LEVELING := preload("res://levels/leveling.gd")
const SHOP_INVENTORY := preload("res://levels/shop/shop_inventory.gd")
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
	# Keep physical walls active while hiding the editor's pink paint guide.
	$Blockers.self_modulate.a = 0.0
	player.global_position = $PlayerSpawn.global_position + SPAWN_OFFSET
	$Camera2D.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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

	inventory = SHOP_INVENTORY.new()
	inventory.setup(leveling, player)
	inventory.roll_stock()
	$ShopkeeperSpot/Shopkeeper.setup(player, inventory)

	$ExitSpot.setup(player, _exit_text())
	$ExitSpot.exit_requested.connect(leave)
	_place_bench()
	_offer_gift()


func _process(_delta: float) -> void:
	# Combat scenes hide the system pointer. The shop always uses a visible pointer,
	# including after focus changes and after closing its interaction menu.
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _place_bench() -> void:
	var bench := preload("res://levels/shop/rest_bench.gd").new()
	bench.name = "RestBench"
	bench.position = Vector2(168, 150)
	add_child(bench)
	bench.bind(player)


func _offer_gift() -> void:
	if not RunState.in_shop or RunState.karma < 4 or RunState.gift_taken:
		return
	if leveling.reward_offers(false).is_empty():
		return
	RunState.gift_taken = true
	var menu := preload("res://ui/boss_choice.gd").new()
	menu.name = "ShopGift"
	add_child(menu)
	menu.open_gift(leveling)


func _exit_text() -> String:
	if not RunState.in_shop:
		return "Back to the lab"
	var next := RunState.next_stage_name()
	return "Leave the Hells" if next.is_empty() else "Descend to " + next


## Saves everything bought here and walks out to the next stage.
func leave() -> void:
	if _leaving or SceneFader.is_fading():
		return
	_leaving = true
	player.set_interaction_locked(true)
	sfx.play("menuClick")
	var path := RunState.leave_shop(leveling, player)
	if path.is_empty():
		path = DeveloperMode.ARENA
	await SceneFader.change_scene(path)
