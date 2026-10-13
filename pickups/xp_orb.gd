extends Node2D

const magnetRadius:=48.0
const collectRadius = 6.0
const maxSpeed := 260.0
const acceleration:=600.0

@onready var sprite:AnimatedSprite2D = $AnimatedSprite2D

var value:=1
var target:Node2D
var speed := 0.0
var bob:=randf()*TAU


func _ready() -> void:
	# random start frame so coins dont spin in sync
	sprite.frame = randi() % sprite.sprite_frames.get_frame_count("spin")


func _process(delta: float) -> void:
	if target==null or not is_instance_valid(target):
		target = get_tree().get_first_node_in_group("player") as Node2D
		if target==null:
			return

	var toTarget:=target.global_position-global_position
	var distance := toTarget.length()
	if distance<collectRadius:
		get_tree().call_group("leveling","addXp", value)
		queue_free()
		return

	# once pulled in it keeps homing
	if speed>0.0 or distance < magnetRadius:
		speed=minf(speed+acceleration*delta, maxSpeed)
		global_position += toTarget.normalized()*minf(speed*delta, distance)

	bob+=delta*6.0
	sprite.position.y = roundf(sin(bob))
