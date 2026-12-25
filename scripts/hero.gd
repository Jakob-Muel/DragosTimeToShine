class_name Hero
extends CharacterBody3D
## The dragon in the den: steering, running, jumping, gliding. Its origin is the ground between its feet.

signal stepped(hard: bool)
signal landed(hard: bool)
signal jumped

const RUN := 7.4
const GRAVITY_UP := 21.0
const GRAVITY_DOWN := 30.0
const JUMP := 8.9
const GLIDE_FALL := 1.7
const GLIDE_SPEED := 7.0
## A jump still counts this long after running off a ledge, or when pressed this long before landing.
const GRACE := 0.13

var world: DenWorld
var model := DragonModel.new()
var motion := DragonMotion.new()
## Where to go: a direction on the ground, up to 1 long.
var wish := Vector3.ZERO
## Speed at full wish.
var pace := RUN
var heading := 0.0
var speed := 0.0
var gliding := false
var turn := 0.0

var _since_ground := 0.0
var _jump_wanted := 0.0
var _jump_held := false
var _can_cut := false
var _was_on_floor := true


func _ready() -> void:
	collision_mask = 3
	collision_layer = 4
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4
	safe_margin = 0.02
	var shape := CollisionShape3D.new()
	var ball := CapsuleShape3D.new()
	ball.radius = 0.55
	ball.height = 1.5
	shape.shape = ball
	shape.position.y = 0.75
	add_child(shape)
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	add_child(model)
	motion.ground = _ground_under
	motion.step.connect(func(hard: bool) -> void: stepped.emit(hard))


func show_dragon(genes: DragonGenes) -> void:
	model.show_dragon(genes)
	motion.setup(model)


func forward() -> Vector3:
	return Vector3(-sin(heading), 0, -cos(heading))


func jump_pressed() -> void:
	_jump_held = true
	_jump_wanted = GRACE


func jump_released() -> void:
	_jump_held = false
	gliding = false


func face(direction: Vector3) -> void:
	heading = atan2(-direction.x, -direction.z)
	rotation.y = heading
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()
	_since_ground = 0.0 if on_floor else _since_ground + delta
	_jump_wanted -= delta
	_steer(delta, on_floor)
	if on_floor:
		gliding = false
		_can_cut = false
	else:
		var falling := velocity.y < 0.5
		if falling and _jump_held and _since_ground > 0.12 and not gliding:
			gliding = true
			motion.flap()
		velocity.y -= (GRAVITY_UP if velocity.y > 0.0 else GRAVITY_DOWN) * delta
		if _can_cut and not _jump_held and velocity.y > 3.5:
			velocity.y = 3.5  # a short tap makes a small jump
		if gliding:
			velocity.y = maxf(velocity.y, -GLIDE_FALL) if velocity.y > -GLIDE_FALL else lerpf(velocity.y, -GLIDE_FALL, 1.0 - exp(-14.0 * delta))
	if _jump_wanted > 0.0 and _since_ground < GRACE:
		_jump_wanted = 0.0
		_since_ground = GRACE
		velocity.y = JUMP
		_can_cut = true
		motion.flap()
		jumped.emit()
	var ahead := forward() * speed
	velocity.x = ahead.x
	velocity.z = ahead.z
	var falling_speed := velocity.y
	move_and_slide()
	# Running into something costs speed instead of making the legs run on the spot.
	var real := get_real_velocity()
	speed = minf(speed, maxf(0.0, Vector3(real.x, 0, real.z).length()) + 14.0 * delta)
	var held := world.inside(global_position, 0.955)
	if held != global_position:
		global_position = held
	if global_position.y < -8.0:
		global_position = Vector3(0, 1, -4)
	if is_on_floor() and not _was_on_floor:
		landed.emit(falling_speed < -7.0)
	_was_on_floor = is_on_floor()
	rotation.y = heading


func _steer(delta: float, on_floor: bool) -> void:
	var amount := minf(1.0, wish.length())
	var goal := pace * amount
	var before := heading
	if amount > 0.05:
		var off := wrapf(atan2(-wish.x, -wish.z) - heading, -PI, PI)
		var agile := lerpf(10.0, 5.2, clampf(speed / RUN, 0.0, 1.0)) * (1.0 if on_floor else 0.6)
		heading = wrapf(heading + clampf(off * 9.0, -agile, agile) * delta, -PI, PI)
		# Slow down for sharp turns, so the dragon curves instead of skidding.
		goal *= clampf(cos(off) * 0.6 + 0.45, 0.12, 1.0)
	if gliding:
		goal = maxf(goal, GLIDE_SPEED if amount > 0.05 else 4.0)
	var change := (15.0 if goal > speed else 22.0) * (1.0 if on_floor else 0.35)
	speed = move_toward(speed, goal, change * delta)
	turn = wrapf(heading - before, -PI, PI) / delta


## Also used while the game shows only one still frame, so it must not depend on the frame rate.
func _process(delta: float) -> void:
	motion.speed = lerpf(motion.speed, speed, 1.0 - exp(-16.0 * delta))
	motion.turn = lerpf(motion.turn, turn, 1.0 - exp(-10.0 * delta))
	motion.on_ground = is_on_floor() or _since_ground < 0.07
	motion.fall = velocity.y if not is_on_floor() else 0.0
	motion.gliding = gliding
	motion.update(delta)


func _ground_under(point: Vector3) -> float:
	var at := global_transform * point
	var y := world.ground_height(at)
	# On rocks and on the hill the body already stands higher than the bare ground.
	return y - global_position.y if absf(y - global_position.y) < 0.5 else 0.0
