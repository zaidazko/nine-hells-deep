extends Node2D

const knifeScene := preload("res://abilities/knife.tscn")
const radius:=26.0
const hitCooldown = 0.5
const knockback := 60.0

var count:=0
var damage := 3.0
var spinSpeed:=3.5
var clock :=0.0
var lastHit:={}


func setStats(newCount:int, newDamage: float, newSpinSpeed:float)->void:
	damage=newDamage
	spinSpeed = newSpinSpeed
	if newCount!=count:
		count=newCount
		rebuild()


func rebuild() -> void:
	for child in get_children():
		child.queue_free()

	for i in count:
		var knife:=knifeScene.instantiate()
		var angle:=TAU*i/count
		knife.position = Vector2.RIGHT.rotated(angle)*radius
		# sprite points up-right, turn the tip outward
		knife.rotation=angle+PI/4
		add_child(knife)


func _physics_process(delta:float) -> void:
	clock+=delta
	rotation += spinSpeed*delta

	for knife:Area2D in get_children():
		for area in knife.get_overlapping_areas():
			tryHit(area.get_parent())


func tryHit(target:Node)->void:
	if target==null or not target.has_method("take_damage"):
		return
	var id := target.get_instance_id()
	if clock - lastHit.get(id, -hitCooldown) < hitCooldown:
		return
	lastHit[id]=clock

	var multiplier:float = get_parent().get("damageMultiplier") if get_parent().get("damageMultiplier")!=null else 1.0
	var outgoing: float = get_parent().get("boon_outgoing_mult") if get_parent().get("boon_outgoing_mult") != null else 1.0
	var direction:Vector2=(target.global_position-global_position).normalized()
	target.call("take_damage", damage*multiplier*outgoing, direction,knockback)
