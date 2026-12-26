class_name MeadowGame
extends MiniGame
## Run around the wild meadow while pests come from all sides. The dragon fights by itself; blue gems fill the bar,
## and every full bar lets the player choose one of three powers. Hold out for three minutes and beat the big golem.

signal choosing(powers: Array[String])

const LENGTH := 180.0
const RUN := 7.4
const MOST_FOES := 90
const MOST_LEVEL := 5
const CELL := 8.0
const PITCH := 0.86
const KINDS := {
	"beetle": {"hp": 1.0, "speed": 2.5, "r": 0.85, "size": 1.0, "gems": 1, "color": "ee4f42"},
	"shroom": {"hp": 2.6, "speed": 2.1, "r": 0.9, "size": 1.0, "gems": 2, "color": "ff8f33"},
	"bat": {"hp": 1.0, "speed": 4.3, "r": 0.7, "size": 0.95, "gems": 1, "color": "6f86d6"},
	"golem": {"hp": 14.0, "speed": 1.7, "r": 1.4, "size": 1.1, "gems": 6, "color": "a9b1c6"},
	"boss": {"hp": 75.0, "speed": 2.3, "r": 3.0, "size": 2.4, "gems": 14, "color": "a9b1c6"},
}
## What the player can choose. Each can be taken up to MOST_LEVEL times.
const POWERS: Array[String] = ["flame", "orbs", "gust", "bolt", "swift", "magnet", "strong", "heart"]

var at := Vector2.ZERO
var levels := {"flame": 1, "orbs": 0, "gust": 0, "bolt": 0, "swift": 0, "magnet": 0, "strong": 0, "heart": 0}
var level := 1
var gems := 0
var beaten := 0
var foes: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var loot: Array[Dictionary] = []

var _heading := 0.0
var _speed := 0.0
var _turn := 0.0
var _spawn := 1.0
var _flame := 0.6
var _gust := 1.0
var _bolt := 1.0
var _ring := 0.0               ## how far the gust has come, 0 = none
var _strikes: Array[Dictionary] = []
var _bosses := 0
var _finale := false
var _ground: MeshInstance3D
var _wind := MeshInstance3D.new()
var _wind_look := StandardMaterial3D.new()
var _things := {}              ## cell -> trees and rocks standing there
var _scene_at := Vector2i(9999, 0)
var _frame := 0


func hint() -> String:
	return "meadow_hint"


func build() -> void:
	most_hearts = 5
	hearts = 5
	_ground = meadow(Vector2(150, 150))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.86
	ring.outer_radius = 1.0
	ring.rings = 40
	ring.ring_segments = 6
	_wind.mesh = ring
	_wind_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wind_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wind_look.render_priority = 121  # above the outlines
	_wind.material_override = _wind_look
	_wind.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wind)


func gems_needed() -> int:
	return 4 + level * 3


func power() -> float:
	return 1.0 + levels.strong * 0.45


func time_left() -> float:
	return maxf(0.0, LENGTH - clock)


# --- one step ------------------------------------------------------------------

func play(delta: float) -> void:
	_frame += 1
	_run(delta)
	_send_foes(delta)
	_move_foes(delta)
	_fight(delta)
	_collect(delta)
	if _finale and not foes.any(func(foe: Dictionary) -> bool: return foe.kind == "boss"):
		coins += 10
		finish(true)
	elif gems >= gems_needed():
		gems -= gems_needed()
		level += 1
		sounded.emit("power")
		var picks := _offer()
		if picks.size() > 0:
			stick = Vector2.ZERO
			choosing.emit(picks)


func _run(delta: float) -> void:
	var goal: float = RUN * (1.0 + levels.swift * 0.11) * minf(1.0, stick.length())
	var before := _heading
	if stick.length() > 0.05:
		var off := wrapf(atan2(-stick.x, -stick.y) - _heading, -PI, PI)
		_heading = wrapf(_heading + clampf(off * 14.0, -11.0, 11.0) * delta, -PI, PI)
	_speed = move_toward(_speed, goal, 45.0 * delta)
	_turn = wrapf(_heading - before, -PI, PI) / delta
	# Dodging has to answer at once, so the dragon goes where the thumb points even while it still turns.
	var way := stick.normalized() if stick.length() > 0.05 else Vector2(-sin(_heading), -cos(_heading))
	at = _around_things(at + way * _speed * delta, 0.8)


