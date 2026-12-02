extends Node

# xp, level ups and the upgrade pool. each card rolls a rarity first, then an upgrade from that tier

signal xpChanged(current:int, needed:int, level:int)
signal choicesReady(choices: Array)
signal levelUpDone

const orbScene:=preload("res://pickups/xp_orb.tscn")
const choiceCount=3
## Global XP pace: 40% faster than prior playtest rate (0.6624 * 1.4).
const GLOBAL_XP_RATE := 0.92736 # was 0.6624
## Fixed tick for Blood Regen; upgrade levels raise heal amount instead.
const BLOOD_REGEN_INTERVAL := 10.0

# Fallback / docs; live rolls use rarity_weights() by player level.
const rarityWeights := {"common": 40, "rare": 35, "epic": 20, "legendary": 5}
## Taking one removes the other (confirm UI in level-up).
const EXCLUSIVE_PAIRS := {
	"splitGaze": "shotgun",
	"shotgun": "splitGaze",
}

# jfranci_px Ability Icons — each upgrade sets icon_color + icon_index (e.g. Red 1 -> Red1.png).
const ICON_DIR := "res://assets/sprites/abilities/icons/"

const upgrades := {
	"quickHands": {"name":"Quick Hands", "rarity":"common",
		"values":[0.20,0.32,0.45,0.55,0.70,0.80,0.90,1.00],
		"icon_color":"White", "icon_index":9,
		"text":["+20% fire rate","+32% fire rate","+45% fire rate","+55% fire rate","+70% fire rate","+80% fire rate","+90% fire rate","+100% fire rate"]},
	"strength":{"name":"Strength", "rarity":"common",
		"values":[0.20,0.32,0.45,0.55,0.70,0.80,0.90,1.00],
		"icon_color":"Red", "icon_index":1,
		"text":["+20% damage","+32% damage","+45% damage","+55% damage","+70% damage","+80% damage","+90% damage","+100% damage"]},
	"vitality":{"name":"Vitality", "rarity":"common",
		"values":[3,3,3,3,3,3,3,3],
		"icon_color":"Green", "icon_index":2,
		"text":["+3 max hp, heal 70%","+3 max hp, heal 70%","+3 max hp, heal 70%","+3 max hp, heal 70%","+3 max hp, heal 70%","+3 max hp, heal 70%","+3 max hp, heal 70%","+3 max hp, heal 70%"]},
	# Mobility kit: former Lightweight + Leaper + Speed Boost.
	"lightweight":{"name":"Lightweight", "rarity":"common",
		"values":[
			[0.12,0.15,0.16],[0.24,0.30,0.25],[0.36,0.45,0.32],[0.48,0.60,0.40],
			[0.60,0.75,0.50],[0.72,0.85,0.55],[0.84,0.95,0.60],[1.00,1.05,0.65],
		],
		"icon_color":"Blue", "icon_index":2,
		"text":[
			"-12% roll CD\n+15% roll dist\n+16% move",
			"-24% roll CD\n+30% roll dist\n+25% move",
			"-36% roll CD\n+45% roll dist\n+32% move",
			"-48% roll CD\n+60% roll dist\n+40% move",
			"-60% roll CD\n+75% roll dist\n+50% move",
			"-72% roll CD\n+85% roll dist\n+55% move",
			"-84% roll CD\n+95% roll dist\n+60% move",
			"-100% roll CD\n+105% roll dist\n+65% move",
		]},
	# XP kit: former Soul Hunger + Soul Reach.
	"harvester":{"name":"Harvester", "rarity":"common",
		"values":[
			[0.10,0.20],[0.20,0.40],[0.30,0.60],[0.40,0.80],
			[0.50,1.00],[0.58,1.25],[0.66,1.50],[0.74,1.80],
		],
		"icon_color":"White", "icon_index":3,
		"text":[
			"+10% XP\n+20% grab range",
			"+20% XP\n+40% grab range",
			"+30% XP\n+60% grab range",
			"+40% XP\n+80% grab range",
			"+50% XP\n+100% grab range",
			"+58% XP\n+125% grab range",
			"+66% XP\n+150% grab range",
			"+74% XP\n+180% grab range",
		]},
	"slash":{"name":"Slash", "rarity":"rare", "values":[[1.0,1.0],[0.8,1.2],[0.65,1.4],[0.5,1.6]],
		"icon_color":"Yellow", "icon_index":15,
		"text":["right click to slash","0.8s cooldown, +20% dmg","0.65s cooldown, +40% dmg","0.5s cooldown, +60% dmg"]},
	"emergencyHeal":{"name":"Emergency Heal", "rarity":"rare", "values":[[5,90.0],[10,80.0],[15,70.0],[20,60.0],[25,50.0]],
		"icon_color":"Green", "icon_index":1,
		"text":["right click heal 5 hp, 90s cd","right click heal 10 hp, 80s cd","right click heal 15 hp, 70s cd","right click heal 20 hp, 60s cd","right click heal 25 hp, 50s cd"]},
	"guardianShield":{"name":"Guardian Shield", "rarity":"rare", "values":[[2.0,30.0],[3.0,29.0],[4.0,28.0],[5.0,27.0],[6.0,26.0]],
		"icon_color":"Green", "icon_index":3,
		"text":["right click nullify 2s, 30s cd","right click nullify 3s, 29s cd","right click nullify 4s, 28s cd","right click nullify 5s, 27s cd","right click nullify 6s, 26s cd"]},
	"cinderAura":{"name":"Cinder Aura", "rarity":"rare", "passive":true,
		"values":[[44.0,0.9],[55.0,1.2],[68.75,1.5],[85.94,1.8],[107.42,2.2]],
		"icon_color":"Red", "icon_index":5,
		"text":["ember aura burns nearby foes","+25% aura size, hotter","+25% aura size, hotter","+25% aura size, hotter","+25% aura size, blazing"]},
	"boneDarts":{"name":"Bone Darts", "rarity":"rare", "passive":true,
		"values":[[1.35,1.0,1],[1.15,1.2,1],[1.0,1.4,1],[0.85,1.5,2],[0.7,1.8,2]],
		"icon_color":"White", "icon_index":4,
		"text":["auto bone darts toward aim","faster bone darts","faster, sharper darts","wider dart volley","rapid bone dart volleys"]},
	# Interval = (1.25/3) / rate_mult; rank 1 is 3x old cadence. Rate mults: 1, 1.25, 1.5, 1.75, 2.25.
	"seekingShard":{"name":"Seeking Shard", "rarity":"rare", "passive":true,
		"values":[[1.5,0.4167],[1.8,0.3333],[2.1,0.2778],[2.4,0.2381],[2.8,0.1852]],
		"icon_color":"Blue", "icon_index":9,
		"text":["auto shard seeks nearest foe","+damage, 1.25x fire rate","+damage, 1.5x fire rate","+damage, 1.75x fire rate","+damage, 2.25x fire rate"]},
	"fireball":{"name":"Fireball", "rarity":"rare", "passive":true,
		"values":[[25.0,1],[20.0,1],[15.0,2],[10.0,2],[5.0,3]],
		"icon_color":"Red", "icon_index":6,
		"text":["1 fireball every 25s","1 fireball every 20s","2 fireballs every 15s","2 fireballs every 10s","3 fireballs every 5s"]},
	"bloodRegen": {"name":"Blood Regen", "rarity":"epic", "values":[1.0,2.0,3.0,4.0],
		"icon_color":"Red", "icon_index":12,
		"text":["heal 1 hp every 10s","heal 2 hp every 10s","heal 3 hp every 10s","heal 4 hp every 10s"]},
	"electricShock":{"name":"Electric Shock", "rarity":"epic", "values":[[5,3],[4,4],[3,5],[2,7],[1,9]],
		"icon_color":"Blue", "icon_index":6,
		"text":["every 5 hits: shock 3 foes, stun 0.5s","every 4 hits: shock 4 foes, stun 0.5s","every 3 hits: shock 5 foes, stun 0.5s","every 2 hits: shock 7 foes, stun 0.5s","every hit: shock 9 foes, stun 0.5s"]},
	"splitGaze":{"name":"Split Gaze", "rarity":"epic", "values":[2,3,4,5],
		"icon_color":"Yellow", "icon_index":13,
		"text":["fire 2 shots","fire 3 shots","fire 4 shots","fire 5 shots"]},
	"shotgun":{"name":"Shotgun", "rarity":"epic", "values":[6,8,10,12],
		"icon_color":"Yellow", "icon_index":14,
		"text":["6-pellet blast, 0.35x fire rate","8-pellet blast, 0.35x fire rate","10-pellet blast, 0.35x fire rate","12-pellet blast, 0.35x fire rate"]},
	"haloShards":{"name":"Halo Shards", "rarity":"epic", "values":[[2,52.0],[4,52.0],[6,52.0],[8,52.0]],
		"icon_color":"Purple", "icon_index":7,
		"text":["2 shards, large orbit","4 shards, large orbit","6 shards, large orbit","8 shards, large orbit"]},
	"piercingStare":{"name":"Piercing Stare", "rarity":"epic", "values":[1,2,3,4],
		"icon_color":"Yellow", "icon_index":2,
		"text":["shots pierce 1 enemy","shots pierce 2 enemies","shots pierce 3 enemies","shots pierce 4 enemies"]},
	"bulletHeaven":{"name":"Bullet Heaven", "rarity":"epic", "values":[4,3,2],
		"icon_color":"Yellow", "icon_index":7,
		"text":["ricochet beam every 4th shot","ricochet beam every 3rd shot","ricochet beam every 2nd shot"]},
	"explosiveShot":{"name":"Explosive Shot", "rarity":"epic", "values":[0.35,0.50,0.60,0.70,0.80],
		"icon_color":"Yellow", "icon_index":8,
		"text":["shots explode for 35% aoe","shots explode for 50% aoe","shots explode for 60% aoe","shots explode for 70% aoe","shots explode for 80% aoe"]},
	"divineAscension":{"name":"Divine Ascension", "rarity":"legendary", "values":[1],
		"icon_color":"Purple", "icon_index":15,
		"text":["all owned common and rare abilities +1 level (up to max rank)"]},
	"secondChance":{"name":"Second Chance", "rarity":"legendary", "values":[1],
		"icon_color":"White", "icon_index":15,
		"text":["on death, revive once at 70% hp"]},
}


