extends Node

# xp, level ups and the upgrade pool. each card rolls a rarity first, then an upgrade from that tier

signal xpChanged(current:int, needed:int, level:int)
signal choicesReady(choices: Array)
signal levelUpDone

const orbScene:=preload("res://pickups/xp_orb.tscn")
const choiceCount=3
const TESTING_CARD_INTERVAL := 2
const TESTING_FIRST_CARD_LEVEL := 3
## Global XP pace: 0.625x the prior playtest rate (0.92736 * 0.625).
const GLOBAL_XP_RATE := 0.5796 # was 0.92736
## Fixed tick for Blood Regen; upgrade levels raise heal amount instead.
const BLOOD_REGEN_INTERVAL := 10.0

# Fallback / docs; live rolls use rarity_weights() by player level.
const rarityWeights := {"common": 49, "rare": 38, "epic": 8, "legendary": 5}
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
		"text":["+20% fire rate","+32% fire rate","+45% fire rate","+55% fire rate","+70% fire rate","+80% fire rate","+90% fire rate","+100% fire rate"],
		"secret":{"name":"Machine Gun", "text":"4x fire rate\n½ damage"}},
	"strength":{"name":"Strength", "rarity":"common",
		"values":[0.20,0.32,0.45,0.55,0.70,0.80,0.90,1.00],
		"icon_color":"Red", "icon_index":1,
		"text":["+20% damage","+32% damage","+45% damage","+55% damage","+70% damage","+80% damage","+90% damage","+100% damage"],
		"secret":{"name":"Deadeye", "text":"10% crit chance\n3x crit damage"}},
	"vitality":{"name":"Vitality", "rarity":"common",
		"values":[3,3,3,3,3,3,3,3],
		"icon_color":"Green", "icon_index":2,
		"text":["+3 max hp, heal 50%","+3 max hp, heal 50%","+3 max hp, heal 50%","+3 max hp, heal 50%","+3 max hp, heal 50%","+3 max hp, heal 50%","+3 max hp, heal 50%","+3 max hp, heal 50%"],
		"secret":{"name":"Blood Regen", "text":"heal 1 hp every 10s"}},
	# Mobility kit: former Lightweight + Leaper + Speed Boost.
	"lightweight":{"name":"Lightweight", "rarity":"common",
		"values":[
			[0.075,0.15,0.16],[0.15,0.30,0.25],[0.225,0.45,0.32],[0.30,0.60,0.40],
			[0.375,0.75,0.50],[0.45,0.85,0.55],[0.525,0.95,0.60],[0.60,1.05,0.65],
		],
		"icon_color":"Blue", "icon_index":2,
		"text":[
			"-8% roll CD\n+15% roll dist\n+16% move",
			"-15% roll CD\n+30% roll dist\n+25% move",
			"-23% roll CD\n+45% roll dist\n+32% move",
			"-30% roll CD\n+60% roll dist\n+40% move",
			"-38% roll CD\n+75% roll dist\n+50% move",
			"-45% roll CD\n+85% roll dist\n+55% move",
			"-53% roll CD\n+95% roll dist\n+60% move",
			"-60% roll CD\n+105% roll dist\n+65% move",
		],
		"secret":{"name":"Phantom Barrage", "text":"For 4 seconds\n4x Speed\n2x Fire rate\nInvincibility\n25s CD"}},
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
		],
		"secret":{"name":"Soul Reach", "text":"XP gained instantly on kill"}},
	# Radial volley: [interval, damage, shot_count]. Count 2→6 evenly around aim.
	"boneDarts":{"name":"Bone Darts", "rarity":"common", "passive":true,
		"values":[[1.20,1.0,2],[1.05,1.2,3],[0.90,1.4,4],[0.75,1.6,5],[0.60,1.8,6]],
		"icon_color":"White", "icon_index":4,
		"text":["2 darts, front and back","3 darts around you","4 darts around you","5 darts around you","6 darts around you"]},
	# [interval, shard_count]. Damage is 30% of main bullet; interval scales with fire rate.
	"seekingShard":{"name":"Seeking Shard", "rarity":"common", "passive":true,
		"values":[[0.22,1],[0.18,1],[0.14,2],[0.11,2],[0.07,3]],
		"icon_color":"Blue", "icon_index":9,
		"text":["fast seeking shard","faster seeking shard","2 seeking shards","faster dual shards","rapid triple shards"]},
	"carrionCloud":{"name":"Carrion Cloud", "rarity":"common", "passive":true,
		"values":[40.0,55.0,72.0,95.0,125.0],
		"icon_color":"Purple", "icon_index":3,
		"text":["tight slow aura","wider slow aura","wider slow aura","wide slow aura","huge slow aura"]},
	"emergencyHeal":{"name":"Emergency Heal", "rarity":"rare", "values":[60.0,52.5,45.0,37.5,30.0],
		"icon_color":"Green", "icon_index":1,
		"text":["right click heal 15% max HP, 60s cd","right click heal 15% max HP, 52.5s cd","right click heal 15% max HP, 45s cd","right click heal 15% max HP, 37.5s cd","right click heal 15% max HP, 30s cd"]},
	"ashNova":{"name":"Ash Nova", "rarity":"rare", "passive":true,
		"values":[[3.0,156.0,86.0],[4.0,192.0,86.0],[5.5,228.0,86.0],[7.0,264.0,86.0],[9.0,300.0,86.0]],
		"icon_color":"Red", "icon_index":8,
		"text":["on hit ash blast, 30s","stronger blast + knockback","stronger blast + knockback","stronger blast + knockback","devastating ash blast"]},
	"freeze":{"name":"Freeze", "rarity":"rare",
		"values":[[3.0,20.0],[3.5,18.0],[4.0,16.0],[4.5,14.0],[5.5,12.0]],
		"icon_color":"Blue", "icon_index":5,
		"text":["freeze all foes 3s","freeze all foes 3.5s","freeze all foes 4s","freeze all foes 4.5s","freeze all foes 5.5s"]},
	"bloodPrice":{"name":"Blood Price", "rarity":"rare",
		"values":[[70.0,22.0],[90.0,20.0],[110.0,18.0],[135.0,16.0],[165.0,14.0]],
		"icon_color":"Red", "icon_index":3,
		"text":["spend 20% hp, clear radius","spend 20% hp, wider clear","spend 20% hp, wider clear","spend 20% hp, wider clear","spend 20% hp, huge clear"]},
	"cinderAura":{"name":"Cinder Aura", "rarity":"rare", "passive":true,
		"values":[[44.0,0.9],[55.0,1.2],[68.75,1.5],[85.94,1.8],[107.42,2.2]],
		"icon_color":"Red", "icon_index":5,
		"text":["ember aura burns nearby foes","+25% aura size, hotter","+25% aura size, hotter","+25% aura size, hotter","+25% aura size, blazing"]},
	"bloodlust":{"name":"Bloodlust", "rarity":"rare", "passive":true,
		"values":[0.04,0.07,0.10,0.13],
		"icon_color":"Red", "icon_index":4,
		"text":["+4% dmg per missing hp","+7% dmg per missing hp","+10% dmg per missing hp","+13% dmg per missing hp"]},
	"aegis":{"name":"Aegis", "rarity":"rare", "passive":true,
		"values":[40.0,36.0,32.0,28.0,20.0],
		"icon_color":"Green", "icon_index":4,
		"text":["blocking shield, 40s regen","shield regen 36s","shield regen 32s","shield regen 28s","shield regen 20s"]},
	"soulSiphon":{"name":"Soul Siphon", "rarity":"rare", "passive":true,
		"values":[0.15,0.22,0.30,0.38,0.48],
		"icon_color":"White", "icon_index":5,
		"text":["15% chance bonus XP on kill","22% chance bonus XP on kill","30% chance bonus XP on kill","38% chance bonus XP on kill","48% chance bonus XP on kill"]},
	"fireball":{"name":"Fireball", "rarity":"rare", "passive":true,
		"values":[[25.0,1],[20.0,1],[15.0,2],[10.0,2],[5.0,3]],
		"icon_color":"Red", "icon_index":6,
		"text":["1 fireball every 25s","1 fireball every 20s","2 fireballs every 15s","2 fireballs every 10s","3 fireballs every 5s"]},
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
	"explosiveShot":{"name":"Explosive Shot", "rarity":"epic", "values":[0.25,0.31,0.38,0.44,0.50],
		"icon_color":"Yellow", "icon_index":8,
		"text":["shots explode for 25% aoe","shots explode for 31% aoe","shots explode for 38% aoe","shots explode for 44% aoe","shots explode for 50% aoe"]},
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


