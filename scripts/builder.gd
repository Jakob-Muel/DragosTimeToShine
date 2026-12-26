class_name Builder
extends Node3D
## Base building: rocks on a grid. Keeps the placed rocks, saves them, and handles the finger while building.
## Tap a square to place the chosen rock, or drag one out of the menu. Drag a placed rock to move it,
## tap it to turn or remove it. Dragging the ground moves the view.

signal changed
signal refused(reason: String)

const SAVE_PATH := "user://den_base.json"
## Width of a grid square.
const CELL := 1.5
## Size of each rock in grid squares. To add one: its shape in art-source/world_export.py, its name in hud.gd.
const PIECES := {
	"stone": Vector2i(1, 1), "pillar": Vector2i(1, 1), "wall": Vector2i(2, 1), "boulder": Vector2i(2, 2),
}
## The squares that the grid covers; those too close to trees, pond or cave stay closed.
const AREA := Rect2i(-10, -13, 20, 26)
## Keeps slow phones smooth.
const MOST := 80
## A finger that moves less than this is a tap. In menu units.
const TAP := 9.0
## A rock dragged out of the menu floats this far above the finger.
const LIFT := 34.0
const GOOD := Color("5cff7a")
const BAD := Color("ff4a4a")
const PICKED := Color("ffd45e")

var world: DenWorld
var hero: Hero
var camera: DenCamera
var save_path := SAVE_PATH
var active := false
## The rock that a tap on the grid places.
var chosen := "stone"
## The placed rock that Turn and Remove work on, or empty.
var picked := {}
## Placed rocks: kind, cell (its first square), turn (quarter turns), node.
var pieces: Array[Dictionary] = []
## Squares where things lie that must not be built over, such as berries. World positions.
var keep_free: Callable = func() -> Array: return []

var _open := {}
var _taken := {}
var _shapes := {}
var _turn := 0
var _grid := MeshInstance3D.new()
var _look := ShaderMaterial.new()
var _seen := 0.0
var _ghost := MeshInstance3D.new()
var _tint := StandardMaterial3D.new()

# What the finger does: "" nothing, "tap", "pan", "new" (a rock out of the menu) or "move" (a placed rock).
var _doing := ""
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _moving := {}
var _grab := Vector3.ZERO
var _cell := Vector2i.ZERO


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for x in range(AREA.position.x, AREA.end.x):
		for z in range(AREA.position.y, AREA.end.y):
			if _is_open(Vector2i(x, z)):
				_open[Vector2i(x, z)] = true
	var image := Image.create_empty(AREA.size.x, AREA.size.y, false, Image.FORMAT_R8)
	for cell: Vector2i in _open:
		image.set_pixelv(cell - AREA.position, Color.WHITE)
	var plane := PlaneMesh.new()
	plane.size = Vector2(AREA.size) * CELL
	_look.shader = preload("res://shaders/grid.gdshader")
	_look.render_priority = 121  # after the outlines (den_camera.gd), which would paint over it
	_look.set_shader_parameter("cells", ImageTexture.create_from_image(image))
	_look.set_shader_parameter("size", Vector2(AREA.size))
	_grid.mesh = plane
	_grid.material_override = _look
	_grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grid.position = _middle(AREA.position, AREA.size) + Vector3(0, 0.04, 0)
	_grid.visible = false
	add_child(_grid)
	_tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tint.render_priority = 122
	_ghost.material_override = world.paint
	_ghost.material_overlay = _tint
	_ghost.visible = false
	add_child(_ghost)
	load_saved()


func _process(delta: float) -> void:
	_seen = move_toward(_seen, 1.0 if active else 0.0, delta * 3.0)
	_grid.visible = _seen > 0.0
	_look.set_shader_parameter("seen", _seen)
	if _doing in ["new", "move"]:
		_pan_at_edge(delta)
		_show_ghost()
	elif picked and active:
		_spot(picked.cell, footprint(picked.kind, picked.turn), PICKED)
	elif _doing != "tap":
		_spot(Vector2i.ZERO, Vector2i.ZERO, PICKED)


func set_active(on: bool) -> void:
	cancel()
	active = on
	picked = {}


# --- the grid --------------------------------------------------------------------

static func footprint(kind: String, turn: int) -> Vector2i:
	var size: Vector2i = PIECES[kind]
	return Vector2i(size.y, size.x) if turn % 2 else size


func _middle(cell: Vector2i, size: Vector2i) -> Vector3:
	return Vector3(cell.x + size.x / 2.0, 0, cell.y + size.y / 2.0) * CELL


## The first square of a rock whose middle is nearest to a point.
func cell_at(at: Vector3, size := Vector2i.ONE) -> Vector2i:
	return Vector2i(roundi(at.x / CELL - size.x / 2.0), roundi(at.z / CELL - size.y / 2.0))


