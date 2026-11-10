extends Node2D

## Layout example only: walk around with the movement-only mannequin (F6).
func _ready() -> void:
	# Keep physical walls active while hiding the editor's pink paint guide.
	$Blockers.self_modulate.a = 0.0
	$PreviewPlayer.global_position = $PlayerSpawn.global_position