static func base_rank_count(id: String) -> int:
	return upgrades[id].values.size()


static func has_secret(id: String) -> bool:
	return upgrades[id].has("secret")


static func max_rank(id: String) -> int:
	return base_rank_count(id) + (1 if has_secret(id) else 0)


static func is_secret_level(id: String, level: int) -> bool:
	return has_secret(id) and level > base_rank_count(id)


static func display_name_for(id: String, level: int) -> String:
	if is_secret_level(id, level):
		return str(upgrades[id].secret.name)
	return str(upgrades[id].name)


static func display_text_for(id: String, level: int) -> String:
	if is_secret_level(id, level):
		return str(upgrades[id].secret.text)
	return str(upgrades[id].text[level - 1])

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
	if RunState.testing_mode:
		var offer_level := level
		if pendingLevelUps > 0:
			# Roll for the oldest queued card when a pickup crosses several levels.
			var latest_card_level := level - level % TESTING_CARD_INTERVAL
			var queued_level := latest_card_level - (pendingLevelUps - 1) * TESTING_CARD_INTERVAL
			offer_level = mini(level, maxi(TESTING_FIRST_CARD_LEVEL, queued_level))
		if offer_level < TESTING_FIRST_CARD_LEVEL:
			return {"common": 100}
		if offer_level == TESTING_FIRST_CARD_LEVEL or offer_level == 12:
			return {"epic": 100}
		if offer_level == 8:
			return {"rare": 100}
		if offer_level < 25:
			return {"common": 40, "rare": 35, "epic": 25}
		return {"common": 35, "rare": 35, "epic": 25, "legendary": 5}
	# 1-3 common only; 4-11 common/rare; 12-24 adds epic; 25+ legendary.
	# Level 8 / 12 force that tier onto every card. Past 40, each level moves
	# 1pt common→epic and 1pt rare→legendary (floored at 0).
	if level <= 3:
		return {"common": 100}
	if level == 8:
		return {"rare": 100}
	if level <= 11:
		return {"common": 65, "rare": 35}
	if level == 12:
		return {"epic": 100}
	if level <= 24:
		return {"common": 56, "rare": 36, "epic": 8}
	if level <= 40:
		return {"common": 49, "rare": 38, "epic": 8, "legendary": 5}
	var shift := level - 40
	var common_take := mini(shift, 49)
	var rare_take := mini(shift, 38)
	return {
		"common": 49 - common_take,
		"rare": 38 - rare_take,
		"epic": 8 + common_take,
		"legendary": 5 + rare_take,
	}