static func _squares(cell: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var all: Array[Vector2i] = []
	for x in size.x:
		for z in size.y:
			all.append(cell + Vector2i(x, z))
	return all


## How far a point is from a block of squares; 0 inside.
static func _gap(at: Vector3, cell: Vector2i, size: Vector2i) -> float:
	var block := Rect2(Vector2(cell) * CELL, Vector2(size) * CELL)
	var point := Vector2(at.x, at.z)
	return point.distance_to(point.clamp(block.position, block.end))


func _is_open(cell: Vector2i) -> bool:
	var layout: Dictionary = world.layout
	for x in 3:
		for z in 3:
			var at := Vector3(cell.x + x / 2.0, 0, cell.y + z / 2.0) * CELL
			var pond := Vector2((at.x - layout.pond[0]) / (layout.pond[2] + 0.4), (at.z - layout.pond[1]) / (layout.pond[3] + 0.4))
			var hill := Vector2((at.x - layout.cave[0]) / 6.2, (at.z - layout.cave[1]) / 5.0)
			if world.rim(at) > 0.9 or pond.length() < 1.0 or hill.length() < 1.0:
				return false
	# The yard in front of the cave stays free: the dragon wakes up there.
	if _gap(Vector3(layout.plaza[0], 0, layout.plaza[1]), cell, Vector2i.ONE) < layout.plaza[2]:
		return false
	for thing: Array in layout.things:
		var kind: String = thing[0]
		var room: float = thing[4] * (1.1 if kind.begins_with("rock") else 0.6)
		if _gap(Vector3(thing[1], 0, thing[2]), cell, Vector2i.ONE) < room:
			return false
	return true


## Whether a rock can stand there. `but` is the rock being moved or turned.
func fits(kind: String, cell: Vector2i, turn: int, but := {}) -> bool:
	var size := footprint(kind, turn)
	for square in _squares(cell, size):
		if not _open.has(square) or (_taken.has(square) and not is_same(_taken[square], but)):
			return false
	if _gap(hero.global_position, cell, size) < 0.6:
		return false
	for at: Vector3 in keep_free.call():
		if _gap(at, cell, size) < 0.3:
			return false
	return true


# --- placing ---------------------------------------------------------------------

func place(kind: String, cell: Vector2i, turn: int) -> bool:
	if pieces.size() >= MOST:
		refused.emit("most")
		return false
	if not fits(kind, cell, turn):
		refused.emit("no_room")
		return false
	_add(kind, cell, turn)
	picked = pieces[-1]
	# Rocks of the same kind should not all look the same.
	if PIECES[kind].x == PIECES[kind].y:
		_turn = randi() % 4
	_done()
	return true


func turn_picked() -> void:
	if picked.is_empty():
		return
	var turn: int = (picked.turn + 1) % 4
	for shift: Vector2i in [Vector2i.ZERO, Vector2i.UP, Vector2i.LEFT]:
		if fits(picked.kind, picked.cell + shift, turn, picked):
			_put(picked, picked.cell + shift, turn)
			_turn = turn
			_done()
			return
	refused.emit("no_room")


func remove_picked() -> void:
	if picked.is_empty():
		return
	_free_squares(picked)
	picked.node.queue_free()
	pieces.erase(picked)
	picked = {}
	_done()


func _done() -> void:
	save()
	changed.emit()


func _add(kind: String, cell: Vector2i, turn: int) -> void:
	var node := MeshInstance3D.new()
	node.mesh = _mesh(kind)
	node.material_override = world.paint
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	if not _shapes.has(kind):
		var solid := ConcavePolygonShape3D.new()
		solid.backface_collision = true
		solid.set_faces(node.mesh.get_faces())
		_shapes[kind] = solid
	shape.shape = _shapes[kind]
	body.add_child(shape)
	node.add_child(body)
	add_child(node)
	var piece := {"kind": kind, "cell": cell, "turn": turn, "node": node}
	body.set_meta("piece", piece)
	pieces.append(piece)
	_put(piece, cell, turn)


func _put(piece: Dictionary, cell: Vector2i, turn: int) -> void:
	_free_squares(piece)
	piece.cell = cell
	piece.turn = turn
	var size := footprint(piece.kind, turn)
	for square in _squares(cell, size):
		_taken[square] = piece
	piece.node.transform = _stand(piece.kind, cell, turn)


func _free_squares(piece: Dictionary) -> void:
	for square: Vector2i in _taken.keys():
		if is_same(_taken[square], piece):
			_taken.erase(square)


func _stand(kind: String, cell: Vector2i, turn: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn * PI / 2.0), _middle(cell, footprint(kind, turn)))


