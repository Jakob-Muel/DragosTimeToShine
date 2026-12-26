extends Node3D
## The den. Look after the dragon from above, build with rocks, or run around as the dragon, all in the same place.

enum State { IDLE, WALK, EAT, HAPPY }

## The short side of the screen always shows about this many menu units.
const SHORT_SIDE := 294
const LONG_SIDE := 420
## How fine the 3D picture is: its short side in pixels. A phone that cannot keep up gets the next smaller one.
const SHARPNESS: Array[int] = [800, 640, 480]
const SLOW_FRAME := 1.0 / 42.0
const WALK := 1.7
const TROT := 3.8
const EAT_TIME := 2.0
const DRAGON_PATH := "user://den_dragon.json"
const KEYS := {
	KEY_W: Vector2.UP, KEY_UP: Vector2.UP, KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT,
}

var care := Care.new()
var world := DenWorld.new()
var hero := Hero.new()
var camera := DenCamera.new()
var builder := Builder.new()
var arcade := Arcade.new()
var genes: DragonGenes
var dragon_path := DRAGON_PATH
var state := State.IDLE
var target := Vector3.ZERO
var riding := false
var brushing := false
var brush_pos := Vector2(-999, -999)
## Berries lying in the den: node, ground position, height, fall speed, bites taken.
var berries: Array[Dictionary] = []
## Hearts, sparks and crumbs, in menu units. Drawn by the HUD.
var particles: Array[Dictionary] = []

## Tests turn this off to always see the finest picture.
var adapt := true

var _sharpness := 0
var _frames := 0
var _frames_since := 0
var _measured := false
var _wait := 3.0
var _state_time := 0.0
var _stuck := 0.0
var _flash := 0.0
var _shine_step := 0.0
var _save_in := 20.0
var _splash_in := 0.0
var _sounds := {}
var _dust: Array[CPUParticles3D] = []
var _next_dust := 0
var _blob := MeshInstance3D.new()

## The 3D picture. The menu is drawn over it in full screen resolution.
@onready var view: SubViewport = $View
@onready var hud: Node2D = $HudLayer/Hud