func dropXp(at: Vector2, amount: float = 1.0)->void:
	## Harvester secret (Soul Reach): bank XP immediately instead of spawning an orb.
	if amount <= 0.0:
		return
	if is_instance_valid(player) and bool(player.get("instant_kill_xp")):
		addXp(amount)
		return
	var orb:=orbScene.instantiate()
	orb.value=amount
	orb.position = at
	get_parent().add_child.call_deferred(orb)


func _scaled_xp(amount: float) -> int:
	_xp_fraction += amount * xp_multiplier * GLOBAL_XP_RATE * RunState.xp_gain_multiplier()
	var gained := int(_xp_fraction)
	_xp_fraction -= gained
	return gained


func addXp(amount: float) -> void:
	if player==null or player.current_health<=0.0 or amount <= 0.0:
		return
	xp += _scaled_xp(amount)
	while xp>=xpNeeded():
		xp -= xpNeeded()
		level+=1
		var testing_card_due := level == TESTING_FIRST_CARD_LEVEL or (level > TESTING_FIRST_CARD_LEVEL and level % TESTING_CARD_INTERVAL == 0)
		if not RunState.testing_mode or testing_card_due:
			pendingLevelUps += 1
		# Each level-up: +1 max HP (and +1 current, capped at max).
		_grant_level_up_hp()
	xpChanged.emit(xp, xpNeeded(),level)
	if pendingLevelUps>0 and not choosing:
		offerChoices()


