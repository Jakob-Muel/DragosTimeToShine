class_name DragonMotion
extends RefCounted
## Moves a dragon's bones. Nothing here is a recorded animation: the feet are planted on the ground and the
## legs, spine, neck, wings and tail follow from how fast the dragon goes, turns and falls. So every body shape
## and every new part moves without extra work.

signal step(hard: bool)

const LEGS: Array[String] = ["hL", "hR", "fL", "fR"]
## When each foot lands within one stride: walking (one after the other) and galloping (hind pair, then front pair).
const WALK_BEAT := {"hL": 0.0, "fL": 0.25, "hR": 0.5, "fR": 0.75}
const RUN_BEAT := {"hL": 0.0, "hR": 0.11, "fL": 0.47, "fR": 0.59}

# --- set by whoever steers the dragon ---
var speed := 0.0
var turn := 0.0            ## radians per second, positive to the left
var on_ground := true
var fall := 0.0            ## upward speed
var gliding := false
var eating := false
var cheering := false
var resting := true        ## may look around
## Height of the ground under a point given in the dragon's own space, relative to its feet.
var ground := func(_point: Vector3) -> float: return 0.0

var eat_reach := 1.6       ## how far in front of the dragon the food should lie

var _model: DragonModel
var _phase := 0.0
var _time := randf() * 10.0
var _move := 0.0
var _run := 0.0
var _air := 0.0
var _glide := 0.0
var _eat := 0.0
var _cheer := 0.0
var _cheer_time := 0.0
var _slope := 0.0
var _lean := 0.0
var _squash := 0.0
var _squash_speed := 0.0
var _flap := 0.0           ## seconds left of a wing beat
var _was_on_ground := true
var _last_fall := 0.0
var _tail_yaw: PackedFloat32Array = [0, 0, 0, 0, 0, 0]
var _tail_pitch: PackedFloat32Array = [0, 0, 0, 0, 0, 0]
var _ear := 0.0
var _ear_speed := 0.0
var _look := Vector2.ZERO
var _look_goal := Vector2.ZERO
var _look_left := 1.5
var _blink_in := 2.0
var _blink := 0.0
var _eat_bend := 0.6
var _down: Array[bool] = [true, true, true, true]
# Bones in the dragon's space.
var _turns: Array[Quaternion] = []
var _spots: PackedVector3Array = []
var _local: Array[Quaternion] = []
var _body_shift := Vector3.ZERO


func setup(model: DragonModel) -> void:
	_model = model
	_turns.resize(model.pivots.size())
	_spots.resize(model.pivots.size())
	_local.resize(model.pivots.size())
	_find_eat_pose()


func flap() -> void:
	_flap = 0.42


## Bends the neck until the mouth of this body shape reaches the ground.
func _find_eat_pose() -> void:
	var low := 0.0
	var high := 1.25
	for i in 12:
		_eat_bend = (low + high) / 2.0
		_reset()
		_spine_pose(1.0)
		_chain()
		if mouth().y > 0.22:
			low = _eat_bend
		else:
			high = _eat_bend
	eat_reach = -mouth().z


func mouth() -> Vector3:
	var head: int = _model.bones.head
	return _spots[head] + _turns[head] * Vector3(0, -0.02, -0.72 - _model.rig.snout) * float(_model.rig.hs)


func head_top() -> Vector3:
	var head: int = _model.bones.head
	return _spots[head] + _turns[head] * Vector3(0, 1.0, 0)


func update(delta: float) -> void:
	_time += delta
	var ease_in := func(from: float, to: float, rate: float) -> float: return lerpf(from, to, 1.0 - exp(-rate * delta))
	var pace := maxf(speed, absf(turn) * 0.45)
	_move = ease_in.call(_move, clampf(pace / 0.7, 0.0, 1.0) if on_ground else 0.0, 12.0)
	_run = ease_in.call(_run, smoothstep(2.6, 5.4, speed), 7.0)
	_air = ease_in.call(_air, 0.0 if on_ground else 1.0, 14.0)
	_glide = ease_in.call(_glide, 1.0 if gliding else 0.0, 9.0)
	_eat = ease_in.call(_eat, 1.0 if eating else 0.0, 9.0)
	_cheer = ease_in.call(_cheer, 1.0 if cheering else 0.0, 14.0)
	_cheer_time = _cheer_time + delta if cheering else 0.0
	_lean = ease_in.call(_lean, clampf(turn * speed * 0.013, -0.30, 0.30), 9.0)
	_flap = maxf(0.0, _flap - delta)
	if on_ground and not _was_on_ground:
		_squash_speed -= clampf(-_last_fall * 0.22, 0.4, 2.4)
	_was_on_ground = on_ground
	_last_fall = fall
	_squash_speed += (-_squash * 260.0 - _squash_speed * 20.0) * minf(delta, 0.03)
	_squash += _squash_speed * minf(delta, 0.03)
	_ear_speed += ((-fall * 0.05 - speed * 0.05) - _ear) * 190.0 * minf(delta, 0.03) - _ear_speed * 9.0 * minf(delta, 0.03)
	_ear = clampf(_ear + _ear_speed * minf(delta, 0.03), -0.8, 0.8)
	_follow_tail(delta)
	_look_around(delta)
	_blinking(delta)
	_reset()
	_spine_pose(_eat)
	_tail_pose()
	_wing_pose()
	_chain()
	_legs(delta, pace)
	for i in _local.size():
		_model.skeleton.set_bone_pose_rotation(i, _local[i])
	_model.skeleton.set_bone_pose_position(0, _model.pivots[0] + _body_shift)


