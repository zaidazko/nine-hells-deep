extends CanvasLayer

# Bottom-of-screen boss health bar. Optional blue shield bar above the main bar.

@export var intro_fill_time: float = 1.0
@export var chip_delay: float = 0.35
@export var chip_speed: float = 0.6

@onready var root: Control = $Root
@onready var bar: Panel = $Root/Bar
@onready var chip: ColorRect = $Root/Bar/Chip
@onready var fill: ColorRect = $Root/Bar/Fill
@onready var name_label: Label = $Root/NameLabel
@onready var shield_bar: Panel = $Root/ShieldBar
@onready var shield_chip: ColorRect = $Root/ShieldBar/ShieldChip
@onready var shield_fill: ColorRect = $Root/ShieldBar/ShieldFill
@onready var shield_label: Label = $Root/ShieldLabel

var _ratio: float = 1.0
var _chip_ratio: float = 1.0
var _chip_wait: float = 0.0
var _filling := false
var _shield_ratio: float = 1.0
var _shield_chip_ratio: float = 1.0
var _shield_chip_wait: float = 0.0
var _shield_active := false


func _ready() -> void:
	root.hide()
	_set_shield_visible(false)


func show_for(boss: Node, display_name: String = "BLACK KNIGHT", slot: int = 0, slot_count: int = 1) -> void:
	name_label.text = display_name
	_layout_slot(slot, slot_count)
	boss.health_changed.connect(_on_health_changed)
	boss.died.connect(_on_boss_died)
	if boss.has_signal("shield_health_changed"):
		boss.shield_health_changed.connect(_on_shield_health_changed)
	if boss.has_signal("shield_broken"):
		boss.shield_broken.connect(hide_shield)
	if boss.has_signal("shield_started"):
		boss.shield_started.connect(show_shield)
	root.show()
	_filling = true
	_set_fills(0.0, 0.0)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: _set_fills(value, value), 0.0, 1.0, intro_fill_time)
	tween.tween_callback(func() -> void: _filling = false)


func show_shield(_maximum: float = 1.0) -> void:
	_shield_active = true
	_set_shield_visible(true)
	_set_shield_fills(1.0, 1.0)


func hide_shield() -> void:
	_shield_active = false
	_set_shield_visible(false)


func _set_shield_visible(visible_now: bool) -> void:
	if shield_label != null:
		shield_label.visible = visible_now
	if shield_bar != null:
		shield_bar.visible = visible_now


func _layout_slot(slot: int, slot_count: int) -> void:
	if slot_count <= 1:
		return
	var bar_width := 180.0
	var gap := 16.0
	var pair_width := bar_width * 2.0 + gap
	var left := -pair_width * 0.5 + float(slot) * (bar_width + gap)
	var right := left + bar_width
	name_label.offset_left = left
	name_label.offset_right = right
	bar.offset_left = left
	bar.offset_right = right
	chip.offset_right = bar_width - 1.0
	fill.offset_right = bar_width - 1.0
	shield_label.offset_left = left
	shield_label.offset_right = right
	shield_bar.offset_left = left
	shield_bar.offset_right = right
	shield_chip.offset_right = bar_width - 1.0
	shield_fill.offset_right = bar_width - 1.0


func _process(delta: float) -> void:
	if not _filling and _chip_ratio > _ratio:
		if _chip_wait > 0.0:
			_chip_wait -= delta
		else:
			_set_fills(_ratio, move_toward(_chip_ratio, _ratio, chip_speed * delta))
	if _shield_active and _shield_chip_ratio > _shield_ratio:
		if _shield_chip_wait > 0.0:
			_shield_chip_wait -= delta
		else:
			_set_shield_fills(_shield_ratio, move_toward(_shield_chip_ratio, _shield_ratio, chip_speed * delta))


func _on_health_changed(current: float, maximum: float) -> void:
	_filling = false
	_chip_wait = chip_delay
	_set_fills(clampf(current / maxf(maximum, 1.0), 0.0, 1.0), _chip_ratio)


func _on_shield_health_changed(current: float, maximum: float) -> void:
	if not _shield_active:
		show_shield(maximum)
	_shield_chip_wait = chip_delay
	_set_shield_fills(clampf(current / maxf(maximum, 1.0), 0.0, 1.0), _shield_chip_ratio)


func _on_boss_died() -> void:
	hide_shield()
	_set_fills(0.0, _chip_ratio)
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_property(root, "modulate:a", 0.0, 0.8)
	tween.tween_callback(queue_free)


func _set_fills(ratio: float, chip_ratio: float) -> void:
	_ratio = ratio
	_chip_ratio = maxf(chip_ratio, ratio)
	var bar_width := maxf(bar.size.x, bar.offset_right - bar.offset_left)
	var inner_width := bar_width - 2.0
	fill.size.x = roundf(inner_width * _ratio)
	fill.visible = fill.size.x > 0.0
	chip.size.x = roundf(inner_width * _chip_ratio)
	chip.visible = chip.size.x > 0.0


func _set_shield_fills(ratio: float, chip_ratio: float) -> void:
	_shield_ratio = ratio
	_shield_chip_ratio = maxf(chip_ratio, ratio)
	var bar_width := maxf(shield_bar.size.x, shield_bar.offset_right - shield_bar.offset_left)
	var inner_width := bar_width - 2.0
	shield_fill.size.x = roundf(inner_width * _shield_ratio)
	shield_fill.visible = shield_fill.size.x > 0.0
	shield_chip.size.x = roundf(inner_width * _shield_chip_ratio)
	shield_chip.visible = shield_chip.size.x > 0.0
