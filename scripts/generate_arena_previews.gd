extends SceneTree

const OUTPUT_DIRECTORY := "res://assets/sprites/arena/previews"


func _initialize() -> void:
	call_deferred("_generate_previews")


func _generate_previews() -> void:
	var catalog := load("res://src/resources/arena_catalog.tres") as ArenaCatalog
	var output_absolute_path := ProjectSettings.globalize_path(OUTPUT_DIRECTORY)
	var directory_error := DirAccess.make_dir_recursive_absolute(output_absolute_path)
	if directory_error != OK:
		push_error("Could not create arena preview directory: %s." % error_string(directory_error))
		quit(1)
		return
	for arena_data: ArenaData in catalog.get_valid_arenas():
		var viewport := SubViewport.new()
		viewport.size = Vector2i(
			roundi(arena_data.playable_bounds.size.x),
			roundi(arena_data.playable_bounds.size.y)
		)
		viewport.transparent_bg = false
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var map := arena_data.map_scene.instantiate()
		if not map is Node2D:
			push_error("Arena %s preview scene root must be Node2D." % arena_data.id)
			viewport.queue_free()
			quit(1)
			return
		viewport.add_child(map)
		await process_frame
		await process_frame
		var texture := viewport.get_texture()
		if texture == null:
			push_error("Arena %s preview viewport produced no texture." % arena_data.id)
			viewport.queue_free()
			quit(1)
			return
		var image: Image = texture.get_image()
		if image == null or image.is_empty():
			push_error(
				"Could not read the %s preview. Run this script with a display-backed renderer."
				% arena_data.id
			)
			viewport.queue_free()
			quit(1)
			return
		var output_path := "%s/%s.png" % [OUTPUT_DIRECTORY, arena_data.id]
		var save_error := image.save_png(output_path)
		if save_error != OK:
			push_error("Could not save arena preview %s: %s." % [output_path, error_string(save_error)])
			viewport.queue_free()
			quit(1)
			return
		print("%s: captured %dx%d pixels to %s." % [
			arena_data.id,
			image.get_width(),
			image.get_height(),
			output_path,
		])
		viewport.queue_free()
		await process_frame
	quit()