func _grant_level_up_hp() -> void:
	if player == null:
		return
	player.max_health += 1.0
	player.current_health = minf(player.current_health + 1.0, player.max_health)
	player.health_changed.emit(player.current_health, player.max_health)


func isAvailable(id:String)->bool:
	return upgradeLevels.get(id, 0) < max_rank(id)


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
		var secret := is_secret_level(id, nextLevel)
		# Ranks 1-8 show 8 pips; the secret offer reveals the 9th pip + MAX card.
		var pip_max := nextLevel if secret else mini(base_rank_count(id), max_rank(id))
		choices.append({
			"id": id,
			"name": display_name_for(id, nextLevel),
			"rarity": upgrades[id].rarity,
			"card_rarity": "common_max" if secret else upgrades[id].rarity,
			"tag": "COMMON MAX" if secret else String(upgrades[id].rarity).to_upper(),
			"icon": icon_for_upgrade(upgrades[id]),
			"level": nextLevel,
			"maxLevel": pip_max,
			"text": display_text_for(id, nextLevel),
			"is_secret": secret,
		})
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
		"emergencyHeal", "freeze", "bloodPrice":
			if player.has_method("clear_rare"):
				player.clear_rare()
		"ashNova":
			if player.has_method("clear_ash_nova"):
				player.clear_ash_nova()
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
		"bloodlust":
			player.bloodlust_per_hp = 0.0
		"carrionCloud":
			if player.has_method("clear_carrion_cloud"):
				player.clear_carrion_cloud()
		"aegis":
			if player.has_method("clear_aegis"):
				player.clear_aegis()
		"soulSiphon":
			player.soul_siphon_chance = 0.0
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
		"quickHands":
			player.fire_rate = base.fireRate
			player.machine_gun_damage_mult = 1.0
		"strength":
			player.damageMultiplier = RunState.player_base_damage_multiplier()
			player.crit_chance = 0.0
			player.crit_damage_multiplier = 3.0
		"lightweight":
			player.roll_cooldown = base.rollCooldown
			player.roll_speed = base.rollSpeed
			player.movement_speed = base.speed
			player.phantom_barrage_unlocked = false
			player._phantom_barrage_cooldown_remaining = 0.0
			if player.has_method("end_phantom_barrage"):
				player.end_phantom_barrage()
		"harvester":
			xp_multiplier = 1.0
			player.xp_magnet_multiplier = 1.0
			player.instant_kill_xp = false
		"vitality":
			player.blood_regen_amount = 0.0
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
	if is_secret_level(id, upgradeLevel):
		# Secrets sit on top of a fully ranked common.
		# Vitality ranks permanently raise max HP — do not re-fire them on the secret unlock.
		if id != "vitality" and base_rank_count(id) > 0:
			_apply_ranked(id, base_rank_count(id))
		_apply_common_secret(id)
		return
	_apply_ranked(id, upgradeLevel)