static func icon_for_upgrade(upgrade: Dictionary) -> Dictionary:
	var color: String = str(upgrade.get("icon_color", "White"))
	var index: int = int(upgrade.get("icon_index", 1))
	return {"texture": "%s%s%d.png" % [ICON_DIR, color, index]}

var xp := 0
var level:=1
var upgradeLevels := {}
var pendingLevelUps:=0
var choosing := false
var player:Node
var regenTimer:=0.0
var base := {}
var xp_multiplier := 1.0
var _xp_fraction := 0.0


func _ready()->void:
	add_to_group("leveling")


func setup(newPlayer:Node) -> void:
	player=newPlayer
	base = {
		"speed":player.movement_speed,
		"fireRate":player.fire_rate,
		"rollCooldown":player.roll_cooldown,
		"rollSpeed":player.roll_speed,
	}
	xpChanged.emit(xp,xpNeeded(), level)


func xpNeeded()->int:
	# Easy through ~15, steeper 16-30, then quadratic so dense late spawns don't cascade levels.
	var L := float(level)
	if level <= 15:
		return maxi(5, int(round(5.0 + 1.7 * (L - 1.0) + 0.16 * (L - 1.0) * (L - 1.0))))
	if level <= 30:
		var mid_t := L - 15.0
		return int(round(60.0 + 16.0 * mid_t + 1.5 * mid_t * mid_t))
	var late_t := L - 30.0
	return int(round(640.0 + 48.0 * late_t + 6.0 * late_t * late_t))


