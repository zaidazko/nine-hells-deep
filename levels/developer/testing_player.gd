extends "res://player/player.gd"

var god_mode := false


func is_invulnerable() -> bool:
	return god_mode or super()
