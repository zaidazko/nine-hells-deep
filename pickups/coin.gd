extends "res://pickups/pickup.gd"


func _award() -> void:
	target.add_coins(value)
