class_name DenCamera
extends Camera3D
## One camera for both views. It glides between the den view from above and the view from behind the dragon.

const DEN_PITCH := 0.72
const DEN_FOV := 24.0
## Screen pixels per world unit in the den view.
const DEN_SCALE := 33.0
## Building: from higher up, so that more of the ground shows.
const BUILD_PITCH := 1.05
const BUILD_SCALE := 24.0
const BUILD_NEARER := 0.82
const RIDE_PITCH := 0.25
const RIDE_DISTANCE := 9.6
## Following: how eagerly the camera swings behind the dragon, and its top speed in radians per second.
const FOLLOW := 2.6
const FOLLOW_MAX := 2.3
## The same when the dragon turns right round.
const ABOUT_MAX := 4.6
## After a finger looked around, a running dragon gets the camera back after this long.
const LOOK_PAUSE := 0.9

var hero: Hero
var world: DenWorld
## Size of the picture in game pixels, the unit of the buttons. The 3D picture itself is finer.
var view_size := Vector2(300, 650)
## 0 = den view, 1 = behind the dragon.
var ride := 0.0
var riding := false
## Direction the camera looks in, as a heading like the dragon's.
var yaw := 0.0
var pitch := RIDE_PITCH

## 0 = den view, 1 = building view.
var build := 0.0
var building := false

var _build_focus := Vector3.ZERO
var _focus := Vector3.ZERO
var _behind := Vector3.ZERO
var _untouched := 9.0
var _looked := false
var _swing := 0.0
## Pulling the stick back turns the dragon round. Until the stick goes up again, down then means onwards.
var _about := false
## While the camera still swings round for that: the heading that counts as straight ahead.
var _about_yaw := 0.0
var _about_swinging := false
var _reach := RIDE_DISTANCE
var _climb := 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	near = 0.3
	far = 400.0
	var ink := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	ink.mesh = quad
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/ink.gdshader")
	paint.render_priority = 120
	ink.material_override = paint
	ink.extra_cull_margin = 16384.0
	ink.position.z = -1.0
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ink)


func set_riding(on: bool) -> void:
	riding = on
	if on:
		# Swing the short way round to behind the dragon.
		yaw = wrapf(hero.heading, -PI, PI)
		pitch = RIDE_PITCH
		_behind = hero.get_global_transform_interpolated().origin
		_untouched = 9.0
		_looked = false
		_swing = 0.0
		_about = false
		_about_swinging = false


func set_building(on: bool) -> void:
	building = on
	if on:
		_build_focus = _focus
		pan(Vector3.ZERO)


## Moves the building view over the ground.
func pan(by: Vector3) -> void:
	_build_focus = Vector3(clampf(_build_focus.x + by.x, -10.0, 10.0), 0.0, clampf(_build_focus.z + by.z, -9.0, 17.0))
	if build == 1.0:
		_focus = _build_focus  # the ground sticks to the finger


## Turns menu units into pixels of the 3D picture.
func pixel(point: Vector2) -> Vector2:
	return point * Vector2((get_viewport() as SubViewport).size) / view_size


## The spot on flat ground under a point on the screen.
func ground_point(point: Vector2) -> Vector3:
	var from := project_ray_origin(pixel(point))
	var way := project_ray_normal(pixel(point))
	return from + way * (from.y / maxf(0.05, -way.y))


## Looking around with a finger.
func drag(by: Vector2) -> void:
	if by == Vector2.ZERO:
		return  # the steering thumb moves too, but does not look around
	yaw = wrapf(yaw - by.x * 0.0105, -PI, PI)
	pitch = clampf(pitch + by.y * 0.007, -0.12, 1.1)
	_untouched = 0.0
	_looked = true
	_swing = 0.0


func jump_to_hero() -> void:
	_focus = _den_focus()
	_behind = hero.global_position


## The direction on the ground for the running dragon. Must be asked every step.
func steer(stick: Vector2) -> Vector3:
	if stick == Vector2.ZERO or (_about and stick.y < 0.0):
		_about = false
		_about_swinging = false
	elif not _about and stick.y > 0.0 and absf(stick.angle_to(Vector2.DOWN)) < deg_to_rad(45):
		_about = true
		_about_swinging = true
		_about_yaw = wrapf(yaw + PI, -PI, PI)
	if not _about:
		return to_ground(stick)
	var ahead := Vector2(stick.x, -stick.y)
	if _about_swinging:
		var goal := _about_yaw - Vector2.UP.angle_to(ahead)
		if minf(absf(wrapf(yaw - goal, -PI, PI)), absf(wrapf(yaw - _about_yaw, -PI, PI))) > 0.2:
			return Vector3(ahead.x, 0, ahead.y).rotated(Vector3.UP, _about_yaw)
		_about_swinging = false
	return to_ground(ahead)


## Turns a direction on the screen (y down) into one on the ground.
func to_ground(stick: Vector2) -> Vector3:
	var angle := yaw * (1.0 if riding else 0.0)
	return Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, angle)


