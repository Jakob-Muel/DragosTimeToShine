class_name SkyGame
extends MiniGame
## Fly over the land. The dragon follows the finger and spits fire by itself; waves of pests come from the top.
## Every fifth wave is a big storm cloud. The game goes on, a little harder each time, until the hearts run out.

const REACH := 13.0            ## widest half of the playing field
const SCROLL := 9.0
const DEPTH := -17.0           ## the land lies this far below
const SHOT_SPEED := 36.0
const MOST_FIRE := 5
const BOSS_EVERY := 5
const KINDS := {
	"bat": {"hp": 1.0, "r": 1.25, "size": 1.5, "points": 10, "color": "6f86d6"},
	"bee": {"hp": 1.0, "r": 1.25, "size": 1.5, "points": 10, "color": "ffd83f"},
	"storm": {"hp": 7.0, "r": 1.7, "size": 1.35, "points": 40, "color": "d5e3f5"},
	"piece_stone": {"hp": 6.0, "r": 1.6, "size": 1.9, "points": 20, "color": "a9b1c6"},
	"boss": {"hp": 70.0, "r": 4.4, "size": 3.6, "points": 300, "color": "d5e3f5"},
}

var at := Vector2.ZERO         ## x, z of the dragon inside the field
var fire := 1                  ## how many flames at once
var wave := 0
var foes: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var orbs: Array[Dictionary] = []
var treats: Array[Dictionary] = []

var _travel := 0.0
var _coming: Array[Dictionary] = []
var _pause := 1.4
var _reload := 0.0
var _since_flame := 0
var _slide := 0.0
var _half := 11.0
var _top := -30.0
var _bottom := 20.0
var _ground: MeshInstance3D
var _land: ShaderMaterial      ## the land looks hazy, so the pests stand out against it
var _scene_at := -9999


func hint() -> String:
	return "sky_hint"


func build() -> void:
	_land = paint.duplicate()
	_land.set_shader_parameter("haze", Color(0.42, 0.70, 0.80, 0.24))
	_ground = meadow(Vector2(260, 260))
	_ground.material_override = _land
	sun.look_at_from_position(Vector3(-0.35, 1.0, 0.30), Vector3.ZERO)
	at = Vector2(0, 14)


func drag(by: Vector2) -> void:
	at.x += by.x / px * 1.3
	at.y += by.y / px * 1.3 / sin(1.08)


func boss() -> Dictionary:
	for foe in foes:
		if foe.kind == "boss":
			return foe
	return {}


# --- waves ---------------------------------------------------------------------

func _next_wave() -> void:
	wave += 1
	var hard := mini(wave / 5, 6)
	if wave % BOSS_EVERY == 0:
		_coming.append({"in": 0.6, "kind": "boss", "x": 0.0, "way": "boss"})
		toasted.emit("boss", "")
		sounded.emit("zap")
		return
	toasted.emit("wave", str(wave))
	var side := 1.0 if randf() < 0.5 else -1.0
	match (wave - 1) % BOSS_EVERY:
		0:
			for i in 7 + hard * 2:
				_coming.append({"in": i * 0.42, "kind": "bat", "x": side * _half * 0.35, "way": "wave"})
		1:
			for flight in 2 + mini(hard, 2):
				var middle := randf_range(-0.45, 0.45) * _half
				for i in 5:
					_coming.append({"in": flight * 1.9 + absi(i - 2) * 0.22, "kind": "bee", "x": middle + (i - 2) * 2.3, "way": "dive"})
		2:
			for i in 2 + mini(hard, 3):
				_coming.append({"in": i * 1.1, "kind": "storm", "x": _half * (0.55 if i % 2 else -0.55), "way": "hover"})
			for i in 4 + hard:
				_coming.append({"in": 2.0 + i * 0.5, "kind": "bat", "x": 0.0, "way": "wave"})
		3:
			for i in 6 + hard * 2:
				_coming.append({"in": i * 0.75, "kind": "piece_stone", "x": randf_range(-0.9, 0.9) * _half, "way": "fall"})
			for i in 4 + hard:
				_coming.append({"in": 1.0 + i * 0.9, "kind": "bee", "x": side * _half * 0.8 * (1 if i % 2 else -1), "way": "dive"})