func _apply_ranked(id: String, upgradeLevel: int) -> void:
	var value = upgrades[id].values[upgradeLevel - 1]
	match id:
		"quickHands":
			player.machine_gun_damage_mult = 1.0
			player.fire_rate = base.fireRate * (1.0 + value)
		"strength":
			player.crit_chance = 0.0
			player.crit_damage_multiplier = 3.0
			player.damageMultiplier = RunState.player_base_damage_multiplier() * (1.0 + value)
		"vitality":
			player.blood_regen_amount = 0.0
			player.add_max_health(value, 0.5)
		"lightweight":
			player.roll_cooldown = base.rollCooldown * (1.0 - float(value[0]))
			player.roll_speed = base.rollSpeed * (1.0 + float(value[1]))
			player.movement_speed = base.speed * (1.0 + float(value[2]))
		"harvester":
			player.instant_kill_xp = false
			xp_multiplier = 1.0 + float(value[0])
			player.xp_magnet_multiplier = 1.0 + float(value[1])
		"emergencyHeal":
			player.emergency_heal_amount = player.EMERGENCY_HEAL_RATIO
			player.rare_cooldown = float(value)
			player.unlock_rare("emergencyHeal")
		"ashNova":
			player.set_ash_nova(float(value[0]), float(value[1]), float(value[2]))
		"freeze":
			player.freeze_duration = float(value[0])
			player.rare_cooldown = float(value[1])
			player.unlock_rare("freeze")
		"bloodPrice":
			player.blood_price_radius = float(value[0])
			player.rare_cooldown = float(value[1])
			player.unlock_rare("bloodPrice")
		"cinderAura":
			player.set_cinder_aura(float(value[0]), float(value[1]))
		"boneDarts":
			player.set_bone_darts(float(value[0]), float(value[1]), int(value[2]))
		"seekingShard":
			player.set_seeking_shard(float(value[0]), int(value[1]))
		"fireball":
			player.set_fireball(float(value[0]), int(value[1]))
		"bloodlust":
			player.bloodlust_per_hp = float(value)
		"carrionCloud":
			player.set_carrion_cloud(float(value))
		"aegis":
			player.set_aegis(float(value))
		"soulSiphon":
			player.soul_siphon_chance = float(value)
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


func _apply_common_secret(id: String) -> void:
	match id:
		"quickHands":
			# Machine Gun: absolute 4x base fire rate, half damage.
			player.fire_rate = base.fireRate * 4.0
			player.machine_gun_damage_mult = 0.5
			if player.has_method("announce_ability"):
				player.announce_ability("Machine Gun", Color(0.85, 0.85, 0.95))
		"strength":
			# Deadeye: keep Strength damage, unlock crits.
			player.crit_chance = 0.10
			player.crit_damage_multiplier = 3.0
			if player.has_method("announce_ability"):
				player.announce_ability("Deadeye", Color(1.0, 0.55, 0.35))
		"vitality":
			# Blood Regen moved here from the epic pool.
			player.blood_regen_amount = 1.0
			regenTimer = 0.0
			if player.has_method("announce_ability"):
				player.announce_ability("Blood Regen", Color(0.85, 0.25, 0.3))
		"harvester":
			# Soul Reach: bank kill XP immediately (no floor orbs).
			player.instant_kill_xp = true
			if player.has_method("announce_ability"):
				player.announce_ability("Soul Reach", Color(0.75, 0.85, 1.0))
		"lightweight":
			# Phantom Barrage: dodge becomes a 4s phased speed / fire-rate form.
			player.phantom_barrage_unlocked = true
			if player.has_method("announce_ability"):
				player.announce_ability("Phantom Barrage", Color(0.55, 0.82, 1.0))


func _apply_divine_ascension() -> void:
	# Bump owned common/rare ranks, but never auto-grant secret MAX ranks.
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
		var cap: int = base_rank_count(id)
		if current >= cap:
			continue
		upgradeLevels[id] = current + 1
		apply(id, upgradeLevels[id])


func consume_second_chance() -> void:
	upgradeLevels.erase("secondChance")
	if player != null:
		player.has_second_chance = false


func _process(delta:float) -> void:
	if player == null or player.current_health <= 0.0:
		return
	var heal_amount := float(player.get("blood_regen_amount"))
	if heal_amount <= 0.0:
		return
	regenTimer += delta
	if regenTimer >= BLOOD_REGEN_INTERVAL:
		regenTimer = 0.0
		if player.current_health < player.max_health:
			player.current_health = minf(player.current_health + heal_amount, player.max_health)
			player.health_changed.emit(player.current_health, player.max_health)