func _cell(where: Vector2) -> Vector2i:
	return Vector2i((where / CELL).floor())


## The tree or rock of a cell: x, z, radius. Radius 0 if there is none. It never reaches into the next cell.
func _thing(cell: Vector2i) -> Vector3:
	if not _things.has(cell):
		var rng := dice(cell.x, cell.y)
		var spot := (Vector2(cell) + Vector2(rng.randf_range(0.35, 0.65), rng.randf_range(0.35, 0.65))) * CELL
		var kind := rng.randf()
		var near := cell.x in [-1, 0] and cell.y in [-1, 0]
		_things[cell] = Vector3(spot.x, spot.y, 0.0 if near or kind > 0.42 else (0.65 if kind < 0.24 else 1.25))
	return _things[cell]


func _around_things(where: Vector2, size: float) -> Vector2:
	var thing := _thing(_cell(where))
	if thing.z > 0.0:
		var off := where - Vector2(thing.x, thing.y)
		var least := thing.z + size
		if off.length() < least:
			return Vector2(thing.x, thing.y) + (off.normalized() if off != Vector2.ZERO else Vector2.RIGHT) * least
	return where


# --- pests ---------------------------------------------------------------------

func _edge() -> Vector2:
	return Vector2(view.x / px / 2.0 + 2.0, view.y / px / 2.0 / sin(PITCH) + 2.5)


func _send_foes(delta: float) -> void:
	if clock > LENGTH / 2.0 and _bosses == 0 or clock >= LENGTH and _bosses == 1:
		_bosses += 1
		_finale = _bosses == 2
		_add_foe("boss")
		toasted.emit("boss", "")
		sounded.emit("zap")
	_spawn -= delta
	if _spawn > 0.0 or foes.size() >= MOST_FOES:
		return
	var part := clampf(clock / LENGTH, 0.0, 1.0)
	_spawn = lerpf(1.15, 0.30, sqrt(part)) * (2.2 if _finale else 1.0)
	var luck := randf()
	var kind := "beetle"
	if clock > 100.0 and luck < 0.045:
		kind = "golem"
	elif clock > 60.0 and luck < 0.28:
		kind = "bat"
	elif clock > 28.0 and luck < 0.58:
		kind = "shroom"
	_add_foe(kind)
	# Now and then a whole ring of them, a moment to run for it.
	if int(clock) % 32 >= 30 and foes.size() < 60:
		_spawn = 2.4
		for i in 9 + int(part * 8.0):
			_add_foe("beetle" if clock < 95.0 else "bat")


func _add_foe(kind: String) -> void:
	var data: Dictionary = KINDS[kind]
	var hp: float = data.hp * (1.0 + clock / LENGTH * 1.1)
	foes.append({"kind": kind, "at": at + _somewhere_outside(), "hp": hp, "full": hp, "r": data.r, "speed": data.speed * randf_range(0.9, 1.1), "flash": 0.0, "push": Vector2.ZERO, "age": randf() * 3.0, "burn": 0.0, "look": 0.0})


func _somewhere_outside() -> Vector2:
	var edge := _edge()
	var side := randf_range(-1.0, 1.0)
	if randf() < edge.y / (edge.x + edge.y):
		return Vector2(edge.x * (1 if randf() < 0.5 else -1), side * edge.y)
	return Vector2(side * edge.x, edge.y * (1 if randf() < 0.5 else -1))


