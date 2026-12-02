extends "res://enemies/enemy.gd"

# Orc Rider: kite fighter with orb spray (Attack03). Boss mode adds block-counter
# charge (Attack02) and Elite Orc pack summons.

enum State { MOVE, ATTACKING, PINWHEEL_WINDUP, BLOCKING, CHARGING, SUMMONING, RECOVER }
enum Volley { AIMED, PINWHEEL }

const ELITE_ORC_SCENE := preload("res://enemies/elite_orc.tscn")
## Visual bulk when boss_mode is enabled on a non-boss scene instance.
const BOSS_SPRITE_SCALE := Vector2(2.45, 2.45)
const BOSS_SHADOW_SCALE := Vector2(4.2, 2.2)

@export var preferred_distance: float = 240.0
@export var retreat_distance: float = 160.0
@export var strafe_speed_scale: float = 0.7
@export var attack_duration: float = 2.4
@export var attack_cooldown: float = 2.2
@export var cooldown_jitter: float = 0.5
@export var orb_speed: float = 150.0
@export var orb_damage: float = 1.0
@export var orb_fire_interval: float = 0.18
@export var orb_aim_jitter_degrees: float = 10.0
@export var flip_deadzone: float = 12.0
## When true: boss bar signal, pack summons, tougher presence.
@export var boss_mode := false
## After a block-charge, wait this long before the next projectile can trigger another.
@export var block_cooldown_min := 6.0
@export var block_cooldown_max := 10.0
## How long Attack/Block holds before the charge starts.
@export var block_hold_duration := 1.5
@export var charge_speed := 380.0
@export var charge_duration := 0.55
@export var charge_damage := 3.0
@export var charge_hit_radius := 22.0
@export var summon_cooldown := 11.0
@export var summon_pack_size := 3
@export var summon_radius := 72.0
@export var max_summons_alive := 6
## Pinwheel arms: firing directions spin; each orb flies straight.
@export_range(1, 8, 1) var pinwheel_arms := 4
@export var pinwheel_volley_interval := 0.09
@export var pinwheel_rotate_degrees_per_sec := 180.0
@export var pinwheel_projectile_speed := 190.0
@export var pinwheel_duration := 3.0
@export var pinwheel_windup := 0.4
## Boss chance to pick pinwheel instead of aimed spray.
@export_range(0.0, 1.0, 0.01) var pinwheel_chance := 0.45

var _state := State.MOVE
var _volley := Volley.AIMED
var _cooldown: float = 0.0
var _attack_timer: float = 0.0
var _fire_timer: float = 0.0
var _strafe_sign: float = 1.0
var _is_dying: bool = false
var _wall_normal := Vector2.ZERO
var _charge_aim := Vector2.RIGHT
var _charge_timer := 0.0
var _charge_landed := false
var _summon_cd := 0.0
var _block_hold := 0.0
## <= 0 means the next valid hit will block + charge.
var _block_cd := 0.0
var _pinwheel_elapsed := 0.0
var _pinwheel_next_volley_t := 0.0
var _pinwheel_start_angle := 0.0
var _windup_timer := 0.0
## Untyped: freed summons become Object and break Array[Node].filter.
var _summons: Array = []


func _ready() -> void:
    separation_radius = 22.0
    separation_strength = 80.0
    super()
    _cooldown = randf_range(0.6, attack_cooldown)
    _strafe_sign = 1.0 if randf() < 0.5 else -1.0
    _summon_cd = summon_cooldown * randf_range(0.45, 0.75) if boss_mode else 9999.0
    # First projectile can trigger a block; after that, roll 6–10s.
    _block_cd = 0.0
    sprite.animation_finished.connect(_on_animation_finished)
    sprite.play("idle")
    if boss_mode:
        _apply_boss_presence()


func setup_as_boss() -> void:
    boss_mode = true
    _apply_boss_presence()
    _summon_cd = summon_cooldown * 0.55
    _block_cd = 0.0


