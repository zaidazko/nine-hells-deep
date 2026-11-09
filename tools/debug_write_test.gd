extends SceneTree
func _initialize() -> void:
	for p in [
		"/Users/zaid/nine-hells-deep/.cursor/debug-35649d.log",
		"/Users/zaid/nine-hells-deep/debug-35649d.log",
		"user://debug-35649d.log",
		"res://debug-35649d.log",
	]:
		var f := FileAccess.open(p, FileAccess.WRITE)
		print(p, " open=", f != null, " err=", FileAccess.get_open_error())
		if f:
			f.store_line("{\"ok\":true,\"path\":\"" + p + "\"}")
			f.close()
	quit()