func rarity_weights() -> Dictionary:
	# 1-3 common only; 4-11 common/rare; 12-24 adds epic; 25+ opens legendary.
	# Level 8 / 18 force that tier onto every card. Past 40, each level moves
	# 1pt common→epic and 1pt rare→legendary (floored at 0).
	if level <= 3:
		return {"common": 100}
	if level == 8:
		return {"rare": 100}
	if level <= 11:
		return {"common": 65, "rare": 35}
	if level == 18:
		return {"epic": 100}
	if level <= 24:
		return {"common": 50, "rare": 35, "epic": 15}
	if level <= 40:
		return {"common": 40, "rare": 35, "epic": 20, "legendary": 5}
	var shift := level - 40
	var common_take := mini(shift, 40)
	var rare_take := mini(shift, 35)
	return {
		"common": 40 - common_take,
		"rare": 35 - rare_take,
		"epic": 20 + common_take,
		"legendary": 5 + rare_take,
	}


func dropXp(at: Vector2, amount:int = 1)->void:
	var orb:=orbScene.instantiate()
	orb.value=amount
	orb.position = at
	get_parent().add_child.call_deferred(orb)


func _scaled_xp(amount:int) -> int:
	_xp_fraction += amount * xp_multiplier * GLOBAL_XP_RATE * RunState.xp_gain_multiplier()
	var gained := int(_xp_fraction)
	_xp_fraction -= gained
	return gained


func addXp(amount:int) -> void:
	if player==null or player.current_health<=0.0:
		return
	xp += _scaled_xp(amount)
	while xp>=xpNeeded():
		xp -= xpNeeded()
		level+=1
		pendingLevelUps += 1
	xpChanged.emit(xp, xpNeeded(),level)
	if pendingLevelUps>0 and not choosing:
		offerChoices()


func isAvailable(id:String)->bool:
	return upgradeLevels.get(id, 0) < upgrades[id].values.size()


