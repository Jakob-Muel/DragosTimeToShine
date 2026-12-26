class_name Flock
extends MultiMeshInstance3D
## Many copies of one mesh, drawn in one go. Fill it anew every frame: clear(), put() for each one, show_all().

var count := 0


func _init(id: String, paint: Material, most: int, shadows := true) -> void:
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true  # left white; without it the renderer blackens the mesh's own colours
	multimesh.mesh = load(id)
	multimesh.instance_count = most
	for i in most:
		multimesh.set_instance_color(i, Color.WHITE)
	multimesh.visible_instance_count = 0
	material_override = paint
	custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if not shadows:
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	count = 0


## flash: 1 paints it white, for a moment after a hit.
func put(at: Vector3, turn := 0.0, size := Vector3.ONE, flash := 0.0, tilt := 0.0) -> void:
	put_as(Transform3D(Basis.from_euler(Vector3(tilt, turn, 0)).scaled_local(size), at), flash)


func put_as(place: Transform3D, flash := 0.0) -> void:
	if count >= multimesh.instance_count:
		return
	multimesh.set_instance_transform(count, place)
	multimesh.set_instance_custom_data(count, Color(flash, 0, 0, 0))
	count += 1


func show_all() -> void:
	multimesh.visible_instance_count = count
