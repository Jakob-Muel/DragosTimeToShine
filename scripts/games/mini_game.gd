class_name MiniGame
extends Node3D
## What the three mini games share: the player's dragon, hearts, score, camera, sun, puffs of dust and the crowds.
## A game plays in play(), which gets small even steps, and draws in show_frame(). Arcade starts and stops it.

signal ended(won: bool)
signal sounded(id: String)
signal toasted(key: String, value: String)

const GAMES := "res://assets/games/"
const WORLD := "res://assets/world/"
const SAFE_TIME := 1.6
const STEP := 1.0 / 60.0
## One repeat of the endless meadow, in world units.
const MEADOW := 64.0

static var _meadow_map: ImageTexture

var den: Node3D
var camera := Camera3D.new()
var field := Node3D.new()      ## holds everything that moves along with the player
var dragon := DragonModel.new()
var motion := DragonMotion.new()
var sun := DirectionalLight3D.new()
var paint: ShaderMaterial
var view := Vector2(300, 650)  ## screen size in menu units
var hearts := 3
var most_hearts := 3
var score := 0
var coins := 0
var clock := 0.0
var safe := 0.0                ## seconds left in which nothing can hurt the dragon
var over := false
var stick := Vector2.ZERO      ## where the finger or the keys steer to
var sky_drop := 0.0            ## moves the painted horizon down
var px := 12.0                 ## screen units per world unit where the dragon plays

var _flocks := {}
var _bits: Array[Dictionary] = []
var _bit_mesh := MultiMeshInstance3D.new()
var _shake := 0.0
var _rest := 0.0
var _ink: ShaderMaterial


func setup(new_den: Node3D) -> void:
	den = new_den
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	paint = den.world.paint.duplicate()
	paint.set_shader_parameter("ground_map", meadow_map())
	paint.set_shader_parameter("bounds", Vector4(0, MEADOW, 0, MEADOW))
	paint.set_shader_parameter("flashes", 1.0)
	add_child(field)
	field.add_child(dragon)
	dragon.show_dragon(den.genes)
	motion.setup(dragon)
	motion.resting = false
	camera.near = 1.0
	camera.far = 400.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	den.view.add_child(camera)
	# The same outlines as in the den, drawn farther away because this camera stands farther away.
	var ink: MeshInstance3D = den.camera.get_child(0).duplicate()
	_ink = ink.material_override.duplicate()
	ink.material_override = _ink
	camera.add_child(ink)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 2.5
	sun.look_at_from_position(Vector3(-0.62, 0.98, 0.58), Vector3.ZERO)
	add_child(sun)
	_make_bits()
	build()
	advance(0.0)


func _exit_tree() -> void:
	camera.queue_free()


# --- for each game to fill in ----------------------------------------------------

func build() -> void: pass
func play(_delta: float) -> void: pass
func show_frame(_delta: float) -> void: pass
func press(_point: Vector2) -> void: pass
func drag(_by: Vector2) -> void: pass
## The first words on the screen.
func hint() -> String: return ""


# --- running -------------------------------------------------------------------

func advance(delta: float) -> void:
	view = den.camera.view_size
	# Even steps, so the game feels the same on fast and slow phones. A very slow one plays in slow motion.
	_rest = minf(_rest + delta, STEP * 6.0)
	while _rest >= STEP and not over:
		_rest -= STEP
		clock += STEP
		safe = maxf(0.0, safe - STEP)
		play(STEP)
	_shake = maxf(0.0, _shake - delta * 2.5)
	show_frame(delta)
	motion.update(delta)
	dragon.visible = safe <= 0.0 or over or fmod(safe, 0.22) < 0.15
	_show_bits(delta)
	den.world.sky.global_position = camera.global_position - Vector3(0, sky_drop, 0)
	RenderingServer.global_shader_parameter_set("hero_position", dragon.global_position)


## Takes a heart. Returns false if the dragon was safe just now.
func hurt() -> bool:
	if safe > 0.0 or over:
		return false
	hearts -= 1
	safe = SAFE_TIME
	_shake = 1.0
	sounded.emit("ouch")
	Input.vibrate_handheld(40)
	if hearts <= 0:
		finish(false)
	return true


func finish(won: bool) -> void:
	if not over:
		over = true
		ended.emit(won)


