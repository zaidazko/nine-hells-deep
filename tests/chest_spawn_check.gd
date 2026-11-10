extends SceneTree

func _initialize() -> void:
	go.call_deferred()


func go() -> void:
	var limbo: Node = load("res://levels/limbo/limbo.tscn").instantiate()
	root.add_child(limbo)
	current_scene = limbo
	await process_frame
	await process_frame
	var chests := get_nodes_in_group("boon_chests")
	print("LIMBO CHESTS %d" % chests.size())
	assert(chests.size() == 3)
	print("SPAWN OK")
	quit()