func _ready() -> void:
	for id: String in ["tap", "drop", "munch", "shine", "happy", "level", "jump", "land", "step", "splash"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/%s.wav" % id)
		player.max_polyphony = 3
		if id == "step":
			player.volume_db = -11.0
		add_child(player)
		_sounds[id] = player
	add_child(world)
	hero.world = world
	add_child(hero)
	camera.world = world
	camera.hero = hero
	_make_screen()
	view.add_child(camera)
	camera.make_current()
	_make_effects()
	builder.world = world
	builder.hero = hero
	builder.camera = camera
	builder.keep_free = func() -> Array: return berries.map(func(berry: Dictionary) -> Vector3: return berry.at)
	builder.refused.connect(func(reason: String) -> void: hud.toast(reason))
	builder.changed.connect(func() -> void:
		play("land")
		if builder.picked:
			_puff(builder.picked.node.position, 10, Color("e6d2a4"), 3.0))
	genes = _load_dragon()
	hero.show_dragon(genes)
	hero.position = Vector3(0, world.ground_height(Vector3(0, 0, -2.2)), -2.2)
	hero.face(Vector3(0.75, 0, 1))
	add_child(builder)
	camera.jump_to_hero()
	hero.stepped.connect(_on_step)
	hero.landed.connect(_on_land)
	hero.jumped.connect(func() -> void:
		play("jump")
		_puff(hero.global_position, 5, Color("e6d2a4")))
	care.levelled_up.connect(_on_level_up)
	care.load_saved()
	hud.setup(self)
	hud.pressed.connect(_on_button)
	hud.jump.connect(func(down: bool) -> void:
		if down:
			hero.jump_pressed()
		else:
			hero.jump_released())
	add_child(arcade)
	arcade.setup(self)
	get_window().size_changed.connect(_fit)
	_fit()


## Shows the 3D picture with the buttons on top.
func _make_screen() -> void:
	get_window().disable_3d = true
	view.world_3d = get_world_3d()
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var picture := ColorRect.new()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/screen.gdshader")
	glass.set_shader_parameter("picture", view.get_texture())
	picture.material = glass
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(picture)


## The menu is laid out on a screen about 300 units wide, whatever the real size.
func _fit() -> void:
	var window := get_window()
	var small := mini(window.size.x, window.size.y)
	var large := maxi(window.size.x, window.size.y)
	var zoom := maxi(1, mini(small / SHORT_SIDE, large / LONG_SIDE))
	if window.size.x > window.size.y:
		zoom = maxi(1, window.size.y / 340)
	var game_size := window.size / zoom
	window.content_scale_size = game_size
	camera.view_size = game_size
	view.size = Vector2i(Vector2(window.size) * minf(1.0, float(SHARPNESS[_sharpness]) / small))


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT:
			if is_node_ready():
				care.save()
				hud.let_go()
				builder.cancel()
				hero.jump_released()
		NOTIFICATION_APPLICATION_RESUMED:
			care.load_saved()


func play(id: String) -> void:
	_sounds[id].play()


# --- input ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if arcade.is_open():
		arcade.input(event)
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if not hud.press(event.index, event.position) and not riding and event.index == 0:
				if builder.active:
					builder.press(event.position)
				else:
					_touch_den(event.position)
		else:
			if builder.active and event.index == 0:
				builder.release(event.position)
			hud.release(event.index, event.position)
			brush_pos = Vector2(-999, -999)
	elif event is InputEventScreenDrag:
		var look: Vector2 = hud.drag(event.index, event.position)
		if builder.active:
			if event.index == 0:
				var kind: String = hud.pull_out(event.index, event.position)
				if kind != "":
					builder.choose(kind)
					builder.drag_out(event.position)
				builder.drag(event.position)
		elif riding:
			camera.drag(look)
		elif brushing and brush_pos.x > -900:
			_groom(event.position, brush_pos.distance_to(event.position))
			brush_pos = event.position
	elif event is InputEventKey and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				if riding and event.pressed:
					hero.jump_pressed()
				else:
					hero.jump_released()
			KEY_V, KEY_TAB:
				if event.pressed:
					set_riding(not riding)
			KEY_B:
				if event.pressed and not riding:
					set_building(not builder.active)
			KEY_R:
				if event.pressed and builder.active:
					builder.turn_picked()
			KEY_DELETE, KEY_BACKSPACE:
				if event.pressed and builder.active:
					builder.remove_picked()


func _touch_den(point: Vector2) -> void:
	if brushing:
		brush_pos = point
	elif hits_dragon(point):
		pet()
	else:
		var pixel := camera.pixel(point)
		var from := camera.project_ray_origin(pixel)
		var ray := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(pixel) * 200.0, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit:
			walk_to(hit.position)


func _keys() -> Vector2:
	var way := Vector2.ZERO
	for key: int in KEYS:
		if Input.is_physical_key_pressed(key):
			way += KEYS[key]
	return way.limit_length()


func _on_button(id: String) -> void:
	play("tap")
	match id:
		"feed":
			brushing = false
			drop_berry()
		"groom":
			if care.needs.shine > 0.99 and not brushing:
				hud.toast("clean")
				return
			brushing = not brushing
			if brushing:
				_rest()
				hud.toast("brush_hint")
		"run", "den":
			set_riding(id == "run")
		"train":
			brushing = false
			_rest()
			arcade.open_menu()
		"build", "done":
			set_building(id == "build")
		"turn":
			builder.turn_picked()
		"remove":
			builder.remove_picked()
		"stone", "pillar", "wall", "boulder":
			builder.choose(id)
		"new":
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			show_dragon(DragonGenes.random(rng))
			play("drop")
		_:
			hud.toast("soon")


func screen_point(at: Vector3) -> Vector2:
	return camera.unproject_position(at) * camera.view_size / Vector2(view.size)


func hits_dragon(point: Vector2) -> bool:
	var at := screen_point(hero.global_position + Vector3(0, 1.0, 0))
	return Rect2(at - Vector2(44, 52), Vector2(88, 92)).has_point(point)


# --- things the player can do --------------------------------------------------

func set_riding(on: bool) -> void:
	if riding == on:
		return
	set_building(false)
	riding = on
	brushing = false
	brush_pos = Vector2(-999, -999)
	hud.let_go()
	hero.jump_released()
	hero.wish = Vector3.ZERO
	_rest()
	camera.set_riding(on)
	# Running is nicer with a wide picture, so the phone may be turned then.
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR if on else DisplayServer.SCREEN_PORTRAIT)
	if on:
		hud.toast("run_hint")


func set_building(on: bool) -> void:
	if builder.active == on:
		return
	builder.set_active(on)
	camera.set_building(on)
	hud.let_go()
	brushing = false
	brush_pos = Vector2(-999, -999)
	hero.wish = Vector3.ZERO
	_rest()  # the dragon waits where it is
	if on:
		hud.toast("build_hint")