## Stands the camera so that `focus` is in the middle and one world unit there is `px` screen units.
func aim(focus: Vector3, pitch: float, fov: float) -> void:
	var distance := view.y / px / (2.0 * tan(deg_to_rad(fov) / 2.0))
	camera.fov = fov
	var jolt := Vector3(sin(clock * 71.0), sin(clock * 83.0 + 1.0), 0) * _shake * _shake * 0.45
	camera.look_at_from_position(focus + jolt + Vector3(0, sin(pitch), cos(pitch)) * distance, focus + jolt)
	_ink.set_shader_parameter("fade", Vector2(distance * 1.1, distance * 2.2))
	sun.directional_shadow_max_distance = distance * 1.6


## Where a ray through a point on the screen meets the level at this height.
func on_level(point: Vector2, height := 0.0) -> Vector3:
	var pixel: Vector2 = point * Vector2(den.view.size) / view
	var from := camera.project_ray_origin(pixel)
	var way := camera.project_ray_normal(pixel)
	return from + way * ((height - from.y) / way.y)


# --- looks ---------------------------------------------------------------------

## The crowd for one mesh, made when first asked for.
func flock(id: String, most := 64, shadows := true, where: Node3D = null, look: Material = null) -> Flock:
	if not _flocks.has(id):
		var path := GAMES + id + ".res"
		_flocks[id] = Flock.new(path if ResourceLoader.exists(path) else WORLD + id + ".res", look if look else paint, most, shadows)
		(where if where else self).add_child(_flocks[id])
	return _flocks[id]


func mesh(id: String, where: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var path := GAMES + id + ".res"
	node.mesh = load(path if ResourceLoader.exists(path) else WORLD + id + ".res")
	node.material_override = paint
	where.add_child(node)
	return node


## A flat piece of meadow. The shader paints it by where it lies in the world, so it can follow the player unseen.
func meadow(size: Vector2) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		tool.set_color(Color8(50, 255, 0, 0))
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(corner.x * size.x, 0, corner.y * size.y) / 2.0)
	node.mesh = tool.commit()
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## A map like the den's, but it repeats in every direction: darker patches of grass and islands of sand, no water.
static func meadow_map() -> ImageTexture:
	if _meadow_map == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.seed = 5
		noise.frequency = 0.028
		noise.fractal_octaves = 2
		var patches := noise.get_seamless_image(256, 256)
		noise.seed = 11
		noise.frequency = 0.020
		var sand := noise.get_seamless_image(256, 256)
		var map := Image.create_empty(256, 256, false, Image.FORMAT_RGB8)
		for x in 256:
			for y in 256:
				map.set_pixel(x, y, Color(patches.get_pixel(x, y).r, 1.0, clampf(0.5 + (0.90 - sand.get_pixel(x, y).r) * 1.6, 0.0, 1.0)))
		_meadow_map = ImageTexture.create_from_image(map)
	return _meadow_map


## Always the same dice for the same spot, so the landscape stays put when the player comes back.
static func dice(x: int, y: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(x, y, 77))
	return rng


# --- puffs and sparkles ----------------------------------------------------------

func _make_bits() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	ball.material = look
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = ball
	many.instance_count = 160
	many.visible_instance_count = 0
	_bit_mesh.multimesh = many
	_bit_mesh.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5))
	_bit_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	field.add_child(_bit_mesh)


func puff(at: Vector3, amount: int, color: Color, force := 4.0, size := 0.55) -> void:
	for i in amount:
		if _bits.size() >= 160:
			return
		var way := Vector3(randfn(0, 1), randfn(0.3, 0.8), randfn(0, 1)).normalized() * force * randf_range(0.5, 1.2)
		var life := randf_range(0.28, 0.5)
		_bits.append({"at": at, "way": way, "life": life, "left": life, "color": color.lightened(randf() * 0.35), "size": size * randf_range(0.6, 1.2)})


func _show_bits(delta: float) -> void:
	var many := _bit_mesh.multimesh
	var shown := 0
	for bit in _bits:
		bit.left -= delta
		if bit.left <= 0.0:
			continue
		bit.way *= exp(-3.5 * delta)
		bit.at += bit.way * delta
		many.set_instance_transform(shown, Transform3D(Basis.from_scale(Vector3.ONE * bit.size * sqrt(bit.left / bit.life)), bit.at))
		many.set_instance_color(shown, bit.color)
		shown += 1
	many.visible_instance_count = shown
	_bits = _bits.filter(func(bit: Dictionary) -> bool: return bit.left > 0.0)
