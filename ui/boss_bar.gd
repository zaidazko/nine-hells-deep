extends CanvasLayer

# Bottom-of-screen boss health bar. The lighter chip trails the real fill so big hits read clearly.

@export var intro_fill_time: float = 1.0
## How long the chip waits after a hit before it starts draining.
@export var chip_delay: float = 0.35
## Fraction of the bar the chip drains per second.
@export var chip_speed: float = 0.6

@onready var root: Control = $Root
@onready var bar: Panel = $Root/Bar
@onready var chip: ColorRect = $Root/Bar/Chip
@onready var fill: ColorRect = $Root/Bar/Fill
@onready var name_label: Label = $Root/NameLabel

var _ratio: float = 1.0
var _chip_ratio: float = 1.0
var _chip_wait: float = 0.0
var _filling := false


func _ready() -> void:
	root.hide()


func show_for(boss: Node, display_name: String = "BLACK KNIGHT") -> void:
	name_label.text = display_name
	boss.health_changed.connect(_on_health_changed)
	boss.died.connect(_on_boss_died)
	root.show()
	_filling = true
	_set_ratios(0.0, 0.0)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: _set_ratios(value, value), 0.0, 1.0, intro_fill_time)
	tween.tween_callback(func() -> void: _filling = false)


func _process(delta: float) -> void:
	if _filling or _chip_ratio <= _ratio:
		return
	if _chip_wait > 0.0:
		_chip_wait -= delta
		return
	_set_ratios(_ratio, move_toward(_chip_ratio, _ratio, chip_speed * delta))


func _on_health_changed(current: float, maximum: float) -> void:
	_filling = false
	_chip_wait = chip_delay
	_set_ratios(clampf(current / maxf(maximum, 1.0), 0.0, 1.0), _chip_ratio)


func _on_boss_died() -> void:
	_set_ratios(0.0, _chip_ratio)
	var tween := create_tween()
	tween.tween_interval(0.6)
	tween.tween_property(root, "modulate:a", 0.0, 0.8)
	tween.tween_callback(queue_free)


# Fills sit 1px inside the bar so the gray border stays visible.
func _set_ratios(ratio: float, chip_ratio: float) -> void:
	_ratio = ratio
	_chip_ratio = maxf(chip_ratio, ratio)
	var inner_width := bar.size.x - 2.0
	fill.size.x = roundf(inner_width * _ratio)
	fill.visible = fill.size.x > 0.0
	chip.size.x = roundf(inner_width * _chip_ratio)
	chip.visible = chip.size.x > 0.0