func _reset() -> void:
	for i in _local.size():
		_local[i] = Quaternion.IDENTITY


# --- helpers -------------------------------------------------------------------

func _bend(bone: String, pitch: float, yaw := 0.0, roll := 0.0) -> void:
	_local[_model.bones[bone]] = Quaternion.from_euler(Vector3(pitch, yaw, roll))


func _chain() -> void:
	for i in _local.size():
		_place(i)


func _place(i: int) -> void:
	var parent := _model.parents[i]
	if parent < 0:
		_turns[i] = _local[i]
		_spots[i] = _model.pivots[i] + _body_shift
	else:
		_turns[i] = _turns[parent] * _local[i]
		_spots[i] = _spots[parent] + _turns[parent] * (_model.pivots[i] - _model.pivots[parent])


# --- body ----------------------------------------------------------------------

func _spine_pose(eat: float) -> void:
	var leg: float = _model.rig.leg
	var beat := _phase * TAU
	var run := _run * _move
	var walk := (1.0 - _run) * _move
	var breath := sin(_time * 2.1) * (1.0 - _move) * (1.0 - _air)
	# Galloping: the body rocks, and the back curls while all feet are off the ground.
	var gather := cos(beat - TAU * 0.94) * run
	var pitch := sin(beat - TAU * 0.13) * 0.09 * run + _slope * (1.0 - _air)
	pitch += _air * (1.0 - _glide) * clampf(fall * 0.045, -0.35, 0.35) - _glide * 0.10
	pitch -= eat * 0.16
	var hop := absf(sin(_cheer_time * PI * 2.25)) * 0.34 * _cheer
	_body_shift = Vector3(
		sin(beat) * 0.030 * walk,
		breath * 0.012 + sin(beat * 2.0) * 0.022 * walk + cos(beat - TAU * 0.92) * 0.085 * run - (0.045 * walk + 0.11 * run) * maxf(0.2, leg * 1.5 - 0.6) + _squash - eat * 0.15 * leg + hop,
		0.0)
	_bend("body", pitch, sin(beat) * 0.03 * walk, _lean + sin(beat) * 0.03 * walk + _glide * _lean * 0.8)
	_bend("hips", gather * 0.20, sin(beat) * 0.06 * walk - turn * 0.03, 0.0)
	_bend("chest", -gather * 0.13 + breath * 0.012, -sin(beat) * 0.05 * walk + clampf(turn * 0.05, -0.2, 0.2), 0.0)
	# The neck stretches forward at speed, looks into turns and keeps the head level.
	var level := -(pitch + -gather * 0.13) * 0.24 * (1.0 - eat)
	var into := clampf(turn * 0.07, -0.22, 0.22) + _look.x * 0.25
	var stretch := run * 0.9 + _glide * 0.9
	var nod := sin(beat * 2.0 + 0.8) * 0.025 * walk + breath * 0.012
	var chew := sin(_time * 13.0) * 0.07 * eat
	_bend("neck1", level - 0.26 * stretch + nod - eat * _eat_bend, into)
	_bend("neck2", level - 0.20 * stretch + nod - eat * _eat_bend, into)
	_bend("neck3", level + 0.06 * stretch - eat * _eat_bend * 0.55, into)
	_bend("head", level + 0.34 * stretch - nod * 2.0 + _look.y + eat * (_eat_bend * 0.9) + chew + 0.16 * _cheer, into * 0.8, _look.x * 0.18)
	var flick := pow(maxf(0.0, sin(_time * 1.7)), 24.0) * sin(_time * 40.0) * 0.18 * (1.0 - _move)
	_bend("earL", -_ear * 0.7 - 0.15 * eat, 0.0, _ear * 0.5 + flick)
	_bend("earR", -_ear * 0.7 - 0.15 * eat, 0.0, -_ear * 0.5)


