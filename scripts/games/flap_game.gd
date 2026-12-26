class_name FlapGame
extends MiniGame
## Tap to beat the wings and slip through the gaps between the stone towers. One point for every tower.

const GRAVITY := 33.0
const FLAP := 13.4
const SPEED := 6.6
const TOP_SPEED := 9.2
## Between two towers, and the room between their stones.
const EVERY := 13.0
const GAP := 10.4
const LEAST_GAP := 7.8
const LOWEST := 8.5
const HIGHEST := 28.0
const CEILING := 34.0
## Half the width of a tower, and the part of the dragon that counts. Wings, horns and tail may touch.
const TOWER := 1.7
const BODY := 0.8

var at := Vector2(0, 19)       ## the middle of the dragon
var rise := 0.0
var waiting := true            ## nothing moves before the first tap
var towers: Array[Dictionary] = []

var _made := 0
var _last_mid := 19.0
var _beat := 0.0
var _ground: MeshInstance3D
var _scene_at := -9999


func hint() -> String:
	return "flap_hint"


func build() -> void:
	_ground = meadow(Vector2(420, 130))
	sky_drop = 24.0
	for i in 5:
		_add_tower()


func speed() -> float:
	return minf(TOP_SPEED, SPEED + score * 0.07)


func _add_tower() -> void:
	var tower := {}
	if towers.size() >= 5:
		tower = towers.pop_front()
	else:
		tower.low = Node3D.new()
		tower.high = Node3D.new()
		tower.coin = mesh("coin", self)
		for part: Node3D in [tower.low, tower.high]:
			add_child(part)
			mesh("column", part).position.y = -1.1
			mesh("cap", part)
			mesh("spikes", part).position.y = 0.15
		# The upper half is the same tower, hanging down.
		tower.high.rotation.z = PI
	var reach := minf(9.5, 5.0 + _made * 0.35)
	var mid := 19.0 if _made == 0 else clampf(_last_mid + randf_range(-reach, reach), LOWEST, HIGHEST)
	var gap := maxf(LEAST_GAP, GAP - _made * 0.09)
	tower.x = 22.0 + _made * EVERY
	tower.mid = mid
	tower.gap = gap
	tower.passed = false
	tower.taken = false
	tower.low.position = Vector3(tower.x, mid - gap / 2.0, 0)
	tower.high.position = Vector3(tower.x, mid + gap / 2.0, 0)
	tower.low.rotation.y = 0.2 * (_made % 3 - 1)
	tower.coin.visible = true
	_last_mid = mid
	_made += 1
	towers.append(tower)


func press(_point: Vector2) -> void:
	if over:
		return
	waiting = false
	rise = FLAP
	_beat = 0.34
	motion.flap()
	sounded.emit("flap")


func play(delta: float) -> void:
	if waiting:
		at.y = 19.0 + sin(clock * 3.2) * 0.5
		at.x += SPEED * delta * 0.6
		for tower in towers:  # the first tower keeps its distance
			tower.x += SPEED * delta * 0.6
			tower.low.position.x = tower.x
			tower.high.position.x = tower.x
		return
	at.x += speed() * delta
	rise = maxf(rise - GRAVITY * delta, -19.0)
	at.y += rise * delta
	if at.y > CEILING:
		at.y = CEILING
		rise = minf(rise, 0.0)
	if at.y < 1.6:
		at.y = 1.6
		hurt()
		rise = FLAP * 0.95
		puff(Vector3(at.x, 0.3, 0), 10, Color("e6d2a4"))
	for tower in towers:
		var off := at.x - float(tower.x)
		if not tower.passed and off > 0.0:
			tower.passed = true
			score += 1
			sounded.emit("tap")
		if not tower.taken and absf(off) < 1.7 and absf(at.y - float(tower.mid)) < 2.3:
			tower.taken = true
			tower.coin.visible = false
			coins += 1
			sounded.emit("coin")
			puff(Vector3(tower.x, tower.mid, 0), 6, Color("ffd83f"), 5.0, 0.35)
		if absf(off) < TOWER + BODY and absf(at.y - float(tower.mid)) > float(tower.gap) / 2.0 - BODY * 0.8:
			if hurt():
				puff(Vector3(at.x + 1.0, at.y, 0), 10, Color("b3abb5"))
				# A nudge towards the gap, so one mistake does not cost all hearts.
				rise = 9.0 if at.y < float(tower.mid) else -4.0
	if towers[0].x < at.x - 30.0:
		_add_tower()


func show_frame(delta: float) -> void:
	px = minf(view.x / 21.0, view.y / 38.0)
	_beat = maxf(0.0, _beat - delta)
	motion.on_ground = false
	motion.speed = 6.0
	motion.fall = clampf(rise * 0.5, -6.0, 6.0)
	motion.gliding = _beat <= 0.0
	if waiting and fmod(clock, 0.9) < delta:
		motion.flap()
	var nose := clampf(rise * 0.035, -0.55, 0.40)
	# Turned a little to the camera, so the face shows.
	dragon.basis = Basis(Vector3.BACK, nose) * Basis(Vector3.UP, -PI / 2.0 - 0.38)
	dragon.position = Vector3(at.x, at.y, 0) - dragon.basis * Vector3(0, 1.25, 0)
	for tower in towers:
		tower.coin.position = Vector3(tower.x, tower.mid - 0.9, 0)
		tower.coin.rotation.y = clock * 3.0
		tower.coin.scale = Vector3.ONE * 1.5
	var middle := Vector3(at.x + view.x / px * 0.22, 19.0, 0)
	aim(middle, 0.06, 42.0)
	_ground.position = Vector3(roundf(at.x), 0, -28)
	_show_scene(int(floorf(at.x / 4.0)))


## Woods and clouds behind the towers.
func _show_scene(cell: int) -> void:
	if cell == _scene_at:
		return
	_scene_at = cell
	var kinds := ["tree0", "tree1", "tree2", "pine", "bush", "cloud", "flower_pink", "flower_white", "tuft"]
	for kind: String in kinds:
		flock(kind, 160, kind not in ["cloud", "tuft", "flower_pink", "flower_white"]).clear()
	for x in range(cell - 22, cell + 26):
		var rng := dice(x, 0)
		for row in 6:
			var place := Vector3(x * 4.0 + rng.randf_range(-1.6, 1.6), -0.1, -13.0 - row * 9.0 + rng.randf_range(-3, 3))
			if row == 0 and rng.randf() < 0.6:
				flock("bush").put(place, rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.7))
			elif rng.randf() < 0.55 + row * 0.08:
				flock("pine" if rng.randf() < 0.28 else "tree%d" % (rng.randi() % 3)).put(place, rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.5 + row * 0.12))
		for i in 3:
			flock(["tuft", "flower_pink", "flower_white"][rng.randi() % 3]).put(Vector3(x * 4.0 + rng.randf_range(-2, 2), 0, rng.randf_range(-9, 7)), rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.3, 2.0))
		if rng.randf() < 0.22:
			flock("cloud").put(Vector3(x * 4.0, rng.randf_range(24, 44), rng.randf_range(-55, -20)), rng.randf_range(-0.3, 0.3), Vector3.ONE * rng.randf_range(1.3, 2.6))
	for kind: String in kinds:
		flock(kind).show_all()