func _apply_boss_presence() -> void:
    exclude_from_recycle = true
    add_to_group("bosses")
    if is_instance_valid(sprite) and sprite.scale.x < BOSS_SPRITE_SCALE.x:
        sprite.scale = BOSS_SPRITE_SCALE
        sprite.offset.y = minf(sprite.offset.y, -6.0)
    var shadow := get_node_or_null("Shadow") as Sprite2D
    if shadow != null and shadow.scale.x < BOSS_SHADOW_SCALE.x:
        shadow.scale = BOSS_SHADOW_SCALE
        shadow.position.y = maxf(shadow.position.y, 6.0)
    _enlarge_boss_hitboxes()
    health_changed.emit(current_health, max_health)


func _enlarge_boss_hitboxes() -> void:
    var body := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if body != null and body.shape is CircleShape2D:
        var circle := (body.shape as CircleShape2D).duplicate() as CircleShape2D
        circle.radius = maxf(circle.radius, 18.0)
        body.shape = circle
        body.position = Vector2(0, -4)
    var hurt := get_node_or_null("Hurtbox/CollisionShape2D") as CollisionShape2D
    if hurt != null and hurt.shape is RectangleShape2D:
        var rect := (hurt.shape as RectangleShape2D).duplicate() as RectangleShape2D
        rect.size = Vector2(
            maxf(rect.size.x, 56.0),
            maxf(rect.size.y, 44.0)
        )
        hurt.shape = rect
        hurt.position = Vector2(0, -10)
    charge_hit_radius = maxf(charge_hit_radius, 32.0)


func _physics_process(delta: float) -> void:
    if _is_dying:
        return
    _update_flash(delta)
    _prune_summons()
    if _block_cd > 0.0:
        _block_cd = maxf(_block_cd - delta, 0.0)

    var move_velocity := Vector2.ZERO
    match _state:
        State.MOVE:
            move_velocity = _get_chase_velocity()
            _cooldown -= delta
            if boss_mode:
                _summon_cd -= delta
                if _summon_cd <= 0.0 and _summons.size() < max_summons_alive:
                    _start_summon()
                elif _cooldown <= 0.0 and _player_in_range():
                    _start_orb_attack()
            elif _cooldown <= 0.0 and _player_in_range():
                _start_orb_attack()
        State.PINWHEEL_WINDUP:
            # Stationary telegraph before the pinwheel opens.
            _windup_timer -= delta
            if _player != null and is_instance_valid(_player):
                sprite.flip_h = _player.global_position.x < global_position.x
            if _windup_timer <= 0.0:
                _begin_pinwheel_fire()
        State.ATTACKING:
            if _volley == Volley.PINWHEEL:
                _tick_pinwheel(delta)
            else:
                _attack_timer -= delta
                _fire_timer -= delta
                move_velocity = _get_chase_velocity() * 0.35
                if _player != null and is_instance_valid(_player):
                    sprite.flip_h = _player.global_position.x < global_position.x
                if _fire_timer <= 0.0:
                    _fire_orb()
                    _fire_timer = orb_fire_interval
                if _attack_timer <= 0.0:
                    _finish_to_move()
        State.BLOCKING:
            _block_hold -= delta
            if _player != null and is_instance_valid(_player):
                sprite.flip_h = _player.global_position.x < global_position.x
            if _block_hold <= 0.0:
                _start_charge()
        State.CHARGING:
            _charge_timer -= delta
            move_velocity = _charge_aim * charge_speed
            _try_charge_hit()
            if _charge_timer <= 0.0:
                _recover(0.45)
        State.SUMMONING:
            pass
        State.RECOVER:
            _cooldown -= delta
            if _cooldown <= 0.0:
                _state = State.MOVE
                _cooldown = attack_cooldown * 0.35 + randf_range(0.0, cooldown_jitter)

    _update_animation(move_velocity)
    _knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, knockback_decay * delta)
    velocity = move_velocity + _knockback_velocity
    move_and_slide()
    _wall_normal = Vector2.ZERO
    for i in get_slide_collision_count():
        var collision := get_slide_collision(i)
        if collision.get_collider() is TileMapLayer or collision.get_collider() is StaticBody2D:
            _wall_normal = collision.get_normal()
            break


