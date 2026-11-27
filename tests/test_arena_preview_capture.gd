extends SceneTree


func _initialize() -> void:
	call_deferred("_run_test")


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _run_test() -> void:
	var catalog := load("res://src/resources/arena_catalog.tres") as ArenaCatalog
	var arenas := catalog.get_valid_arenas()
	if not _expect(arenas.size() == 4, "Expected four arenas with captured previews."):
		return
	var images_by_level: Dictionary = {}
	for arena_data: ArenaData in arenas:
		var preview_path := "res://assets/sprites/arena/previews/%s.png" % arena_data.id
		if not _expect(
			arena_data.preview_texture != null
			and arena_data.preview_texture.resource_path == preview_path
			and FileAccess.file_exists(preview_path),
			"Arena %s does not reference its generated preview PNG." % arena_data.id
		):
			return
		var image := Image.new()
		var load_error := image.load(ProjectSettings.globalize_path(preview_path))
		if not _expect(
			load_error == OK
			and image.get_width() == roundi(arena_data.playable_bounds.size.x)
			and image.get_height() == roundi(arena_data.playable_bounds.size.y),
			"Arena %s preview does not match its playable bounds." % arena_data.id
		):
			return
		if not _expect(
			_has_visible_geometry(image),
			"Arena %s preview is blank or contains only its background." % arena_data.id
		):
			return
		images_by_level[arena_data.id] = image.get_data()
	if not _expect(
		images_by_level["primary-flat"] != images_by_level["classic"]
		and images_by_level["classic"] != images_by_level["sky-towers"],
		"Arena previews do not reflect their different geometries."
	):
		return
	print("Native-resolution arena preview resources match all four playable bounds.")
	quit()


func _has_visible_geometry(image: Image) -> bool:
	var background := image.get_pixel(0, 0)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y) != background:
				return true
	return false