func _follow_tail(delta: float) -> void:
	# Each piece of the tail chases the piece before it, so turns and jumps run through it like a wave.
	var yaw := -clampf(turn * 0.10, -0.42, 0.42)
	var pitch := clampf(fall * 0.030, -0.25, 0.25) * _air + _squash * 0.8
	for i in 6:
		var rate := 1.0 - exp(-(15.0 - i * 1.7) * delta)
		_tail_yaw[i] = lerpf(_tail_yaw[i], yaw, rate)
		_tail_pitch[i] = lerpf(_tail_pitch[i], pitch, rate)
		yaw = _tail_yaw[i]
		pitch = _tail_pitch[i]


func _tail_pose() -> void:
	var run := _run * _move
	var beat := _phase * TAU
	var gather := cos(beat - TAU * 0.94) * run
	var lazy := (1.0 - _move) * (1.0 - _air)
	for i in 6:
		var sway := sin(_time * (1.5 + 5.0 * _cheer) - i * 0.55) * (0.07 + 0.10 * _cheer) * (lazy + _cheer * 0.5) + sin(beat - i * 0.5) * 0.085 * (1.0 - _run) * _move
		var wave := sin(beat - i * 0.75) * 0.13 * run
		# Straighter at speed and in the air: the curl of the rest pose is taken out.
		var straight := (run * 0.8 + _glide * 0.9) * ([-0.04, 0.10, 0.26, 0.40, 0.36, 0.24][i] as float)
		_bend("tail%d" % (i + 1), wave + straight + _tail_pitch[i] - (gather * 0.2 if i == 0 else 0.0), _tail_yaw[i] + sway)


func _wing_pose() -> void:
	var run := _run * _move
	var beat := _phase * TAU
	var rest := (sin(_time * 2.1) * 0.035) * (1.0 - _move)
	# up: raise the whole wing. back: sweep it towards the tail. fold: close the outer half.
	var up := rest + sin(beat * 2.0 + 0.6) * 0.03 * (1.0 - _run) * _move + sin(beat + 0.4) * 0.09 * run - 0.42 * run
	var back := 0.34 * run + 0.10 * _move
	var fold := 0.14 * run
	var tip := 0.0
	var rising := _air * (1.0 - _glide)
	up += rising * 0.10
	up -= eat_amount() * 0.12
	if _flap > 0.0:
		var t := 1.0 - _flap / 0.42
		var stroke := sin(t * TAU + 0.6)
		up += stroke * 0.62 * (1.0 - t * 0.3) - 0.25
		tip -= cos(t * TAU + 0.6) * 0.30
	var soar := sin(_time * 2.6) * 0.05
	up = lerpf(up, -0.64 + soar, _glide)
	back = lerpf(back, 0.10, _glide)
	fold = lerpf(fold, -0.05, _glide)
	tip = lerpf(tip, 0.16 - soar, _glide)
	var cheer := sin(_cheer_time * PI * 4.5) * 0.45 * _cheer
	up += cheer - 0.15 * _cheer
	for side: float in [1.0, -1.0]:
		var n := "R" if side > 0.0 else "L"
		var bank := -_lean * side * 0.8 * _glide
		_bend("shoulder" + n, 0.0, -back * side, (up + bank) * side)
		_bend("elbow" + n, 0.0, -fold * side, tip * side)
		_bend("wrist" + n, 0.0, -fold * 1.3 * side, (tip * 0.8 - cheer * 0.4) * side)


func eat_amount() -> float:
	return _eat


# --- legs ----------------------------------------------------------------------

