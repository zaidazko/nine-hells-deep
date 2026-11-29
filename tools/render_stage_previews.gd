extends SceneTree

## Regenerate menu thumbnails from authored map tiles without running level scripts.
## Godot --path . --rendering-method gl_compatibility --script res://tools/render_stage_previews.gd
const OUTPUT_DIR := "res://assets/ui/stage_previews"
## Wider framing reveals landmarks around the open maps' safe spawn clearings.
const FRAMING := {
	"limbo": [Vector2(0, -160), 0.25],
	"lust": [Vector2(0, -160), 0.25],
	"gluttony": [Vector2(120, -360), 0.25],
	"heresy": [Vector2(0, -300), 0.25],
	"fraud": [Vector2(0, -320), 0.20],
}


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	for stage_path: String in RunState.STAGE_PATHS:
		var scene: PackedScene = load(stage_path)
		var state := scene.get_state()
		var viewport := SubViewport.new()
		viewport.size = Vector2i(384, 96)
		viewport.world_2d = World2D.new()
		viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var focus := Vector2.ZERO
		for index in state.get_node_count():
			var node_name := str(state.get_node_name(index))
			var node_type := str(state.get_node_type(index))
			if node_name == "Player" or node_name == "BossSpawn":
				# Prefer the arena over the entrance corridor for the Wrath boss.
				if node_name == "Player" and stage_path.contains("wrath"):
					continue
				for property in state.get_node_property_count(index):
					if state.get_node_property_name(index, property) == &"position":
						focus = state.get_node_property_value(index, property)
			if node_type != "TileMapLayer" and node_type != "CanvasModulate":
				continue
			var visual: Node = TileMapLayer.new() if node_type == "TileMapLayer" else CanvasModulate.new()
			for property in state.get_node_property_count(index):
				var property_name := state.get_node_property_name(index, property)
				if property_name != &"script":
					visual.set(property_name, state.get_node_property_value(index, property))
			if visual is TileMapLayer:
				visual.collision_enabled = false
				visual.navigation_enabled = false
			viewport.add_child(visual)
		var camera := Camera2D.new()
		var framing: Array = FRAMING.get(stage_path.get_file().get_basename(), [Vector2.ZERO, 0.5])
		camera.position = focus + framing[0]
		camera.zoom = Vector2.ONE * framing[1]
		viewport.add_child(camera)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var output := "%s/%s.png" % [OUTPUT_DIR, stage_path.get_file().get_basename()]
		assert(viewport.get_texture().get_image().save_png(output) == OK)
		print("Rendered ", output)
		viewport.queue_free()
		await process_frame
	quit()
