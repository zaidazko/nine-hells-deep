extends "res://enemies/circle_boss.gd"

const ARCHER := preload("res://enemies/skeleton_archer.tscn")
const ADD_CAP := 4


func _ready() -> void:
	display_name = "GREATSWORD SKELETON"
	attack_ids = PackedStringArray(["sweep", "ring", "summon"])
	super()


func _do_attack(id: String) -> void:
	match id:
		"sweep":
			_hurt_player(80.0, 2.0, true)
		"ring":
			launch_orbs(10 + anger_extra())
		"summon":
			_summon_archers(2 if not _enraged else 3)


func _summon_archers(count: int) -> void:
	var alive := 0
	for node in get_tree().get_nodes_in_group("boss_adds"):
		if is_instance_valid(node):
			alive += 1
	var room := mini(count, ADD_CAP - alive)
	var parent := get_tree().current_scene as Node2D
	if parent == null or room <= 0:
		return
	for i in room:
		var archer := ARCHER.instantiate() as Node2D
		archer.add_to_group("boss_adds")
		parent.add_child(archer)
		archer.global_position = global_position + Vector2.from_angle(TAU * float(i) / float(room)) * 52.0