func _arrive(plan: Dictionary) -> void:
	var kind: Dictionary = KINDS[plan.kind]
	var tough := 1.0 + (wave - 1) * 0.07
	var hp: float = kind.hp * (1.0 + (wave / BOSS_EVERY - 1) * 0.6 if plan.kind == "boss" else (tough if kind.hp > 2.0 else 1.0 + floorf(wave / 7.0)))
	foes.append({"kind": plan.kind, "way": plan.way, "x": plan.x, "home": plan.x, "z": _top - 3.0 - kind.r, "hp": hp, "full": hp, "r": kind.r, "age": 0.0, "flash": 0.0, "shoot": 1.6, "spin": randf() * TAU, "out": false})


# --- one step ------------------------------------------------------------------

func play(delta: float) -> void:
	_travel += SCROLL * delta
	at += stick * 15.0 * delta
	at.x = clampf(at.x, -_half, _half)
	at.y = clampf(at.y, _top + 9.0, _bottom - 4.0)
	_reload -= delta
	if _reload <= 0.0:
		_reload = 0.17
		_shoot()
	if _coming.is_empty() and boss().is_empty() and foes.size() < 2:
		_pause -= delta
		if _pause <= 0.0:
			_pause = 1.6
			_next_wave()
	for plan in _coming:
		plan["in"] -= delta
		if plan["in"] <= 0.0:
			_arrive(plan)
	_coming = _coming.filter(func(plan: Dictionary) -> bool: return plan["in"] > 0.0)
	for foe in foes:
		_move(foe, delta)
	_fly_shots(delta)
	for orb in orbs:
		orb.at += orb.way * delta
		if orb.at.distance_to(at) < 1.0:
			orb.gone = true
			_hit()
	orbs = orbs.filter(func(orb: Dictionary) -> bool: return not orb.gone and orb.at.y < _bottom + 4.0 and orb.at.y > _top - 6.0 and absf(orb.at.x) < _half + 8.0)
	foes = foes.filter(func(foe: Dictionary) -> bool: return foe.hp > 0.0 and not foe.out)
	for treat in treats:
		_move_treat(treat, delta)
	treats = treats.filter(func(treat: Dictionary) -> bool: return not treat.gone and treat.at.y < _bottom + 4.0)


func _hit() -> void:
	if hurt():
		fire = maxi(1, fire - 1)
		puff(Vector3(at.x, 0, at.y), 10, Color("ff8f33"))


func _shoot() -> void:
	var from := at + Vector2(0, -2.4)
	sounded.emit("fire")
	var spread: Array = [[0.0], [-0.5, 0.5], [-0.9, 0.0, 0.9], [-1.4, -0.5, 0.5, 1.4], [-1.9, -0.95, 0.0, 0.95, 1.9]][fire - 1]
	for side: float in spread:
		shots.append({"at": from + Vector2(side, absf(side) * 0.5), "way": Vector2(side * 2.6 if fire > 2 else 0.0, -SHOT_SPEED), "gone": false})


func _fly_shots(delta: float) -> void:
	for shot in shots:
		shot.at += shot.way * delta
		if shot.at.y < _top - 2.0:
			shot.gone = true
			continue
		for foe in foes:
			if foe.hp > 0.0 and absf(foe.x - shot.at.x) < foe.r + 0.45 and absf(foe.z - shot.at.y) < foe.r + 0.6:
				shot.gone = true
				foe.hp -= 1.0
				foe.flash = 1.0
				puff(Vector3(shot.at.x, 0.3, shot.at.y), 2, Color("ffc63c"), 5.0, 0.4)
				if foe.hp <= 0.0:
					_beaten(foe)
				break
	shots = shots.filter(func(shot: Dictionary) -> bool: return not shot.gone)


func _beaten(foe: Dictionary) -> void:
	var kind: Dictionary = KINDS[foe.kind]
	var where := Vector2(foe.x, foe.z)
	score += kind.points
	sounded.emit("poof")
	puff(Vector3(foe.x, 0, foe.z), 26 if foe.kind == "boss" else 9, Color(kind.color), 14.0 if foe.kind == "boss" else 7.0, 1.6 if foe.kind == "boss" else 0.9)
	_since_flame += 1
	if foe.kind == "boss":
		orbs.clear()
		sounded.emit("power")
		for i in 8:
			_drop("coin", where + Vector2.from_angle(i * TAU / 8.0) * 3.0)
		_drop("heart" if hearts < most_hearts else "flame", where)
	elif _since_flame >= 9 and fire < MOST_FIRE:
		_since_flame = 0
		_drop("flame", where)
	elif hearts < most_hearts and randf() < 0.04:
		_drop("heart", where)
	elif randf() < 0.30 or foe.kind == "storm":
		_drop("coin", where)