func take_damage(
    amount: float,
    hit_direction: Vector2 = Vector2.ZERO,
    knockback_strength: float = 0.0,
    counts_for_shock: bool = false,
    is_crit: bool = false
) -> void:
    if amount <= 0.0 or current_health <= 0.0 or _is_dying:
        return
    # Cooldown ready + projectile-like hit → block then charge.
    if _can_block_hit() and _is_projectile_hit(counts_for_shock, knockback_strength):
        _start_block_counter()
        return
    super(amount, hit_direction, knockback_strength, counts_for_shock, is_crit)


func _apply_damage(amount: float) -> void:
    super(amount)


func _can_block_hit() -> bool:
    if _is_dying or is_stunned() or _block_cd > 0.0:
        return false
    match _state:
        State.BLOCKING, State.CHARGING, State.SUMMONING, State.RECOVER, State.PINWHEEL_WINDUP:
            return false
        _:
            return true


func _is_projectile_hit(counts_for_shock: bool, knockback_strength: float) -> bool:
    # Player bullets set counts_for_shock; other projectiles usually apply knockback.
    return counts_for_shock or knockback_strength > 0.0


func _roll_block_cooldown() -> void:
    var lo := minf(block_cooldown_min, block_cooldown_max)
    var hi := maxf(block_cooldown_min, block_cooldown_max)
    _block_cd = randf_range(lo, hi)


func _start_block_counter() -> void:
    _state = State.BLOCKING
    _block_hold = block_hold_duration
    _charge_landed = false
    _roll_block_cooldown()
    velocity = Vector2.ZERO
    _knockback_velocity = Vector2.ZERO
    sprite.speed_scale = 1.0
    if sprite.sprite_frames.has_animation("block"):
        sprite.play("block")
    else:
        sprite.play("idle")
    sfx.play("parry", global_position)


func _start_charge() -> void:
    _state = State.CHARGING
    _charge_landed = false
    _charge_timer = charge_duration
    _charge_aim = Vector2.RIGHT
    if _player != null and is_instance_valid(_player):
        _charge_aim = global_position.direction_to(_player.global_position)
        if _charge_aim.is_zero_approx():
            _charge_aim = Vector2.RIGHT
        sprite.flip_h = _charge_aim.x < 0.0
    sprite.speed_scale = 1.0
    if sprite.sprite_frames.has_animation("attack2"):
        sprite.play("attack2")
    else:
        sprite.play("attack3")


func _try_charge_hit() -> void:
    if _charge_landed or not is_instance_valid(_player) or _player.is_invulnerable():
        return
    var target := _player.global_position + Vector2(0, 4)
    if global_position.distance_to(target) <= charge_hit_radius + 8.0:
        _charge_landed = true
        _player.take_damage(charge_damage, _charge_aim)


func _start_summon() -> void:
    _state = State.SUMMONING
    _summon_cd = summon_cooldown + randf_range(0.0, 2.5)
    sprite.speed_scale = 1.0
    if sprite.sprite_frames.has_animation("attack1"):
        sprite.play("attack1")
    else:
        sprite.play("idle")
    _spawn_elite_pack()
    # Brief hold on the summon pose, then recover.
    await get_tree().create_timer(0.55).timeout
    if _is_dying or not is_inside_tree():
        return
    if _state == State.SUMMONING:
        _recover(0.5)


