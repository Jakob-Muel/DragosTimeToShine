class_name DenWorld
extends Node3D
## Sets up the den from assets/world/: meshes, places, walls to bump into, sun and sky.

const PATH := "res://assets/world/"
## Four tones per material: deep shadow, shadow, sunlit, highlight. Open ground also has: dark patch, shadow, shadow patch.
const RAMPS: Array[Array] = [
	["2f7a45", "3f9e4a", "6fcf5a", "97e36c", "5cbd52", "4b9f58", "418f52"],  # grass
	["8a6040", "c9995e", "e6c280", "f2d79a", "d9b272", "a98a72", "a07f68"],  # path
	["256b22", "46992c", "7cc64a", "b4ee6a"],  # leaves
	["3a201d", "593426", "8a5638", "ad7748"],  # bark
	["593426", "8c5c3e", "b58c5e", "d0a878", "a77c52", "7a5140", "6c4638"],  # earth
	["40393f", "8a7f90", "b3abb5", "dcd3dc"],  # cave stones
	["180b20", "180b20", "180b20", "19122d"],  # dark
	["4c5270", "7c84a2", "a9b1c6", "d3dbea"],  # rock
	["1c4aa8", "2f7ecf", "59b6ff", "dff8ff"],  # blue crystal
	["a8581c", "f0a02b", "ffd83f", "ffffb8"],  # yellow crystal
	["276f2c", "3f9040", "63b144", "8fd650"],  # moss
	["8a9ac8", "c4d2ee", "ffffff", "ffffff"],  # white flower
	["a8386e", "e0609a", "ff94c0", "ffc4de"],  # pink flower
	["12453a", "1f6a48", "3a9a56", "74c868"],  # pine
	# from here on for the mini games, see games_export.py
	["7a1430", "b8283a", "ee4f42", "ff9a7a"],  # red
	["a8361c", "dc5a22", "ff8f33", "ffc569"],  # orange
	["b07f58", "dfb98a", "fff0cf", "ffffff"],  # cream
	["b9c4e6", "e3e9fa", "ffffff", "ffffff"],  # eye white
	["150c24", "2a1b40", "443058", "6d5688"],  # ink
	["2a2f6e", "4050a0", "6f86d6", "a4bcf4"],  # dusk
	["46567e", "6b80ac", "9db3d6", "d5e3f5"],  # storm cloud
	["ff9a2c", "ffc63c", "ffe978", "fffbd8"],  # fire
	["ffcf3a", "ffe35a", "fff6a8", "ffffff"],  # bolt
	["a01a5c", "e23c86", "ff78b0", "ffc2dc"],  # heart
	["a9c8ec", "d3e6fa", "ffffff", "ffffff"],  # white cloud
]
## Trunk width, for bumping into trees.
const TRUNK := 0.42
const WATER_LEVEL := -0.16

var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH + "layout.json"))
var paint := ShaderMaterial.new()
var sky: MeshInstance3D


func _ready() -> void:
	paint.shader = preload("res://shaders/world.gdshader")
	paint.set_shader_parameter("ramps", _ramp_texture())
	var ground_map: Texture2D = load(PATH + "ground_map.png")
	var b: Array = layout.bounds
	var bounds := Vector4(b[0], b[1], b[2], b[3])
	paint.set_shader_parameter("ground_map", ground_map)
	paint.set_shader_parameter("bounds", bounds)
	for id: String in ["ground", "cave"]:
		_solid(_mesh(id, Transform3D.IDENTITY), 1)
	_close_cave()
	for thing: Array in layout.things:
		var at := Vector3(thing[1], 0, thing[2])
		at.y = ground_height(at)
		var size: float = thing[4]
		var place := Transform3D(Basis(Vector3.UP, thing[3]).scaled(Vector3.ONE * size), at - Vector3(0, 0.06, 0))
		var kind: String = thing[0]
		var node := _mesh(kind, place)
		if kind.begins_with("rock"):
			_solid(node, 1)
		elif kind.begins_with("tree") or kind == "pine":
			_post(at, TRUNK * size, 3.0)
		elif kind.begins_with("crystal"):
			_post(at, 0.38 * size, 0.8 * size)
	_scatter()
	_water(ground_map, bounds)
	_sun()
	sky = MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 150.0
	dome.height = 300.0
	dome.radial_segments = 32
	dome.rings = 16
	sky.mesh = dome
	var sky_paint := ShaderMaterial.new()
	sky_paint.shader = preload("res://shaders/sky.gdshader")
	sky.material_override = sky_paint
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(sky)