func _move_foes(delta: float) -> void:
	var edge := _edge() * 1.5
	var crowd := {}
	for foe in foes:
		var cell := Vector2i((foe.at / 2.2).floor())
		if crowd.has(cell):
			crowd[cell].append(foe)
		else:
			crowd[cell] = [foe]
	for i in foes.size():
		var foe := foes[i]
		foe.age += delta
		foe.flash = maxf(0.0, foe.flash - delta * 8.0)
		foe.burn = maxf(0.0, foe.burn - delta)
		var off: Vector2 = at - foe.at
		if absf(off.x) > edge.x or absf(off.y) > edge.y:
			foe.at = at + _somewhere_outside()  # left behind: come back from ahead
			continue
		var way := off.normalized()
		foe.look = atan2(-way.x, -way.y)
		foe.at += (way * foe.speed + foe.push) * delta
		foe.push *= exp(-7.0 * delta)
		# Keep apart. Half of them each time is enough.
		if (i + _frame) % 2 == 0:
			for other: Dictionary in crowd.get(Vector2i((foe.at / 2.2).floor()), []):
				if not is_same(other, foe):
					var gap: Vector2 = foe.at - other.at
					var least: float = (foe.r + other.r) * 0.85
					if gap.length_squared() < least * least and gap != Vector2.ZERO:
						foe.at += gap.normalized() * (least - gap.length()) * (0.1 if foe.r > other.r else 0.4)
		if foe.kind != "bat" and foe.kind != "boss":
			foe.at = _around_things(foe.at, foe.r * 0.7)
		if off.length() < foe.r + 0.6 and hurt():
			puff(Vector3(at.x, 1.2, at.y), 10, Color("ff78b0"))
			# Everything around is pushed back, so the player gets out of the crowd.
			for other in foes:
				var back: Vector2 = other.at - at
				if back.length() < 5.0:
					other.push += back.normalized() * (18.0 if other.kind != "boss" else 5.0)


func _strike(foe: Dictionary, damage: float, push: Vector2) -> void:
	if foe.hp <= 0.0:
		return
	foe.hp -= damage
	foe.flash = 1.0
	foe.push += push * (0.15 if foe.kind == "boss" else (0.4 if foe.kind == "golem" else 1.0))
	if foe.hp > 0.0:
		return
	var data: Dictionary = KINDS[foe.kind]
	beaten += 1
	score += int(data.gems) * 10
	sounded.emit("poof")
	puff(Vector3(foe.at.x, 0.8, foe.at.y), 24 if foe.kind == "boss" else 6, Color(data.color), 12.0 if foe.kind == "boss" else 5.0, 1.3 if foe.kind == "boss" else 0.6)
	for i in int(data.gems):
		_drop("gem", foe.at + Vector2.from_angle(i * 2.4) * 0.35 * i)
	if foe.kind in ["golem", "boss"] or randf() < 0.05:
		_drop("coin", foe.at + Vector2(0.8, 0))
	if foe.kind == "boss" or randf() < 0.008:
		_drop("heart", foe.at - Vector2(0.8, 0))


# --- the dragon's powers ---------------------------------------------------------

func _nearest(reach: float, but: Array) -> Dictionary:
	var best := {}
	var least := reach
	for foe in foes:
		var far: float = foe.at.distance_to(at) - foe.r
		if far < least and foe.hp > 0.0 and not but.any(func(other: Dictionary) -> bool: return is_same(other, foe)):
			least = far
			best = foe
	return best