func _spawn_elite_pack() -> void:
    var parent: Node = get_tree().current_scene
    if parent == null:
        parent = get_parent()
    if parent == null:
        parent = get_tree().root
    if parent == null:
        return
    var room := maxi(0, max_summons_alive - _summons.size())
    var count := mini(summon_pack_size, room)
    if count <= 0:
        return
    for i in count:
        var elite := ELITE_ORC_SCENE.instantiate() as Node2D
        var angle := TAU * float(i) / float(count) + randf_range(-0.2, 0.2)
        var offset := Vector2.RIGHT.rotated(angle) * summon_radius
        elite.global_position = global_position + offset
        if "exclude_from_recycle" in elite:
            elite.exclude_from_recycle = true
        parent.add_child(elite)
        _summons.append(elite)


func _prune_summons() -> void:
    var kept: Array = []
    for node in _summons:
        if is_instance_valid(node) and not (node as Node).is_queued_for_deletion():
            kept.append(node)
    _summons = kept


func _player_in_range() -> bool:
    return _player != null and is_instance_valid(_player) \
        and global_position.distance_to(_player.global_position) <= attack_range


func _start_orb_attack() -> void:
    if boss_mode and randf() < pinwheel_chance:
        _start_pinwheel_windup()
        return
    _state = State.ATTACKING
    _volley = Volley.AIMED
    _attack_timer = attack_duration
    _fire_timer = 0.0
    sprite.speed_scale = 1.0
    sprite.play("attack3")


func _start_pinwheel_windup() -> void:
    _state = State.PINWHEEL_WINDUP
    _volley = Volley.PINWHEEL
    _windup_timer = pinwheel_windup
    _pinwheel_start_angle = randf() * TAU
    _pinwheel_elapsed = 0.0
    _pinwheel_next_volley_t = 0.0
    velocity = Vector2.ZERO
    _knockback_velocity = Vector2.ZERO
    sprite.speed_scale = 1.0
    sprite.play("attack3")


func _begin_pinwheel_fire() -> void:
    if _is_dying or not is_inside_tree():
        return
    _state = State.ATTACKING
    _volley = Volley.PINWHEEL
    _pinwheel_elapsed = 0.0
    _pinwheel_next_volley_t = 0.0
    sprite.play("attack3")
    # First volley fires immediately at t = 0.
    _fire_pinwheel_volley(0.0)
    _pinwheel_next_volley_t = pinwheel_volley_interval


func _tick_pinwheel(delta: float) -> void:
    if _is_dying:
        return
    _pinwheel_elapsed += delta
    if _player != null and is_instance_valid(_player):
        sprite.flip_h = _player.global_position.x < global_position.x
    # Angle and volley schedule are elapsed-time based (frame-rate independent).
    while _pinwheel_next_volley_t <= pinwheel_duration + 0.0001 \
            and _pinwheel_elapsed + 0.0001 >= _pinwheel_next_volley_t:
        if _is_dying or _state != State.ATTACKING or _volley != Volley.PINWHEEL:
            return
        _fire_pinwheel_volley(_pinwheel_next_volley_t)
        _pinwheel_next_volley_t += pinwheel_volley_interval
    if _pinwheel_elapsed >= pinwheel_duration:
        _recover(0.5)


func _fire_pinwheel_volley(at_time: float) -> void:
    if _is_dying or projectile_scene == null:
        return
    var arms := maxi(pinwheel_arms, 1)
    # Clockwise: Godot's rotated() is CCW for positive angles.
    var angle := _pinwheel_start_angle - deg_to_rad(pinwheel_rotate_degrees_per_sec) * at_time
    for i in arms:
        var aim := Vector2.RIGHT.rotated(angle + TAU * float(i) / float(arms))
        _spawn_orb(aim, pinwheel_projectile_speed, global_position)


func _finish_to_move() -> void:
    _state = State.MOVE
    _volley = Volley.AIMED
    sprite.play("idle")
    _cooldown = attack_cooldown + randf_range(0.0, cooldown_jitter)
    _strafe_sign = -_strafe_sign


