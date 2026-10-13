extends Node

# xp, level ups and the common upgrade pool from the gdd

signal xpChanged(current:int, needed:int, level:int)
signal choicesReady(choices: Array)
signal levelUpDone

const orbScene:=preload("res://pickups/xp_orb.tscn")
const knivesScript := preload("res://abilities/orbiting_knives.gd")
const choiceCount=3

const upgrades := {
	"speedBoost":{"name":"Speed Boost", "values":[0.07,0.15,0.23,0.31,0.40],
		"text":["+7% move speed","+15% move speed","+23% move speed","+31% move speed", "+40% move speed"]},
	"quickHands": {"name":"Quick Hands","values":[0.05, 0.10,0.15,0.22,0.30],
		"text":["+5% fire rate","+10% fire rate","+15% fire rate", "+22% fire rate","+30% fire rate"]},
	"strength":{"name":"Strength", "values":[0.05,0.10,0.15, 0.22,0.30],
		"text":["+5% damage", "+10% damage","+15% damage","+22% damage","+30% damage"]},
	"lightweight":{"name":"Lightweight","values":[0.05,0.10, 0.15,0.20,0.30],
		"text":["-5% roll cooldown","-10% roll cooldown","-15% roll cooldown", "-20% roll cooldown","-30% roll cooldown"]},
	"regeneration": {"name":"Regeneration","values":[12.0,10.0,8.0, 6.0,4.0],
		"text":["heal 1 hp every 12s","heal 1 hp every 10s", "heal 1 hp every 8s","heal 1 hp every 6s","heal 1 hp every 4s"]},
	"orbitingKnives":{"name":"Orbiting Knives", "values":[[1,1.0],[2,1.0],[2,1.2],[3, 1.3],[4,1.4]],
		"text":["a knife circles you","2 knives","2 knives, +20% dmg", "3 knives, +30% dmg","4 knives, +40% dmg, faster"]},
}

var xp := 0
var level:=1
var upgradeLevels := {}
var pendingLevelUps:=0
var choosing := false
var player:Node
var knives:Node2D
var regenTimer:=0.0
var base := {}


func _ready()->void:
	add_to_group("leveling")


func setup(newPlayer:Node) -> void:
	player=newPlayer
	base = {"speed":player.movement_speed, "fireRate":player.fire_rate,"roll": player.roll_cooldown}
	xpChanged.emit(xp,xpNeeded(), level)


func xpNeeded()->int:
	return 3 + (level-1)*2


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


func offerChoices()->void:
	var pool:Array = upgrades.keys().filter(func(id): return upgradeLevels.get(id, 0) < upgrades[id].values.size())
	if pool.is_empty():
		pendingLevelUps=0
		return
	pool.shuffle()

	var choices := []
	for id in pool.slice(0, choiceCount):
		var nextLevel:int=upgradeLevels.get(id,0)+1
		choices.append({"id":id, "name":upgrades[id].name,"level":nextLevel, "text":upgrades[id].text[nextLevel-1]})
	choosing = true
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
		"speedBoost":
			player.movement_speed = base.speed*(1.0+value)
		"quickHands":
			player.fire_rate=base.fireRate*(1.0 + value)
		"strength":
			player.damageMultiplier = 1.0+value
		"lightweight":
			player.roll_cooldown = base.roll*(1.0-value)
		"orbitingKnives":
			if knives==null:
				knives=knivesScript.new()
				player.add_child(knives)
			knives.setStats(value[0], 3.0*value[1], 5.0 if upgradeLevel>=5 else 3.5)


func _process(delta:float) -> void:
	var regenLevel:int = upgradeLevels.get("regeneration",0)
	if regenLevel==0 or player==null or player.current_health<=0.0:
		return
	regenTimer += delta
	if regenTimer>=upgrades.regeneration.values[regenLevel-1]:
		regenTimer=0.0
		if player.current_health<player.max_health:
			player.current_health = minf(player.current_health+1.0, player.max_health)
			player.health_changed.emit(player.current_health,player.max_health)