func _legs(delta: float, pace: float) -> void:
	var leg: float = _model.rig.leg
	var size := lerpf(0.85, 1.0, leg) if leg > 1.0 else leg * 0.3 + 0.7
	var stride := lerpf(1.02, 3.0, _run) * size
	var duty := lerpf(0.64, 0.33, _run)
	if on_ground:
		_phase = fposmod(_phase + pace / stride * delta, 1.0)
	var lift := lerpf(0.17, 0.36, _run) * size
	var rear := 0.0
	var front := 0.0
	for i in 4:
		var id := LEGS[i]
		var hind := id[0] == "h"
		var arm: int = _model.bones[id[0] + "arm" + id[1]]
		var home := _model.pivots[arm + 2]
		var beat := fposmod(_phase - lerpf(WALK_BEAT[id], RUN_BEAT[id], _run), 1.0)
		var along := 0.0
		var up := 0.0
		var toe := 0.0
		if beat < duty:
			along = 0.5 - beat / duty
			toe = -maxf(0.0, beat / duty - 0.75) * 1.6
			if not _down[i]:
				_down[i] = true
				if on_ground and _move > 0.5:
					step.emit(_run > 0.5)
		else:
			var u := (beat - duty) / (1.0 - duty)
			along = -0.5 + u * u * (3.0 - 2.0 * u)
			up = sin(PI * pow(u, 0.85))
			toe = -0.95 * sin(PI * minf(1.0, u * 1.25)) if u < 0.8 else 0.0
			_down[i] = false
		# How this foot must travel so that it does not slide, also while the dragon turns on the spot.
		var way := Vector3(turn * home.z, 0, -speed - turn * home.x) / maxf(pace, 0.01)
		if way.length() > 1.3:
			way = way.normalized() * 1.3
		var foot := home + way * (along * stride * duty * _move)
		var floor_y: float = ground.call(foot) if on_ground else 0.0
		floor_y = clampf(floor_y, -0.45, 0.45) * (1.0 - _air)
		foot.y += up * lift * _move + floor_y
		toe *= _move * lerpf(0.55, 1.0, _run)
		if hind:
			rear += floor_y / 2.0
		else:
			front += floor_y / 2.0
		if _air > 0.01:
			# In the air: legs tuck in on the way up, reach for the ground on the way down, trail behind in a glide.
			var rise := clampf(fall * 0.14, -1.0, 1.0)
			var tuck := Vector3(0, 0.34 + 0.10 * rise, 0.42 if hind else -0.20) * size
			if rise < 0.0:
				tuck = tuck.lerp(Vector3(0, 0.02, -0.10 if hind else -0.26) * size, -rise)
			tuck = tuck.lerp(Vector3(0, 0.36, 0.55 if hind else 0.34) * size, _glide)
			foot = foot.lerp(home + tuck, _air)
			toe = lerpf(toe, -0.7 if rise > 0.0 or gliding else -0.2, _air)
		if _cheer > 0.01:
			foot.y += _body_hop() * 0.85
		_reach(arm, foot, toe, hind)
	# The body tilts with the hill.
	var length := absf(_model.pivots[_model.bones.farmL].z - _model.pivots[_model.bones.harmL].z)
	_slope = lerpf(_slope, clampf(atan2(front - rear, length), -0.5, 0.5), 1.0 - exp(-10.0 * delta))


func _body_hop() -> float:
	return absf(sin(_cheer_time * PI * 2.25)) * 0.34 * _cheer


## Bends one leg so its foot lands on the target. Knees and elbows always bend backwards.
func _reach(arm: int, target: Vector3, toe: float, _hind: bool) -> void:
	_place(arm)
	var parent := _turns[_model.parents[arm]]
	var a := _model.pivots[arm]
	var b := _model.pivots[arm + 1]
	var c := _model.pivots[arm + 2]
	var upper := (b - a).length()
	var lower := (c - b).length()
	var root := _spots[arm]
	var to := target - root
	var far := clampf(to.length(), absf(upper - lower) + 0.02, (upper + lower) * 0.998)
	var dir := to.normalized()
	var along := (far * far + upper * upper - lower * lower) / (2.0 * far)
	var out := sqrt(maxf(0.0, upper * upper - along * along))
	var side := parent * Vector3(0, 0.15, 1)
	side = (side - dir * side.dot(dir)).normalized()
	var knee := root + dir * along + side * out
	var foot := root + dir * far
	var turn_upper := Quaternion((b - a).normalized(), (knee - root).normalized())
	var turn_lower := Quaternion((c - b).normalized(), (foot - knee).normalized())
	_turns[arm] = turn_upper
	_local[arm] = parent.inverse() * turn_upper
	_turns[arm + 1] = turn_lower
	_local[arm + 1] = turn_upper.inverse() * turn_lower
	_local[arm + 2] = turn_lower.inverse() * Quaternion(Vector3.RIGHT, toe + _slope * (1.0 - _air))


# --- small signs of life -------------------------------------------------------

func _look_around(delta: float) -> void:
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = randf_range(0.9, 3.2)
		_look_goal = Vector2(randf_range(-1.0, 1.0), randf_range(-0.08, 0.14)) if resting and randf() < 0.6 else Vector2.ZERO
	var goal := _look_goal if resting and _move < 0.3 and on_ground else Vector2.ZERO
	_look = _look.lerp(goal, 1.0 - exp(-5.0 * delta))


func _blinking(delta: float) -> void:
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = randf_range(1.8, 4.5)
		_blink = 0.20
	_blink = maxf(0.0, _blink - delta)
	var closed := 1.0 if _cheer > 0.5 else (0.95 if _blink > 0.05 and _blink < 0.15 else (0.45 if _blink > 0.0 else 0.0))
	_model.set_blink(closed)