func _recover(duration: float) -> void:
    _state = State.RECOVER
    _volley = Volley.AIMED
    _cooldown = duration
    sprite.speed_scale = 1.0
    sprite.play("idle")


func _on_animation_finished() -> void:
    if _is_dying:
        return
    if _state == State.ATTACKING or _state == State.PINWHEEL_WINDUP:
        # Loop Attack03 for the full spray / pinwheel window.
        sprite.play("attack3")
    elif _state == State.CHARGING and sprite.animation == &"attack2":
        # Keep a pose while the charge timer finishes.
        sprite.play("walk")
    elif _state == State.BLOCKING and sprite.animation == &"block":
        sprite.frame = maxi(sprite.sprite_frames.get_frame_count("block") - 1, 0)


func _fire_orb() -> void:
    if not is_instance_valid(_player):
        return
    var aim := projectile_spawn.global_position.direction_to(_player.global_position + Vector2(0, 4))
    if aim.is_zero_approx():
        aim = Vector2.RIGHT
    aim = aim.rotated(deg_to_rad(randf_range(-orb_aim_jitter_degrees, orb_aim_jitter_degrees)))
    _spawn_orb(aim, orb_speed, projectile_spawn.global_position)


func _spawn_orb(aim: Vector2, shot_speed: float, at: Vector2) -> void:
    var projectile_parent := get_tree().current_scene
    if projectile_parent == null:
        projectile_parent = get_parent()
    if projectile_scene == null or projectile_parent == null:
        return
    if aim.is_zero_approx():
        aim = Vector2.RIGHT
    var orb := projectile_scene.instantiate() as Area2D
    orb.set("speed", shot_speed)
    orb.set("damage", orb_damage)
    # Pinwheel / aimed orbs fly straight in world space.
    if "turn_degrees_per_sec" in orb:
        orb.set("turn_degrees_per_sec", 0.0)
    projectile_parent.add_child(orb)
    orb.global_position = at
    orb.call("setup", aim.normalized())
    sfx.play("enemyShoot", global_position)


func _get_chase_velocity() -> Vector2:
    if _player == null or not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group("player") as Node2D
        if _player == null:
            return Vector2.ZERO

    var to_player := _player.global_position - global_position
    var distance := to_player.length()
    if distance > detection_range or distance < 0.01:
        return Vector2.ZERO

    var direction := to_player / distance
    var move := Vector2.ZERO
    if distance > preferred_distance:
        move = direction * movement_speed
    elif distance < retreat_distance:
        move = -direction * movement_speed
    else:
        move = direction.orthogonal() * _strafe_sign * movement_speed * strafe_speed_scale
    if not _wall_normal.is_zero_approx() and not move.is_zero_approx() \
            and move.normalized().dot(_wall_normal) < -0.5:
        move = _wall_normal.orthogonal() * _strafe_sign * movement_speed
    return move + _flock_separation()


func _update_animation(move_velocity: Vector2) -> void:
    if _state != State.MOVE and _state != State.RECOVER:
        return
    sprite.play("idle" if move_velocity.length() < 8.0 else "walk")
    if move_velocity.x < -flip_deadzone:
        sprite.flip_h = true
    elif move_velocity.x > flip_deadzone:
        sprite.flip_h = false


func _apply_knockback(hit_direction: Vector2, knockback_strength: float) -> void:
    if boss_mode:
        return
    super(hit_direction, knockback_strength)


func _despawn() -> void:
    _is_dying = true
    remove_from_group("enemies")
    remove_from_group("bosses")
    velocity = Vector2.ZERO
    $CollisionShape2D.set_deferred("disabled", true)
    $Hurtbox.set_deferred("monitorable", false)
    $Shadow.hide()
    sprite.speed_scale = 1.0
    sprite.modulate = NORMAL_MODULATE
    sprite.play("death")
    await sprite.animation_finished
    queue_free()