func _fight(delta: float) -> void:
	_flame -= delta
	if _flame <= 0.0:
		var aimed := []
		for i in levels.flame:
			var foe := _nearest(13.0, aimed)
			if foe.is_empty() and aimed.size() > 0:
				foe = aimed[0]
			if foe.is_empty():
				break
			aimed.append(foe)
			var way: Vector2 = (foe.at - at).normalized().rotated(0.0 if i < 1 else randf_range(-0.12, 0.12))
			shots.append({"at": at + way * 1.2, "way": way * 17.0, "left": 1.0, "gone": false})
		_flame = 0.72 if aimed.size() > 0 else 0.1
		if aimed.size() > 0:
			sounded.emit("fire")
	for shot in shots:
		shot.at += shot.way * delta
		shot.left -= delta
		for foe in foes:
			if foe.hp > 0.0 and foe.at.distance_squared_to(shot.at) < (foe.r + 0.45) * (foe.r + 0.45):
				shot.gone = true
				_strike(foe, power(), shot.way * 0.25)
				puff(Vector3(shot.at.x, 1.0, shot.at.y), 3, Color("ffc63c"), 4.0, 0.35)
				break
	shots = shots.filter(func(shot: Dictionary) -> bool: return not shot.gone and shot.left > 0.0)
	if levels.orbs > 0:
		for i in _orb_count():
			var spot := _orb(i)
			for foe in foes:
				if foe.burn <= 0.0 and foe.at.distance_squared_to(spot) < (foe.r + 0.6) * (foe.r + 0.6):
					foe.burn = 0.45
					_strike(foe, power() * 0.8, (foe.at - at).normalized() * 6.0)
	if levels.gust > 0:
		_gust -= delta
		if _gust <= 0.0:
			_gust = 4.6 - levels.gust * 0.5
			_ring = 0.01
			motion.flap()
			sounded.emit("flap")
	if _ring > 0.0:
		var before := _ring
		_ring += 17.0 * delta
		for foe in foes:
			var far: float = foe.at.distance_to(at)
			if far >= before and far < _ring:
				_strike(foe, power() * 0.7, (foe.at - at).normalized() * 13.0)
		if _ring > 4.2 + levels.gust * 0.9:
			_ring = 0.0
	if levels.bolt > 0:
		_bolt -= delta
		if _bolt <= 0.0:
			_bolt = 2.6
			var edge := _edge() - Vector2(3, 4)
			var seen := foes.filter(func(foe: Dictionary) -> bool: return absf(foe.at.x - at.x) < edge.x and absf(foe.at.y - at.y) < edge.y)
			seen.shuffle()
			for foe: Dictionary in seen.slice(0, levels.bolt + 1):
				_strikes.append({"at": foe.at, "left": 0.26})
				_strike(foe, power() * 2.4, Vector2.ZERO)
				puff(Vector3(foe.at.x, 0.4, foe.at.y), 5, Color("fff6a8"), 7.0, 0.35)
			if seen.size() > 0:
				sounded.emit("zap")
	for strike in _strikes:
		strike.left -= delta
	_strikes = _strikes.filter(func(strike: Dictionary) -> bool: return strike.left > 0.0)
	foes = foes.filter(func(foe: Dictionary) -> bool: return foe.hp > 0.0)


func _orb_count() -> int:
	return int(levels.orbs) + 1


func _orb(i: int) -> Vector2:
	return at + Vector2.from_angle(clock * 3.1 + i * TAU / _orb_count()) * (2.9 + levels.orbs * 0.15)


# --- gems and powers -------------------------------------------------------------

func _drop(kind: String, where: Vector2) -> void:
	if loot.size() > 150:
		loot.pop_front()
	loot.append({"kind": kind, "at": where, "gone": false, "fly": 0.0})


func _collect(delta: float) -> void:
	var reach: float = 2.9 + levels.magnet * 1.5
	for thing in loot:
		var off: Vector2 = at - thing.at
		if thing.fly > 0.0 or off.length_squared() < reach * reach:
			thing.fly += delta
			thing.at += off.normalized() * minf(off.length(), (6.0 + thing.fly * 40.0) * delta)
			if off.length() < 0.9:
				thing.gone = true
				match thing.kind:
					"gem":
						gems += 1
						sounded.emit("shine")
					"coin":
						coins += 1
						sounded.emit("coin")
					"heart":
						hearts = mini(most_hearts, hearts + 1)
						sounded.emit("power")
	loot = loot.filter(func(thing: Dictionary) -> bool: return not thing.gone)


## Three different powers to choose from. A heart only when one is missing.
func _offer() -> Array[String]:
	var open := POWERS.filter(func(id: String) -> bool: return hearts < most_hearts if id == "heart" else levels[id] < MOST_LEVEL)
	open.shuffle()
	var picks: Array[String] = []
	picks.assign(open.slice(0, 3))
	return picks


func choose(id: String) -> void:
	levels[id] += 1
	if id == "heart":
		hearts = mini(most_hearts, hearts + 2)
	safe = maxf(safe, 0.6)


# --- picture -------------------------------------------------------------------