## How far out a point is: 1 at the edge of the clearing.
func rim(at: Vector3) -> float:
	return Vector2(at.x / layout.rim[0], at.z / layout.rim[1]).length()


## Moves a point back inside the clearing.
func inside(at: Vector3, edge := 0.93) -> Vector3:
	var r := rim(at)
	return at if r <= edge else Vector3(at.x * edge / r, at.y, at.z * edge / r)


func in_pond(at: Vector3) -> bool:
	return at.y < WATER_LEVEL and Vector2(at.x - layout.pond[0], at.z - layout.pond[1]).length() < 4.0


## The height of the bare ground, read from its mesh (a regular grid).
var _heights: PackedFloat32Array
var _columns := 0
var _cell := 0.4

func ground_height(at: Vector3) -> float:
	if _heights.is_empty():
		var mesh: ArrayMesh = load(PATH + "ground.res")
		var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		_columns = 1
		while absf(points[_columns].z - points[0].z) < 0.01:
			_columns += 1
		_cell = points[1].x - points[0].x
		_heights.resize(points.size())
		for i in points.size():
			_heights[i] = points[i].y
	var b: Array = layout.bounds
	var rows := _heights.size() / _columns
	var x := clampf((at.x - b[0]) / _cell, 0.0, _columns - 1.001)
	var z := clampf((at.z - b[2]) / _cell, 0.0, rows - 1.001)
	var i := int(z) * _columns + int(x)
	var u := x - floorf(x)
	return lerpf(lerpf(_heights[i], _heights[i + 1], u), lerpf(_heights[i + _columns], _heights[i + _columns + 1], u), z - floorf(z))


func _ramp_texture() -> ImageTexture:
	var image := Image.create_empty(8, RAMPS.size(), false, Image.FORMAT_RGB8)
	for row in RAMPS.size():
		for column in 8:
			image.set_pixel(column, row, Color(RAMPS[row][mini(column, RAMPS[row].size() - 1)]))
	return ImageTexture.create_from_image(image)


func _mesh(id: String, place: Transform3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = load(PATH + id + ".res")
	node.material_override = paint
	node.transform = place
	add_child(node)
	return node


func _solid(node: MeshInstance3D, layer: int) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	# Bake the size into the shape: scaled bodies do not collide well.
	var faces := node.mesh.get_faces()
	for i in faces.size():
		faces[i] = node.transform * faces[i]
	var solid := ConcavePolygonShape3D.new()
	solid.backface_collision = true
	solid.set_faces(faces)
	shape.shape = solid
	body.collision_layer = layer
	body.add_child(shape)
	add_child(body)


## Trees and crystals stop the dragon but not the camera.
func _post(at: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var post := CylinderShape3D.new()
	post.radius = radius
	post.height = height
	shape.shape = post
	body.collision_layer = 2
	body.position = at + Vector3(0, height / 2.0, 0)
	body.add_child(shape)
	add_child(body)


## The dragon can step into the cave mouth but not through its dark back wall.
func _close_cave() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(5, 5, 0.4)
	shape.shape = wall
	body.collision_layer = 1
	body.position = Vector3(layout.cave[0], 2.0, layout.cave[1] + 2.6)
	body.add_child(shape)
	add_child(body)


## Grass tufts and flowers, drawn in one go per kind.
func _scatter() -> void:
	var groups := {}
	for plant: Array in layout.scatter:
		groups.get_or_add(plant[0], []).append(plant)
	for kind: String in groups:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = load(PATH + kind + ".res")
		many.instance_count = groups[kind].size()
		for i in many.instance_count:
			var plant: Array = groups[kind][i]
			var at := Vector3(plant[1], 0, plant[2])
			at.y = ground_height(at)
			many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, plant[3]).scaled(Vector3.ONE * plant[4] as Vector3), at))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.material_override = paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _water(ground_map: Texture2D, bounds: Vector4) -> void:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(9, 8)
	node.mesh = plane
	var look := ShaderMaterial.new()
	look.shader = preload("res://shaders/water.gdshader")
	look.set_shader_parameter("ground_map", ground_map)
	look.set_shader_parameter("bounds", bounds)
	node.material_override = look
	node.position = Vector3(layout.pond[0], WATER_LEVEL, layout.pond[1])
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func _sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(-0.62, 0.98, 0.58), Vector3.ZERO)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 52.0
	sun.directional_shadow_split_1 = 0.3
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.4
	add_child(sun)