func show_dragon(new_dragon: DragonGenes) -> void:
	genes = new_dragon
	hero.show_dragon(genes)
	_flash = 1.0
	for i in 14:
		_spark(screen_point(hero.global_position + Vector3(0, 1, 0)) + Vector2(randf_range(-45, 45), randf_range(-45, 40)), Color("fff6b0"))
	var file := FileAccess.open(dragon_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(genes.to_data()))
	hud.toast_text(genes.name + "!")


func pet() -> void:
	if state == State.EAT:
		return
	care.improve("love", 0.07)
	_cheer(3)


func walk_to(point: Vector3) -> void:
	if state == State.EAT or not berries.is_empty():
		return
	target = world.inside(point, 0.90)
	if flat(target - hero.global_position).length() > 0.5:
		state = State.WALK
		_state_time = 0.0
		_stuck = 0.0


func drop_berry() -> void:
	if care.needs.food > 0.97 and berries.is_empty():
		hud.toast("full")
		return
	if berries.size() >= 3:
		return
	# Somewhere open near the dragon, on ground that the player can see.
	var at := Vector3.ZERO
	for attempt in 30:
		at = Vector3(clampf(hero.global_position.x + randf_range(-3.4, 3.4), -3.4, 3.4), 0, clampf(hero.global_position.z + randf_range(-3.5, 4.5), -4.5, 11.0))
		at.y = world.ground_height(at)
		if not world.in_pond(at) and at.y < 0.6 and flat(at - hero.global_position).length() > 2.2 and _is_free(at):
			break
	var node := Sprite3D.new()
	node.texture = preload("res://assets/ui_berry.svg")
	node.pixel_size = 0.66 / 128.0
	node.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.region_enabled = true
	add_child(node)
	berries.append({"node": node, "at": at, "height": 9.0, "fall": 0.0, "bites": 0})
	_place_berry(berries[-1])
	play("drop")


func _is_free(at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at + Vector3(0, 1.1, 0)
	query.collision_mask = 3
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _place_berry(berry: Dictionary) -> void:
	var node: Sprite3D = berry.node
	var size := node.texture.get_size()
	var rows := ceilf(size.y * (1.0 - berry.bites / 3.0))
	node.visible = rows > 0
	node.region_rect = Rect2(0, size.y - rows, size.x, rows)
	node.position = berry.at + Vector3(0, berry.height + rows * node.pixel_size / 2.0, 0)


func _groom(point: Vector2, distance: float) -> void:
	if distance <= 0.0 or not hits_dragon(point):
		return
	care.improve("shine", minf(distance, 40.0) * 0.0007)
	_shine_step += distance
	if _shine_step > 26.0:
		_shine_step = 0.0
		_spark(point, Color("ffffff") if randf() < 0.5 else Color("8dfff0"))
		if not _sounds["shine"].playing:
			play("shine")
	if care.needs.shine >= 1.0:
		brushing = false
		brush_pos = Vector2(-999, -999)
		for i in 14:
			_spark(screen_point(hero.global_position + Vector3(0, 1, 0)) + Vector2(randf_range(-45, 45), randf_range(-45, 40)), Color("fff6b0"))
		_cheer(2)


func _cheer(hearts: int) -> void:
	state = State.HAPPY
	_state_time = 0.0
	hero.wish = Vector3.ZERO
	play("happy")
	var top := screen_point(hero.global_position + Vector3(0, 2.7, 0))
	for i in hearts:
		particles.append({"kind": "heart", "at": top + Vector2((i - (hearts - 1) / 2.0) * 22.0, -(i % 2) * 8), "speed": Vector2(0, -22), "life": 1.1 + i * 0.12, "age": -i * 0.12})


func _spark(at: Vector2, color: Color) -> void:
	particles.append({"kind": "spark", "at": at + Vector2(randf_range(-9, 9), randf_range(-9, 9)), "speed": Vector2(0, -10), "life": 0.55, "age": 0.0, "color": color})


func _on_level_up(level: int) -> void:
	play("level")
	hud.toast("level", str(level))
	for i in 18:
		_spark(screen_point(hero.global_position + Vector3(0, 1.2, 0)) + Vector2(randf_range(-55, 55), randf_range(-55, 40)), Color("ffe14a"))


# --- simulation ----------------------------------------------------------------

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


func _physics_process(delta: float) -> void:
	var keys := _keys()
	if riding:
		var stick: Vector2 = hud.stick if hud.stick != Vector2.ZERO else keys
		hero.pace = Hero.RUN
		hero.wish = camera.steer(stick)
		return
	if builder.active:
		hero.wish = Vector3.ZERO
		camera.pan(Vector3(keys.x, 0, keys.y) * 9.0 * delta)
		return
	if keys != Vector2.ZERO and state != State.EAT and berries.is_empty():
		state = State.IDLE
		_wait = 4.0
		hero.pace = TROT
		hero.wish = camera.to_ground(keys)
		return
	match state:
		State.WALK: _walk(delta)
		_: hero.wish = Vector3.ZERO


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	care.pass_time(delta)
	_save_in -= delta
	if _save_in <= 0.0:
		_save_in = 20.0
		care.save()
	_state_time += delta
	_watch_speed()
	for berry in berries:
		if berry.height > 0.0:
			berry.fall += 26.0 * delta
			berry.height = maxf(0.0, berry.height - berry.fall * delta)
			_place_berry(berry)
	match state:
		State.IDLE: _idle(delta)
		State.EAT: _eat()
		State.HAPPY:
			if _state_time > 1.0:
				_rest()
	hero.motion.eating = state == State.EAT and _state_time < EAT_TIME - 0.2
	hero.motion.cheering = state == State.HAPPY and _state_time < 0.89
	hero.motion.resting = state == State.IDLE and not brushing
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 4.0)
		hero.model.set_flash(ceilf(_flash * 4.0) / 4.0)
	for particle in particles:
		particle.age += delta
		if particle.age > 0.0:
			particle.at += particle.speed * delta
	particles = particles.filter(func(p: Dictionary) -> bool: return p.age < p.life)
	var at := hero.get_global_transform_interpolated().origin
	RenderingServer.global_shader_parameter_set("hero_position", at)
	_splash_in -= delta
	if world.in_pond(at) and hero.speed > 1.0 and _splash_in <= 0.0:
		_splash_in = 0.16
		_puff(Vector3(at.x, DenWorld.WATER_LEVEL, at.z), 5, Color("dff8ff"), 2.6)
	_show_landing_spot(at)