func show_frame(delta: float) -> void:
	px = minf(view.x / 18.5, view.y / 27.0)
	motion.on_ground = true
	motion.speed = lerpf(motion.speed, _speed, 1.0 - exp(-16.0 * delta))
	motion.turn = lerpf(motion.turn, clampf(_turn, -4.0, 4.0), 1.0 - exp(-10.0 * delta))
	motion.cheering = over and hearts > 0
	dragon.position = Vector3(at.x, 0, at.y)
	dragon.rotation.y = _heading
	aim(Vector3(at.x, 0.8, at.y), PITCH, 30.0)
	var crowds := ["beetle", "shroom", "bat", "golem", "fire", "gem", "coin", "heart", "bolt"]
	for kind: String in crowds:
		flock(kind, 160 if kind == "gem" else 100, kind not in ["gem", "fire", "bolt"]).clear()
	for foe in foes:
		var size: float = KINDS[foe.kind].size * (1.0 + foe.flash * 0.12)
		# They hop: long in the air, flat on the ground.
		var beat: float = foe.age * (5.0 if foe.kind == "golem" or foe.kind == "boss" else 9.0)
		var hop := absf(sin(beat))
		var shape := Vector3(size * (1.06 - hop * 0.10), size * (0.92 + hop * 0.13), size * (1.06 - hop * 0.10))
		var up := 0.75 + sin(foe.age * 5.0) * 0.18 if foe.kind == "bat" else hop * 0.22 * size
		flock("golem" if foe.kind == "boss" else foe.kind).put(Vector3(foe.at.x, up, foe.at.y), foe.look + sin(beat) * 0.10, shape, foe.flash * (0.3 if foe.kind == "boss" else 0.75))
	for shot in shots:
		flock("fire").put(Vector3(shot.at.x, 1.1, shot.at.y), atan2(-shot.way.x, -shot.way.y))
	if levels.orbs > 0:
		for i in _orb_count():
			var spot := _orb(i)
			var off := spot - at
			flock("fire").put(Vector3(spot.x, 1.0, spot.y), atan2(off.y, -off.x), Vector3.ONE * 1.25)
	for thing in loot:
		var size := 0.75 if thing.kind == "gem" else 1.0
		flock(thing.kind).put(Vector3(thing.at.x, 0.12 + 0.08 * sin(clock * 5.0 + thing.at.x), thing.at.y), clock * 2.2, Vector3.ONE * size)
	for strike in _strikes:
		flock("bolt").put(Vector3(strike.at.x, 0, strike.at.y), 0.0, Vector3(1.2, 1.5, 1.2) * minf(1.0, strike.left * 9.0))
	for kind: String in crowds:
		flock(kind).show_all()
	_wind.visible = _ring > 0.3
	if _wind.visible:
		_wind.position = Vector3(at.x, 0.6, at.y)
		_wind.scale = Vector3(_ring, minf(_ring, 1.2), _ring)
		_wind_look.albedo_color = Color(0.86, 0.98, 1.0, 0.7 * (1.0 - _ring / (5.2 + levels.gust * 0.9)))
	_ground.position = Vector3(roundf(at.x), 0, roundf(at.y))
	_show_scene(_cell(at))


func _show_scene(cell: Vector2i) -> void:
	if cell == _scene_at:
		return
	_scene_at = cell
	var kinds := ["tree0", "tree1", "tree2", "rock0", "rock1", "bush", "tuft", "flower_white", "flower_pink", "flower_yellow", "crystal_blue"]
	for kind: String in kinds:
		flock(kind, 220, kind.begins_with("tree") or kind.begins_with("rock") or kind == "bush").clear()
	for x in range(cell.x - 5, cell.x + 6):
		for y in range(cell.y - 6, cell.y + 6):
			var thing := _thing(Vector2i(x, y))
			var rng := dice(x + 5000, y)
			if thing.z > 1.0:
				flock("rock%d" % (rng.randi() % 2)).put(Vector3(thing.x, -0.05, thing.y), rng.randf() * TAU, Vector3.ONE * 1.25)
			elif thing.z > 0.0:
				flock("tree%d" % (rng.randi() % 3)).put(Vector3(thing.x, -0.06, thing.y), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.62, 0.74))
			for i in 7:
				var kind: String = ["tuft", "tuft", "tuft", "flower_white", "flower_pink", "flower_yellow", "tuft"][i]
				flock(kind).put(Vector3((x + rng.randf()) * CELL, 0, (y + rng.randf()) * CELL), rng.randf() * TAU, Vector3.ONE * rng.randf_range(0.9, 1.4))
	for kind: String in kinds:
		flock(kind).show_all()
