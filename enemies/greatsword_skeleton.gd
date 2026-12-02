extends "res://enemies/enemy.gd"

# Pack 01 Greatsword Skeleton: mid-range summoner that raises bone scraps, then cleaves.

enum State { CHASE, WINDUP, ATTACK, SUMMON, RECOVER, DEAD }
enum Attack { CLEAVE, HEAVY, SUMMON }

const BONE_SCRAP_SCENE := preload("res://enemies/bone_scrap.tscn")
const ANIMATIONS := [&"attack1", &"attack3", &"summon"]
const RELEASE := [4, 4, 3]
const WINDUPS := [0.55, 0.7, 0.65]

@export var cleave_damage := 1.0
@export var heavy_damage := 2.0
@export var cleave_reach := 28.0
@export var cleave_radius := 26.0
@export var max_scraps := 2
@export var preferred_range := 110.0

var _state := State.CHASE
var _attack := Attack.CLEAVE
var _aim := Vector2.RIGHT
var _timer := 1.0
var _summon_cd := 2.0
var _landed := false
var _wall_normal := Vector2.ZERO
var _scraps: Array[Node] = []


func _ready() -> void:
    super()
    _timer = randf_range(0.7, 1.3)
    _summon_cd = randf_range(1.0, 2.2)
    sprite.frame_changed.connect(_on_frame_changed)
    sprite.animation_finished.connect(_on_animation_finished)


func _apply_knockback(hit_direction: Vector2, knockback_strength: float) -> void:
    # Heavy frame; don't let bullet storms skate him across the map.
    super(hit_direction, knockback_strength * 0.25)


func _physics_process(delta: float) -> void:
    if _state == State.DEAD:
        return
    _update_flash(delta)
    _prune_scraps()
    if not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group("player") as Node2D
        if _player == null:
            return
    var movement := Vector2.ZERO
    match _state:
        State.CHASE:
            _timer = maxf(0.0, _timer - delta)
            _summon_cd = maxf(0.0, _summon_cd - delta)
            var distance := global_position.distance_to(_player.global_position)
            if distance <= detection_range:
                if _timer <= 0.0:
                    if _summon_cd <= 0.0 and _living_scrap_count() < max_scraps and distance > 50.0:
                        _start_attack(Attack.SUMMON)
                    elif distance <= attack_range:
                        _start_attack(Attack.HEAVY if distance <= 42.0 and randf() < 0.35 else Attack.CLEAVE)
                    else:
                        # Close into cleave range instead of idling at preferred_range.
                        movement = _flock_chase_movement()
                elif distance > attack_range * 0.9:
                    movement = _flock_chase_movement()
                elif distance < 34.0:
                    movement = _flock_chase_movement(-0.55)
                movement = _slide_along_wall(movement, _wall_normal)
            if _state == State.CHASE:
                sprite.play("walk" if movement.length() > 1.0 else "idle")
                var face := _player.global_position.x - global_position.x
                if absf(face) > 1.0:
                    sprite.flip_h = face < 0.0
        State.RECOVER:
            _timer -= delta
            if _timer <= 0.0:
                _state = State.CHASE
                _timer = 0.45
    _knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
    velocity = movement + _knockback_velocity
    move_and_slide()
    _wall_normal = Vector2.ZERO
    for i in get_slide_collision_count():
        var collision := get_slide_collision(i)
        if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
            _wall_normal = collision.get_normal()


func _start_attack(attack: int) -> void:
    _attack = attack as Attack
    _state = State.WINDUP
    _landed = false
    _aim = global_position.direction_to(_player.global_position)
    if _aim.is_zero_approx():
        _aim = Vector2.RIGHT
    sprite.flip_h = _aim.x < 0.0
    var anim: StringName = ANIMATIONS[_attack]
    sprite.speed_scale = (RELEASE[_attack] / sprite.sprite_frames.get_animation_speed(anim)) / WINDUPS[_attack]
    sprite.play(anim)
    sprite.frame = 0


func _on_frame_changed() -> void:
    if _state != State.WINDUP or sprite.frame != RELEASE[_attack]:
        return
    _state = State.ATTACK if _attack != Attack.SUMMON else State.SUMMON
    sprite.speed_scale = 1.0
    match _attack:
        Attack.CLEAVE:
            _hit(global_position + _aim * cleave_reach, cleave_radius, cleave_damage)
        Attack.HEAVY:
            _hit(global_position + _aim * (cleave_reach + 4.0), cleave_radius + 4.0, heavy_damage)
        Attack.SUMMON:
            _spawn_scraps()


func _spawn_scraps() -> void:
    _summon_cd = randf_range(5.5, 7.5)
    var parent := get_parent()
    if parent == null:
        return
    var speed_mult := _map_enemy_speed_multiplier()
    var need := maxi(max_scraps - _living_scrap_count(), 0)
    for i in need:
        var scrap := BONE_SCRAP_SCENE.instantiate()
        parent.add_child(scrap)
        var offset := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(18.0, 30.0)
        scrap.global_position = global_position + offset
        if speed_mult != 1.0 and "movement_speed" in scrap:
            scrap.movement_speed = float(scrap.movement_speed) * speed_mult
        if scrap.has_method("setup"):
            scrap.setup(self)
        _scraps.append(scrap)


func _map_enemy_speed_multiplier() -> float:
    var waves := get_tree().get_first_node_in_group("wave_controller")
    if waves == null:
        var scene := get_tree().current_scene
        if scene != null:
            waves = scene.get_node_or_null("WaveController")
    if waves != null and "enemy_speed_multiplier" in waves:
        return float(waves.enemy_speed_multiplier)
    return 1.0


func _living_scrap_count() -> int:
    _prune_scraps()
    return _scraps.size()


func _prune_scraps() -> void:
    var kept: Array[Node] = []
    for node in _scraps:
        if is_instance_valid(node):
            kept.append(node)
    _scraps = kept


func _hit(center: Vector2, radius: float, damage: float) -> void:
    if _landed or not is_instance_valid(_player) or _player.is_invulnerable():
        return
    if center.distance_to(_player.global_position + Vector2(0, 4)) <= radius + 6.0:
        _landed = true
        _player.take_damage(damage, _aim)


func _on_animation_finished() -> void:
    if _state == State.ATTACK or _state == State.SUMMON or _state == State.WINDUP:
        _recover()


func _recover() -> void:
    _state = State.RECOVER
    _timer = 0.65
    sprite.speed_scale = 1.0
    sprite.play("idle")


func _despawn() -> void:
    _state = State.DEAD
    for scrap in _scraps:
        if is_instance_valid(scrap) and scrap.has_method("_die"):
            scrap._die()
    _scraps.clear()
    remove_from_group("enemies")
    $CollisionShape2D.set_deferred("disabled", true)
    $Hurtbox.set_deferred("monitorable", false)
    $Shadow.hide()
    sprite.modulate = NORMAL_MODULATE
    sprite.speed_scale = 1.0
    sprite.play("death")
    await sprite.animation_finished
    queue_free()