## Lowers the resolution of the 3D picture when the frames keep coming too slowly.
func _watch_speed() -> void:
	var now := Time.get_ticks_msec()
	_frames += 1
	if now - _frames_since < 3000:
		return
	var each := (now - _frames_since) / 1000.0 / _frames
	# The first seconds go to loading. Frames slower than 1 s mean that the app was in the background.
	if _measured and each > SLOW_FRAME and each < 1.0 and adapt and _sharpness < SHARPNESS.size() - 1:
		_sharpness += 1
		_fit()
	_measured = true
	_frames = 0
	_frames_since = now


func _rest() -> void:
	state = State.IDLE
	_state_time = 0.0
	_wait = randf_range(3.0, 6.0)


func _idle(delta: float) -> void:
	if riding or builder.active:
		return
	if not berries.is_empty():
		if berries[0].height <= 0.0:
			brushing = false
			target = berries[0].at
			state = State.WALK
			_state_time = 0.0
			_stuck = 0.0
		return
	if brushing:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(4.0, 8.0)
		walk_to(Vector3(randf_range(-3.2, 3.2), 0, clampf(hero.global_position.z + randf_range(-4.0, 4.0), -4.5, 9.0)))
		hero.pace = WALK


func _walk(delta: float) -> void:
	var way := flat(target - hero.global_position)
	var left := way.length()
	var to_berry := not berries.is_empty()
	var stop := hero.motion.eat_reach if to_berry else 0.25
	if _state_time == 0.0 or left > 3.5 or to_berry:
		hero.pace = TROT if left > 2.5 else WALK
	hero.wish = way.normalized()
	if left < stop + 0.9:
		hero.pace = minf(hero.pace, WALK)
	# A dragon that cannot get there gives up instead of pushing against a tree.
	_stuck = _stuck + delta if hero.speed < 0.5 and _state_time > 0.5 else 0.0
	if to_berry:
		var off := absf(wrapf(atan2(-way.x, -way.z) - hero.heading, -PI, PI))
		if left < stop - 0.25:
			# Too close to see it: step away first.
			hero.wish = hero.forward() if off > 1.2 else -way.normalized() * 0.6
		elif left < stop + 0.12:
			hero.wish *= 0.06 if off > 0.12 else 0.0
			if off <= 0.12 and hero.speed < 0.4:
				state = State.EAT
				_state_time = 0.0
		if _stuck > 1.2 or _state_time > 9.0:
			_stuck = 0.0
			_state_time = 0.0
			berries[0].at = hero.global_position + hero.forward() * stop
			berries[0].at.y = world.ground_height(berries[0].at)
			_place_berry(berries[0])
	elif left < stop or _stuck > 0.5:
		hero.wish = Vector3.ZERO
		_rest()


