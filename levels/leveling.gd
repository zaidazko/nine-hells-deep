extends Node

# xp, level ups and the upgrade pool. each card rolls a rarity first, then an upgrade from that tier

signal xpChanged(current:int, needed:int, level:int)
signal choicesReady(choices: Array)
signal levelUpDone

const orbScene:=preload("res://pickups/xp_orb.tscn")
const choiceCount=3

const rarityWeights := {"common": 65, "rare": 25, "epic": 10}

const bulletIcon := "res://assets/sprites/projectiles/Bullet.png"
const heartIcon := "res://assets/sprites/heart sprites/health5-5.png"
const eyeIcon := "res://assets/sprites/enemies/Tiny RPG Character Asset Pack 02 -Full 20 Characters/Characters(100x100 split)/Eyeball Monster/Eyeball Monster/Eyeball Monster_Idle.png"

# icon = texture path + optional crop region + tint, so real art can replace it later
const upgrades := {
	"quickHands": {"name":"Quick Hands", "rarity":"common", "values":[0.12,0.24,0.36,0.48,0.60],
		"icon":{"texture":bulletIcon, "region":Rect2(0,0,16,16)},
		"text":["+12% fire rate","+24% fire rate","+36% fire rate","+48% fire rate","+60% fire rate"]},
	"strength":{"name":"Strength", "rarity":"common", "values":[0.12,0.24,0.36,0.48,0.60],
		"icon":{"texture":bulletIcon, "region":Rect2(16,0,16,16), "tint":Color(1.0,0.45,0.4)},
		"text":["+12% damage","+24% damage","+36% damage","+48% damage","+60% damage"]},
	"vitality":{"name":"Vitality", "rarity":"common", "values":[1,1,1,1,1],
		"icon":{"texture":heartIcon},
		"text":["+1 max hp, full heal","+1 max hp, full heal","+1 max hp, full heal","+1 max hp, full heal","+1 max hp, full heal"]},
	"speedBoost":{"name":"Speed Boost", "rarity":"common", "values":[0.08,0.16,0.24,0.32,0.40],
		"icon":{"texture":"res://assets/sprites/player/inanis_run.png", "region":Rect2(4,4,16,16)},
		"text":["+8% move speed","+16% move speed","+24% move speed","+32% move speed","+40% move speed"]},
	"slash":{"name":"Slash", "rarity":"rare", "values":[[1.0,1.0],[0.8,1.2],[0.65,1.4],[0.5,1.6]],
		"icon":{"texture":"res://assets/sprites/abilities/slash-ability/slash2-3.png"},
		"text":["right click to slash","0.8s cooldown, +20% dmg","0.65s cooldown, +40% dmg","0.5s cooldown, +60% dmg"]},
	"bloodRegen": {"name":"Blood Regen", "rarity":"rare", "values":[10.0,7.0,4.0],
		"icon":{"texture":heartIcon, "tint":Color(0.45,1.0,0.5)},
		"text":["heal 1 hp every 10s","heal 1 hp every 7s","heal 1 hp every 4s"]},
	"splitGaze":{"name":"Split Gaze", "rarity":"epic", "values":[3,4,5],
		"icon":{"texture":eyeIcon, "region":Rect2(42,44,16,16)},
		"text":["fire 3 shots","fire 4 shots","fire 5 shots"]},
	"piercingStare":{"name":"Piercing Stare", "rarity":"epic", "values":[1,2,4],
		"icon":{"texture":eyeIcon, "region":Rect2(42,44,16,16), "tint":Color(0.45,0.9,1.0)},
		"text":["shots pierce 1 enemy","shots pierce 2 enemies","shots pierce 4 enemies"]},
}

var xp := 0
var level:=1
var upgradeLevels := {}
var pendingLevelUps:=0
var choosing := false
var player:Node
var regenTimer:=0.0
var base := {}


func _ready()->void:
	add_to_group("leveling")


func setup(newPlayer:Node) -> void:
	player=newPlayer
	base = {"speed":player.movement_speed, "fireRate":player.fire_rate}
	xpChanged.emit(xp,xpNeeded(), level)


func xpNeeded()->int:
	return 5 + (level-1)*4


func dropXp(at: Vector2, amount:int = 1)->void:
	var orb:=orbScene.instantiate()
	orb.value=amount
	orb.position = at
	get_parent().add_child.call_deferred(orb)


func addXp(amount:int) -> void:
	if player==null or player.current_health<=0.0:
		return
	xp+=amount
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
	var total := 0
	for weight in rarityWeights.values():
		total += weight
	var roll := randi() % total
	for rarity in rarityWeights:
		roll -= rarityWeights[rarity]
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
		choices.append({"id":id, "name":upgrades[id].name, "rarity":upgrades[id].rarity, "icon":upgrades[id].icon,
			"level":nextLevel, "maxLevel":upgrades[id].values.size(), "text":upgrades[id].text[nextLevel-1]})
	choosing = true
	sfx.play("levelUp")
	choicesReady.emit(choices)
	choicesReady.emit(choices)


func choose(id:String) -> void:
	upgradeLevels[id]=upgradeLevels.get(id, 0)+1
	apply(id, upgradeLevels[id])
	pendingLevelUps-=1
	choosing=false
	if pendingLevelUps>0:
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
			player.add_max_health(value)
		"speedBoost":
			player.movement_speed = base.speed*(1.0+value)
		"slash":
			player.slash_cooldown = value[0]
			player.slash_damage_multiplier = value[1]
			if upgradeLevel==1:
				player.unlock_slash()
		"splitGaze":
			player.projectile_count = value
		"piercingStare":
			player.bullet_pierce = value


func _process(delta:float) -> void:
	var regenLevel:int = upgradeLevels.get("bloodRegen",0)
	if regenLevel==0 or player==null or player.current_health<=0.0:
		return
	regenTimer += delta
	if regenTimer>=upgrades.bloodRegen.values[regenLevel-1]:
		regenTimer=0.0
		if player.current_health<player.max_health:
			player.current_health = minf(player.current_health+1.0, player.max_health)
			player.health_changed.emit(player.current_health,player.max_health)