func rollRarity()->String:
	var weights := rarity_weights()
	var total := 0
	for weight in weights.values():
		total += weight
	if total <= 0:
		return "common"
	var roll := randi() % total
	for rarity in weights:
		roll -= weights[rarity]
		if roll < 0:
			return rarity
	return "common"


func pickUpgrade(taken:Array)->String:
	var open:Array = upgrades.keys().filter(func(id): return isAvailable(id) and not taken.has(id))
	if open.is_empty():
		return ""
	var tier := rollRarity()
	var inTier:Array = open.filter(func(id): return upgrades[id].rarity == tier)
	# tier is empty or maxed out, so fall back to whatever is left
	var pool:Array = inTier if not inTier.is_empty() else open
	return pool[randi() % pool.size()]


func offerChoices()->void:
	var taken := []
	for i in choiceCount:
		var id := pickUpgrade(taken)
		if id.is_empty():
			break
		taken.append(id)
	if taken.is_empty():
		pendingLevelUps=0
		return

	var choices := []
	for id in taken:
		var nextLevel:int=upgradeLevels.get(id,0)+1
		choices.append({"id":id, "name":upgrades[id].name, "rarity":upgrades[id].rarity, "icon":icon_for_upgrade(upgrades[id]),
			"level":nextLevel, "maxLevel":upgrades[id].values.size(), "text":upgrades[id].text[nextLevel-1]})
	choosing = true
	sfx.play("levelUp")
	choicesReady.emit(choices)


func is_passive_rare(id: String) -> bool:
	return bool(upgrades.get(id, {}).get("passive", false))


func get_owned_rare() -> String:
	# Active rares only — passives stack and never occupy this slot.
	for id in upgradeLevels:
		if upgrades[id].rarity != "rare" or upgradeLevels[id] <= 0:
			continue
		if is_passive_rare(id):
			continue
		return id
	return ""


func exclusive_partner(id: String) -> String:
	return str(EXCLUSIVE_PAIRS.get(id, ""))


func get_replaced_upgrade(id: String) -> String:
	if upgrades[id].rarity == "rare" and not is_passive_rare(id):
		var owned_rare := get_owned_rare()
		if owned_rare != "" and owned_rare != id:
			return owned_rare
	var rival := exclusive_partner(id)
	if rival != "" and upgradeLevels.get(rival, 0) > 0:
		return rival
	return ""


func would_replace_rare(id: String) -> bool:
	if upgrades[id].rarity != "rare" or is_passive_rare(id):
		return false
	var owned := get_owned_rare()
	return owned != "" and owned != id


func would_replace_upgrade(id: String) -> bool:
	return not get_replaced_upgrade(id).is_empty()


func remove_rare(id: String) -> void:
	remove_upgrade(id)


func remove_upgrade(id: String) -> void:
	if id.is_empty() or upgradeLevels.get(id, 0) <= 0:
		return
	upgradeLevels.erase(id)
	_clear_upgrade_effects(id)


func _clear_upgrade_effects(id: String) -> void:
	if player == null:
		return
	match id:
		"slash", "emergencyHeal", "guardianShield":
			if player.has_method("clear_rare"):
				player.clear_rare()
		"cinderAura":
			if player.has_method("clear_cinder_aura"):
				player.clear_cinder_aura()
		"boneDarts":
			if player.has_method("clear_bone_darts"):
				player.clear_bone_darts()
		"seekingShard":
			if player.has_method("clear_seeking_shard"):
				player.clear_seeking_shard()
		"fireball":
			if player.has_method("clear_fireball"):
				player.clear_fireball()
		"splitGaze":
			player.projectile_count = 1
			player.spread_degrees = player.DEFAULT_SPREAD_DEGREES
			player.shotgun_active = false
		"shotgun":
			player.projectile_count = 1
			player.spread_degrees = player.DEFAULT_SPREAD_DEGREES
			player.shotgun_fire_rate_mult = 1.0
			player.shotgun_active = false
		"haloShards":
			if player.has_method("clear_halo_shards"):
				player.clear_halo_shards()
		"lightweight":
			player.roll_cooldown = base.rollCooldown
			player.roll_speed = base.rollSpeed
			player.movement_speed = base.speed
		"harvester":
			xp_multiplier = 1.0
			player.xp_magnet_multiplier = 1.0
		"electricShock":
			player.electric_shock_interval = 0
			player.electric_shock_targets = 0
			player._electric_shock_hits = 0


func grant(id: String) -> void:
	var replaced := get_replaced_upgrade(id)
	if replaced != "":
		remove_upgrade(replaced)
	upgradeLevels[id] = upgradeLevels.get(id, 0) + 1
	apply(id, upgradeLevels[id])