func _eat() -> void:
	if berries.is_empty():
		_rest()
		return
	var berry: Dictionary = berries[0]
	if berry.bites < 3 and _state_time > 0.55 + berry.bites * 0.45:
		berry.bites += 1
		play("munch")
		_place_berry(berry)
		var at := screen_point(berry.at + Vector3(0, 0.3, 0))
		for i in 5:
			particles.append({"kind": "crumb", "at": at, "speed": Vector2(randf_range(-26, 26), randf_range(-34, -8)), "life": 0.4, "age": 0.0, "color": Color("f0483c")})
	if _state_time >= EAT_TIME:
		berry.node.queue_free()
		berries.pop_front()
		care.improve("food", 0.2)
		if berries.is_empty():
			_cheer(1)
		else:
			_rest()


# --- dust, splashes and the landing spot -----------------------------------------

func _make_effects() -> void:
	for i in 5:
		var puff := CPUParticles3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.075
		ball.height = 0.15
		ball.radial_segments = 8
		ball.rings = 4
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.vertex_color_use_as_albedo = true
		look.vertex_color_is_srgb = true
		ball.material = look
		puff.mesh = ball
		puff.emitting = false
		puff.one_shot = true
		puff.explosiveness = 0.95
		puff.lifetime = 0.45
		puff.direction = Vector3.UP
		puff.spread = 65.0
		puff.gravity = Vector3(0, -7, 0)
		puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		puff.emission_sphere_radius = 0.35
		var shrink := Curve.new()
		shrink.add_point(Vector2(0, 1))
		shrink.add_point(Vector2(1, 0.2))
		puff.scale_amount_curve = shrink
		puff.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(puff)
		_dust.append(puff)
	var disc := PlaneMesh.new()
	disc.size = Vector2(1.7, 1.7)
	_blob.mesh = disc
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://shaders/landing_spot.gdshader")
	_blob.material_override = shade
	_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_blob)


func _puff(at: Vector3, amount: int, color: Color, force := 1.6) -> void:
	var puff := _dust[_next_dust]
	_next_dust = (_next_dust + 1) % _dust.size()
	puff.position = at + Vector3(0, 0.08, 0)
	puff.amount = amount
	puff.color = color
	puff.initial_velocity_min = force * 0.6
	puff.initial_velocity_max = force * 1.3
	puff.restart()


## In the air, a dark disc straight below shows where the dragon will come down.
func _show_landing_spot(at: Vector3) -> void:
	_blob.visible = false
	if hero.is_on_floor():
		return
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.3, 0), at + Vector3(0, -20, 0), 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit and at.y - hit.position.y > 0.35:
		_blob.visible = true
		_blob.global_position = hit.position + hit.normal * 0.05
		_blob.global_basis = Basis(Quaternion(Vector3.UP, hit.normal))


func _on_step(hard: bool) -> void:
	if riding:
		play("step")
	if hard and not world.in_pond(hero.global_position):
		_puff(hero.global_position - hero.forward() * 0.4, 3, Color("e6d2a4"), 1.2)


func _on_land(hard: bool) -> void:
	if world.in_pond(hero.global_position):
		play("splash")
		_puff(hero.global_position + Vector3(0, 0.3, 0), 14, Color("dff8ff"), 4.0)
	else:
		play("land")
		_puff(hero.global_position, 10 if hard else 6, Color("e6d2a4"), 2.4)


# --- saving --------------------------------------------------------------------

func _load_dragon() -> DragonGenes:
	if FileAccess.file_exists(dragon_path):
		var saved := DragonGenes.from_data(JSON.parse_string(FileAccess.get_file_as_string(dragon_path)))
		if saved:
			return saved
	# Blaze, the first dragon.
	var blaze := DragonGenes.new()
	blaze.name = "Blaze"
	var look := {"body": "ranger", "horns": "sabre", "wings": "bat", "tail": "flame", "crest": "spikes", "ears": "fin", "pattern": "stripes", "mark": "light", "skin_color": "jade", "wing_color": "sunset", "horn_color": "ivory", "eye_color": "amber"}
	for gene: String in look:
		blaze.genes[gene] = DragonGenes.CHOICES[gene].find(look[gene])
	return blaze
