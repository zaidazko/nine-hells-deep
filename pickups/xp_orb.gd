extends "res://pickups/pickup.gd"


func _award() -> void:
	sfx.play("xpPickup")
	get_tree().call_group("leveling", "addXp", value)