func choose(id:String) -> void:
	grant(id)
	_consume_level_up()


func skip() -> void:
	# Banked level-ups can be discarded when every offer is a rare swap (or unwanted).
	if not choosing:
		return
	_consume_level_up()


func _consume_level_up() -> void:
	pendingLevelUps = maxi(pendingLevelUps - 1, 0)
	choosing = false
	if pendingLevelUps > 0:
		offerChoices()
	else:
		levelUpDone.emit()


func apply(id:String, upgradeLevel:int)->void:
	var value = upgrades[id].values[upgradeLevel-1]
	match id:
		"quickHands":
			player.fire_rate=base.fireRate*(1.0 + value)
		"strength":
			player.damageMultiplier = 1.0+value
		"vitality":
			player.add_max_health(value, 0.7)
		"lightweight":
			player.roll_cooldown = base.rollCooldown * (1.0 - float(value[0]))
			player.roll_speed = base.rollSpeed * (1.0 + float(value[1]))
			player.movement_speed = base.speed * (1.0 + float(value[2]))
		"harvester":
			xp_multiplier = 1.0 + float(value[0])
			player.xp_magnet_multiplier = 1.0 + float(value[1])
		"slash":
			player.slash_cooldown = value[0]
			player.rare_cooldown = value[0]
			player.slash_damage_multiplier = value[1]
			player.unlock_rare("slash")
		"emergencyHeal":
			player.emergency_heal_amount = value[0]
			player.rare_cooldown = value[1]
			player.unlock_rare("emergencyHeal")
		"guardianShield":
			player.guardian_shield_duration = value[0]
			player.rare_cooldown = value[1]
			player.unlock_rare("guardianShield")
		"cinderAura":
			player.set_cinder_aura(float(value[0]), float(value[1]))
		"boneDarts":
			player.set_bone_darts(float(value[0]), float(value[1]), int(value[2]))
		"seekingShard":
			player.set_seeking_shard(float(value[0]), float(value[1]))
		"fireball":
			player.set_fireball(float(value[0]), int(value[1]))
		"bloodRegen":
			regenTimer = 0.0
		"electricShock":
			player.electric_shock_interval = int(value[0])
			player.electric_shock_targets = int(value[1])
		"splitGaze":
			player.shotgun_fire_rate_mult = 1.0
			player.shotgun_active = false
			player.projectile_count = value
			player.spread_degrees = player.DEFAULT_SPREAD_DEGREES
		"shotgun":
			player.shotgun_fire_rate_mult = 0.35
			player.shotgun_active = true
			player.projectile_count = value
			player.spread_degrees = player.DEFAULT_SPREAD_DEGREES
		"haloShards":
			if player.has_method("set_halo_shards"):
				player.set_halo_shards(int(value[0]), float(value[1]))
		"piercingStare":
			player.bullet_pierce = value
		"bulletHeaven":
			player.bullet_heaven_interval = value
		"explosiveShot":
			player.explosion_damage_ratio = value
		"divineAscension":
			_apply_divine_ascension()
			if player != null and player.has_method("announce_ability"):
				player.announce_ability("Divine Ascension", Color(1.0, 0.82, 0.28))
		"secondChance":
			player.has_second_chance = true


func _apply_divine_ascension() -> void:
	# Bump every owned common/rare by one level, capped at that ability's max rank.
	var owned_ids: Array = upgradeLevels.keys()
	for id in owned_ids:
		if not upgrades.has(id):
			continue
		var rarity: String = upgrades[id].rarity
		if rarity != "common" and rarity != "rare":
			continue
		var current: int = upgradeLevels.get(id, 0)
		if current <= 0:
			continue
		var cap: int = upgrades[id].values.size()
		if current >= cap:
			continue
		upgradeLevels[id] = current + 1
		apply(id, upgradeLevels[id])


func consume_second_chance() -> void:
	upgradeLevels.erase("secondChance")
	if player != null:
		player.has_second_chance = false


func _process(delta:float) -> void:
	var regenLevel:int = upgradeLevels.get("bloodRegen",0)
	if regenLevel==0 or player==null or player.current_health<=0.0:
		return
	regenTimer += delta
	if regenTimer >= BLOOD_REGEN_INTERVAL:
		regenTimer = 0.0
		var heal_amount: float = float(upgrades.bloodRegen.values[regenLevel - 1])
		if player.current_health < player.max_health:
			player.current_health = minf(player.current_health + heal_amount, player.max_health)
			player.health_changed.emit(player.current_health, player.max_health)
