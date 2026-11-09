extends "res://pickups/pickup.gd"


func _award() -> void:
	get_tree().call_group("leveling", "addXp", value)