extends SceneTree
## Packs the meshes made by art-source/ into compressed Godot files.
## godot --headless --path . --script res://tools/build_meshes.gd -- DRAGON_DIR WORLD_DIR GAMES_DIR
## Use - for a folder that has not changed.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] != "-":
		_pack_all(args[0], "res://assets/dragons/", true)
		DirAccess.copy_absolute(args[0].path_join("rigs.json"), ProjectSettings.globalize_path("res://assets/dragons/rigs.json"))
	if args[1] != "-":
		_pack_all(args[1], "res://assets/world/", false)
		for name in ["layout.json", "ground_map.png"]:
			DirAccess.copy_absolute(args[1].path_join(name), ProjectSettings.globalize_path("res://assets/world/" + name))
	if args.size() > 2:
		_pack_all(args[2], "res://assets/games/", false)
	quit()


func _pack_all(from: String, to: String, rigged: bool) -> void:
	for name in DirAccess.get_files_at(from):
		if name.ends_with(".bin"):
			_pack(from.path_join(name), to + name.replace(".bin", ".res"), rigged)


func _pack(from: String, to: String, rigged: bool) -> void:
	var file := FileAccess.open(from, FileAccess.READ)
	var count := file.get_32()
	var index_count := file.get_32()
	var painted := rigged and file.get_32() == 1
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(count * 12).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(count * 12).to_vector3_array()
	if rigged:
		arrays[Mesh.ARRAY_BONES] = file.get_buffer(count * 16).to_int32_array()
		arrays[Mesh.ARRAY_WEIGHTS] = file.get_buffer(count * 16).to_float32_array()
	arrays[Mesh.ARRAY_COLOR] = file.get_buffer(count * 16).to_color_array()
	var flags := 0
	if painted:
		arrays[Mesh.ARRAY_CUSTOM0] = file.get_buffer(count * 16).to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM1] = file.get_buffer(count * 16).to_float32_array()
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(index_count * 4).to_int32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var error := ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save " + to)
