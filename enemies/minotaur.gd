extends "res://enemies/circle_boss.gd"

var _spiral_angle := 0.0
var _spiral_clock := 0.0


func _ready() -> void:
	display_name = "MINOTAUR"
	attack_ids = PackedStringArray(["charge", "spiral", "stomp"])
	stop_distance = 96.0
	super()


func _do_attack(id: String) -> void:
	match id:
		"charge":
			_dash_dir = _facing
			_dash_left = 0.46
			_timer = 0.5
		"spiral":
			_timer = 1.15
			_spiral_angle = _facing.angle()
			_spiral_clock = 0.0
		"stomp":
			_hurt_player(92.0, 3.0, false)
			launch_orbs(8 + anger_extra(), 0.2)


func _active_move(delta: float) -> Vector2:
	if _attack == "spiral":
		_spiral_clock -= delta
		if _spiral_clock <= 0.0:
			_spiral_clock = 0.09
			launch_orbs(1, _spiral_angle)
			_spiral_angle += 0.55
		return Vector2.ZERO
	return super._active_move(delta)