func _drop(kind: String, where: Vector2) -> void:
	treats.append({"kind": kind, "at": where, "gone": false})


func _move_treat(treat: Dictionary, delta: float) -> void:
	var off: Vector2 = at - treat.at
	if off.length() < 5.5:
		treat.at += off.normalized() * 19.0 * delta
	else:
		treat.at.y += 7.0 * delta
	if off.length() > 1.7:
		return
	treat.gone = true
	match treat.kind:
		"coin":
			coins += 1
			score += 5
			sounded.emit("coin")
		"flame":
			fire = mini(MOST_FIRE, fire + 1)
			toasted.emit("hotter", "")
			sounded.emit("power")
		"heart":
			hearts = mini(most_hearts, hearts + 1)
			sounded.emit("power")
	puff(Vector3(at.x, 0.5, at.y - 1.0), 6, Color("fff6a8"), 6.0, 0.35)


func _move(foe: Dictionary, delta: float) -> void:
	foe.age += delta
	foe.flash = maxf(0.0, foe.flash - delta * 9.0)
	var quick := 1.0 + minf(wave, 25) * 0.015
	match foe.way:
		"wave":
			foe.z += 10.5 * quick * delta
			foe.x = clampf(foe.home + sin(foe.age * 2.1) * _half * 0.6, -_half, _half)
		"dive":
			# Bees first come down calmly, then dash for where the dragon is.
			foe.z += (8.0 + 11.0 * smoothstep(0.7, 1.5, foe.age)) * quick * delta
			if foe.age < 1.6:
				foe.x = move_toward(foe.x, at.x + (foe.home * 0.35), 3.4 * delta)
		"fall":
			foe.z += 9.0 * quick * delta
		"hover":
			if foe.age < 13.0:
				foe.z = lerpf(foe.z, _top + 13.0, 1.0 - exp(-1.6 * delta))
				foe.x = clampf(foe.home + sin(foe.age * 0.9) * 3.0, -_half, _half)
				foe.shoot -= delta
				if foe.shoot <= 0.0:
					foe.shoot = 2.3
					_spit(foe, 1, 0.0)
			else:
				foe.z += 10.0 * delta
		"boss":
			foe.z = lerpf(foe.z, _top + 15.0, 1.0 - exp(-1.2 * delta))
			foe.x = sin(foe.age * 0.6) * maxf(2.0, _half - 4.5)
			foe.shoot -= delta
			if foe.shoot <= 0.0 and foe.age > 2.0:
				var round_ := int(foe.age / 6.0) % 2
				foe.shoot = 1.9 if round_ == 0 else 2.5
				if round_ == 0:
					_spit(foe, 3 + mini(wave / 10, 2), 0.32)
				else:
					_spit(foe, 9, TAU / 9.0)
	if foe.z > _bottom + 5.0:
		foe.out = true
	if foe.hp > 0.0 and Vector2(foe.x, foe.z).distance_to(at) < foe.r + 0.75:
		_hit()
		if foe.kind != "boss":
			foe.hp = 0.0
			puff(Vector3(foe.x, 0, foe.z), 8, Color(KINDS[foe.kind].color), 7.0, 0.8)


func _spit(foe: Dictionary, amount: int, apart: float) -> void:
	var from := Vector2(foe.x, foe.z + foe.r * 0.7)
	var toward := (at - from).angle()
	for i in amount:
		orbs.append({"at": from, "way": Vector2.from_angle(toward + (i - (amount - 1) / 2.0) * apart) * (10.5 + minf(wave, 20) * 0.12), "gone": false})
	sounded.emit("zap")


# --- picture -------------------------------------------------------------------

