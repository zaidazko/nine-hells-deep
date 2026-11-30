extends "res://enemies/enemy.gd"

# Tiny summoned bone bit. Contact damage only; dies with its summoner or on its own.

@export var contact_damage := 1.0
@export var lifetime := 12.0

var _summoner: Node
var _life := 0.0
var _contact_clock := 0.0


func setup(summoner: Node, tint: Color = Color(0.85, 0.82, 0.75)) -> void:
	_summoner = summoner
	modulate = tint
	_drop_xp_on_death = false
	coin_drop_chance = 0.0
	xpValue = 0
	exclude_from_recycle = true


func _ready() -> void:
	flank_distance = 22.0
	separation_radius = 12.0
	separation_strength = 55.0
	speed_variance = 0.22
	super()
	_life = lifetime
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("walk"):
		sprite.play("walk")


func _physics_process(delta: float) -> void:
	if current_health <= 0.0:
		return
	_update_flash(delta)
	_life -= delta
	_contact_clock = maxf(0.0, _contact_clock - delta)
	if _life <= 0.0 or (_summoner != null and not is_instance_valid(_summoner)):
		_die()
		return
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	var to_player := _player.global_position - global_position
	var movement := Vector2.ZERO
	if to_player.length() > 10.0:
		movement = _flock_chase_movement()
	else:
		movement = _flock_separation()
	if absf(movement.x) > 1.0 and sprite != null:
		sprite.flip_h = movement.x < 0.0
	_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
	velocity = movement + _knockback_velocity
	move_and_slide()
	if _contact_clock <= 0.0 and global_position.distance_to(_player.global_position) <= 16.0:
		if not _player.is_invulnerable():
			_player.take_damage(contact_damage, to_player.normalized())
			_contact_clock = 0.55


func _despawn() -> void:
	remove_from_group("enemies")
	$CollisionShape2D.set_deferred("disabled", true)
	$Hurtbox.set_deferred("monitorable", false)
	var shadow := get_node_or_null("Shadow")
	if shadow:
		shadow.hide()
	if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("death"):
		sprite.modulate = NORMAL_MODULATE
		sprite.play("death")
		await sprite.animation_finished
	queue_free()
