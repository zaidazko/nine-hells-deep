extends RefCounted

signal purchased(id: String, cost: int)

const PRICES := {"rare": 4, "epic": 8, "legendary": 12}
const STOCK_SIZE := 4

var leveling: Node
var player: Node
var offers: Array[String] = []
var sold: Array[String] = []


func setup(new_leveling: Node, new_player: Node) -> void:
	leveling = new_leveling
	player = new_player


func roll_stock() -> void:
	var pool: Array[String] = []
	for id: String in leveling.upgrades:
		if PRICES.has(leveling.upgrades[id].rarity) and leveling.isAvailable(id):
			pool.append(id)
	pool.shuffle()
	offers.clear()
	sold.clear()
	for i in mini(STOCK_SIZE, pool.size()):
		offers.append(pool[i])


func price(index: int) -> int:
	if index < 0 or index >= offers.size():
		return 0
	return int(PRICES[leveling.upgrades[offers[index]].rarity])


func choice(index: int) -> Dictionary:
	var id := offers[index]
	var data: Dictionary = leveling.upgrades[id]
	var owned := int(leveling.upgradeLevels.get(id, 0))
	# A sold card keeps showing the rank that was bought, not the one after it.
	var rank := owned if sold.has(id) and owned > 0 else owned + 1
	rank = clampi(rank, 1, data.values.size())
	return {"id": id, "name": data.name, "rarity": data.rarity,
		"icon": leveling.icon_for_upgrade(data), "level": rank,
		"maxLevel": data.values.size(), "text": data.text[rank - 1]}


func unavailable_reason(index: int) -> String:
	if index < 0 or index >= offers.size():
		return "OUT OF STOCK"
	var id := offers[index]
	if sold.has(id):
		return "SOLD"
	if not leveling.isAvailable(id):
		return "MAX RANK"
	if player.coins < price(index):
		return "NOT ENOUGH COINS"
	return ""


func purchase(index: int, accept_replacement: bool = false) -> String:
	var reason := unavailable_reason(index)
	if not reason.is_empty():
		return reason
	var id := offers[index]
	if leveling.would_replace_upgrade(id) and not accept_replacement:
		return "CONFIRM REPLACEMENT"
	var cost := price(index)
	# Reserve the offer before grant/signals so a repeated click cannot charge twice.
	sold.append(id)
	player.coins -= cost
	leveling.grant(id)
	player.coins_changed.emit(player.coins)
	purchased.emit(id, cost)
	return ""