func _mesh(kind: String) -> Mesh:
	return load(DenWorld.PATH + "piece_%s.res" % kind)


# --- the finger --------------------------------------------------------------------

## A rock in the menu was pressed. It becomes the chosen one, and can be dragged out.
func choose(kind: String) -> void:
	chosen = kind
	picked = {}
	_turn = 0 if PIECES[kind].x != PIECES[kind].y else randi() % 4


func drag_out(point: Vector2) -> void:
	_doing = "new"
	_last = point
	_show_ghost()


func press(point: Vector2) -> void:
	cancel()
	_doing = "tap"
	_from = point
	_last = point
	_moving = _piece_under(point)
	if _moving:
		_grab = _moving.node.position - camera.ground_point(point)
	else:
		_cell = cell_at(camera.ground_point(point), footprint(chosen, _turn))
		_spot(_cell, footprint(chosen, _turn), GOOD if fits(chosen, _cell, _turn) else BAD)


func drag(point: Vector2) -> void:
	if _doing == "tap" and point.distance_to(_from) > TAP:
		_doing = "move" if _moving else "pan"
		_last = _from
		if _moving:
			picked = _moving
			_moving.node.visible = false
	if _doing == "pan":
		camera.pan(camera.ground_point(_last) - camera.ground_point(point))
	_last = point


func release(point: Vector2) -> void:
	_last = point
	var was := _doing
	match was:
		"tap":
			if _moving:
				picked = {} if is_same(picked, _moving) else _moving
			elif picked and not fits(chosen, _cell, _turn):
				picked = {}  # a tap next to everything lets go of the rock
			else:
				place(chosen, _cell, _turn)
		"new":
			_show_ghost()
			# Dropped back on the menu: the child changed its mind.
			if point.y < camera.view_size.y - 90.0:
				place(chosen, _cell, _turn)
		"move":
			_show_ghost()
			if fits(_moving.kind, _cell, _moving.turn, _moving):
				_put(_moving, _cell, _moving.turn)
				_done()
			else:
				refused.emit("no_room")
	cancel()


## Lets go of everything. A rock that was being moved goes back to where it stood.
func cancel() -> void:
	if _moving:
		_moving.node.visible = true
	_moving = {}
	_doing = ""
	_ghost.visible = false


func _piece_under(point: Vector2) -> Dictionary:
	var pixel := camera.pixel(point)
	var from := camera.project_ray_origin(pixel)
	var ray := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(pixel) * 200.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.collider.get_meta("piece", {}) if hit else {}


func _show_ghost() -> void:
	var kind: String = _moving.kind if _doing == "move" else chosen
	var turn: int = _moving.turn if _doing == "move" else _turn
	var at := camera.ground_point(_last) + _grab if _doing == "move" else camera.ground_point(_last - Vector2(0, LIFT))
	_cell = cell_at(at, footprint(kind, turn))
	var good := fits(kind, _cell, turn, _moving)
	_ghost.visible = true
	_ghost.mesh = _mesh(kind)
	_ghost.transform = _stand(kind, _cell, turn).translated(Vector3(0, 0.3, 0))
	_tint.albedo_color = Color(GOOD if good else BAD, 0.25 if good else 0.5)
	_spot(_cell, footprint(kind, turn), GOOD if good else BAD)


func _spot(cell: Vector2i, size: Vector2i, color: Color) -> void:
	var first := cell - AREA.position
	_look.set_shader_parameter("spot", Vector4(first.x, first.y, size.x, size.y))
	_look.set_shader_parameter("spot_color", color)


## Holding a rock at the edge of the screen moves the view on.
func _pan_at_edge(delta: float) -> void:
	var view := camera.view_size
	var way := Vector3.ZERO
	if _last.x < 26.0:
		way.x = -1
	elif _last.x > view.x - 26.0:
		way.x = 1
	if _last.y < 60.0:
		way.z = -1
	elif _last.y > view.y - 110.0 and _last.y < view.y - 75.0:
		way.z = 1
	camera.pan(way * 7.0 * delta)


# --- saving ------------------------------------------------------------------------

func save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the base.")
		return
	var list := pieces.map(func(p: Dictionary) -> Array: return [p.kind, p.cell.x, p.cell.y, p.turn])
	file.store_string(JSON.stringify({"version": 1, "pieces": list}))


func load_saved() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or not data.get("pieces") is Array:
		return
	for entry: Variant in data.pieces:
		if not entry is Array or entry.size() != 4 or not PIECES.has(entry[0]) or pieces.size() >= MOST:
			continue
		var cell := Vector2i(int(entry[1]), int(entry[2]))
		var turn := posmod(int(entry[3]), 4)
		if fits(entry[0], cell, turn):
			_add(entry[0], cell, turn)