func _den_focus() -> Vector3:
	var at := hero.get_global_transform_interpolated().origin
	var view := view_size / DEN_SCALE
	# Follow the dragon, but keep the picture inside the den.
	var room := maxf(0.0, 13.0 - view.x / 2.0)
	return Vector3(clampf(at.x, -room, room), 0.6 + maxf(0.0, at.y) * 0.5, clampf(at.z + 0.6, -7.0, 14.0))


func _process(delta: float) -> void:
	ride = move_toward(ride, 1.0 if riding else 0.0, delta / 1.1)
	var t := ride * ride * (3.0 - 2.0 * ride)
	build = move_toward(build, 1.0 if building else 0.0, delta / 0.6)
	var b := build * build * (3.0 - 2.0 * build)
	_focus = _focus.lerp(_build_focus if building else _den_focus(), 1.0 - exp(-(9.0 if building else 2.6) * delta))
	var at := hero.get_global_transform_interpolated().origin
	var up := 1.0 - exp(-(5.0 if hero.is_on_floor() or at.y < _behind.y else 2.2) * delta)
	# The dragon pulls the camera along on a short, soft leash.
	var along := 1.0 - exp(-10.0 * delta)
	_behind = Vector3(lerpf(_behind.x, at.x, along), lerpf(_behind.y, at.y, up), lerpf(_behind.z, at.z, along))
	_untouched += delta
	if riding:
		_follow(delta)
	var size := view_size
	var tall := size.y > size.x
	var ride_fov := 58.0 if tall else 46.0
	var den_distance := size.y / DEN_SCALE / (2.0 * tan(deg_to_rad(DEN_FOV) / 2.0))
	den_distance *= lerpf(1.0, BUILD_NEARER, b)
	var build_fov := rad_to_deg(2.0 * atan(size.y / BUILD_SCALE / 2.0 / den_distance))
	fov = lerpf(lerpf(DEN_FOV, build_fov, b), ride_fov, t)
	var ride_focus := _behind + Vector3(0, 1.55, 0) + _heading(yaw) * 0.5
	var focus := _focus.lerp(ride_focus, t)
	var turn := wrapf(yaw, -PI, PI) * t
	# With a wall or a hill behind it, the camera climbs and looks over it instead of squeezing in.
	_climb = lerpf(_climb, _needed_climb(ride_focus) if riding else 0.0, 1.0 - exp(-5.0 * delta))
	var tilt := lerpf(lerpf(DEN_PITCH, BUILD_PITCH, b), minf(pitch + _climb, 1.35), t)
	var goal := exp(lerpf(log(den_distance), log(RIDE_DISTANCE), t))
	var back := -_heading(turn) * cos(tilt) + Vector3.UP * sin(tilt)
	if t > 0.7:
		_reach = minf(lerpf(_reach, goal, 1.0 - exp(-4.0 * delta)), _free_way(focus, back, goal))
	else:
		_reach = goal
	var eye := focus + back * _reach
	eye.y = maxf(eye.y, world.ground_height(eye) + 0.45)
	look_at_from_position(eye, focus)
	world.sky.global_position = eye


func _needed_climb(focus: Vector3) -> float:
	var best := 0.0
	var longest := 0.0
	for step in 6:
		var angle := minf(pitch + step * 0.2, 1.35)
		var back := -_heading(yaw) * cos(angle) + Vector3.UP * sin(angle)
		var side := _heading(yaw).cross(Vector3.UP) * 1.1
		var free := minf(_free_way(focus, back, RIDE_DISTANCE), minf(_free_way(focus + side, back, RIDE_DISTANCE), _free_way(focus - side, back, RIDE_DISTANCE)))
		if free > longest + 0.3:
			longest = free
			best = angle - pitch
		if free > RIDE_DISTANCE * 0.85:
			break
	return best


## Swings back behind the dragon: gently for small turns, quickly when it turns right round.
func _follow(delta: float) -> void:
	var goal := 0.0
	# A look around while standing still lasts until the dragon runs on.
	if _untouched > LOOK_PAUSE and (hero.speed > 1.0 or not _looked):
		_looked = false
		var most := ABOUT_MAX if _about_swinging else FOLLOW_MAX
		goal = clampf(wrapf(hero.heading - yaw, -PI, PI) * FOLLOW, -most, most)
		pitch = lerpf(pitch, RIDE_PITCH, 1.0 - exp(-1.2 * delta))
	_swing = lerpf(_swing, goal, 1.0 - exp(-9.0 * delta))
	yaw = wrapf(yaw + _swing * delta, -PI, PI)


func _heading(angle: float) -> Vector3:
	return Vector3(-sin(angle), 0, -cos(angle))


func _free_way(from: Vector3, direction: Vector3, length: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(from, from + direction * (length + 0.3), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return maxf(1.6, from.distance_to(hit.position) - 0.3) if hit else length