func show_frame(delta: float) -> void:
	px = minf(view.x / 24.0, view.y / 40.0)
	field.position.z = -_travel
	aim(Vector3(0, 0, -_travel), 1.08, 34.0)
	_half = minf(REACH, view.x / px / 2.0 - 0.8) - 0.6
	_top = on_level(Vector2(view.x / 2.0, 0)).z + _travel
	_bottom = on_level(Vector2(view.x / 2.0, view.y)).z + _travel
	_slide = lerpf(_slide, clampf((at.x - dragon.position.x) / maxf(delta, 0.001), -22.0, 22.0), 1.0 - exp(-9.0 * delta))
	dragon.position = Vector3(at.x, -1.2 + sin(clock * 2.4) * 0.15, at.y)
	dragon.rotation = Vector3(0, -_slide * 0.010, -_slide * 0.032)
	dragon.scale = Vector3.ONE * 1.12
	motion.on_ground = false
	motion.speed = 7.0
	motion.turn = -_slide * 0.10
	motion.gliding = fmod(clock, 2.2) > 0.42
	if fmod(clock, 2.2) < delta:
		motion.flap()
	for kind: String in ["bat", "bee", "storm", "piece_stone", "fire", "orb", "coin", "flame", "heart"]:
		flock(kind, 140 if kind == "fire" else 60, kind not in ["fire", "orb"], field).clear()
	for foe in foes:
		var kind: Dictionary = KINDS[foe.kind]
		var size: float = kind.size * (1.0 + foe.flash * 0.10)
		var id: String = "storm" if foe.kind == "boss" else foe.kind
		if id == "piece_stone":
			flock(id).put(Vector3(foe.x, -0.8, foe.z), foe.spin + foe.age * 0.8, Vector3.ONE * size, foe.flash * 0.7, foe.age * 1.6)
		else:
			# Facing the player and leaning back, so the faces show from above.
			flock(id).put(Vector3(foe.x, -0.8 * size + sin(foe.age * 4.0) * 0.2, foe.z), PI + sin(foe.age * 2.1) * 0.15, Vector3.ONE * size, foe.flash * (0.22 if foe.kind == "boss" else 0.7), 0.75)
	for shot in shots:
		flock("fire").put(Vector3(shot.at.x, 0.2, shot.at.y), atan2(-shot.way.x, -shot.way.y), Vector3.ONE * 1.15)
	for orb in orbs:
		flock("orb").put(Vector3(orb.at.x, 0.2, orb.at.y), 0.0, Vector3.ONE * (1.45 + sin(clock * 12.0) * 0.12))
	for treat in treats:
		flock(treat.kind).put(Vector3(treat.at.x, -0.6, treat.at.y), sin(clock * 3.0) * 0.7 + (PI if treat.kind == "flame" else 0.0), Vector3.ONE * (1.7 if treat.kind != "coin" else 1.5), 0.0, -0.9 if treat.kind != "flame" else 0.9)
	for id: String in ["bat", "bee", "storm", "piece_stone", "fire", "orb", "coin", "flame", "heart"]:
		flock(id).show_all()
	_ground.position = Vector3(0, DEPTH, roundf(-_travel))
	_show_scene(int(floorf(_travel / 7.0)))


## The land below: woods at the sides, meadows and rocks in the middle, now and then a cloud under the dragon.
func _show_scene(cell: int) -> void:
	if cell == _scene_at:
		return
	_scene_at = cell
	var kinds := ["tree0", "tree1", "tree2", "pine", "bush", "crystal_blue", "crystal_yellow", "cloud", "tuft"]
	for kind: String in kinds:
		flock(kind, 200, kind != "cloud" and kind != "tuft", null, _land).clear()
	for z in range(cell - 6, cell + 11):
		for x in range(-7, 8):
			var rng := dice(x, z)
			var place := Vector3(x * 6.0 + rng.randf_range(-2, 2), DEPTH, -z * 7.0 + rng.randf_range(-2.4, 2.4))
			var wood := absf(x * 6.0 + sin(z * 0.45) * 9.0) / 30.0
			var luck := rng.randf()
			if luck < wood:
				flock("pine" if rng.randf() < 0.3 else "tree%d" % (rng.randi() % 3)).put(place, rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.35))
			elif luck < wood + 0.10:
				flock("bush").put(place, rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.0, 1.6))
			elif luck < wood + 0.17:
				flock(["bush", "crystal_blue", "crystal_yellow"][rng.randi() % 3]).put(place, rng.randf() * TAU, Vector3.ONE * rng.randf_range(1.2, 2.0))
			elif luck < wood + 0.3:
				flock("tuft").put(place, rng.randf() * TAU, Vector3.ONE * 2.2)
		var sky := dice(99, z)
		if sky.randf() < 0.16:
			flock("cloud").put(Vector3(sky.randf_range(8, 20) * (1 if sky.randf() < 0.5 else -1), -9.0, -z * 7.0), sky.randf_range(-0.4, 0.4), Vector3.ONE * sky.randf_range(1.2, 2.0))
	for kind: String in kinds:
		flock(kind).show_all()
