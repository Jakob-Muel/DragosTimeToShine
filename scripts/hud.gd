extends Node2D
## Everything drawn over the den: name plate, bars and buttons, or the stick and jump button
## while running around, or the rocks while building. Also draws hearts, sparks and the brush.

signal pressed(id: String)
signal jump(down: bool)

const INK := Color("1c1138")
const PANEL := [Color(0.24, 0.19, 0.47, 0.90), Color(0.09, 0.06, 0.22, 0.92)]
const GOLD := [Color("ffeaa0"), Color("c9822a")]
const CREAM := Color("fff4d6")
const BUTTONS := [["feed", "berry", "ee5a3c"], ["groom", "brush", "2f9be0"], ["train", "wing", "4fae48"], ["cup", "cup", "f0a02c"]]
const SIDE_BUTTONS := [["run", "run", "2fa79a"], ["new", "dice", "9a62d8"], ["build", "build", "c98a2e"]]
const BUILD_BUTTONS := [["stone", "7c84a2"], ["wall", "7c84a2"], ["pillar", "7c84a2"], ["boulder", "7c84a2"]]
const BUILD_SIDE := [["done", "4fae48"], ["run", "2fa79a"]]
const PICK_BUTTONS := [["turn", "2f9be0"], ["remove", "ee5a3c"]]
const STICK_REACH := 34.0
const NEEDS := [["food", "f0483c"], ["shine", "2fb8d8"], ["love", "f060a0"]]
const WORDS := {
	"en": {"feed": "Feed", "groom": "Groom", "train": "Train", "cup": "Cup", "soon": "Coming soon!", "full": "%s is full!", "clean": "%s is shiny!", "brush_hint": "Brush %s!", "level": "Level %s!", "lv": "Lv%d", "run": "Run!", "new": "New", "den": "Den", "jump": "Jump", "run_hint": "Hold jump to glide!",
		"build": "Build", "done": "Done", "turn": "Turn", "remove": "Remove", "stone": "Stone", "wall": "Wall", "pillar": "Pillar", "boulder": "Boulder", "build_hint": "Tap a square to build!", "no_room": "No room here!", "most": "The den is full of rocks!"},
	"de": {"feed": "Futter", "groom": "Putzen", "train": "Üben", "cup": "Pokal", "soon": "Kommt bald!", "full": "%s ist satt!", "clean": "%s glänzt!", "brush_hint": "Bürste %s!", "level": "Level %s!", "lv": "Lv%d", "run": "Los!", "new": "Neu", "den": "Höhle", "jump": "Sprung", "run_hint": "Halten zum Gleiten!",
		"build": "Bauen", "done": "Fertig", "turn": "Drehen", "remove": "Weg", "stone": "Stein", "wall": "Mauer", "pillar": "Säule", "boulder": "Fels", "build_hint": "Tippe auf ein Feld!", "no_room": "Hier ist kein Platz!", "most": "Die Höhle ist voll!"},
}

var words: Dictionary = WORDS.en
## Where the stick points, up to 1 long.
var stick := Vector2.ZERO
var _den: Node3D
var _held := ""
var _held_by := -1
var _stick_by := -1
var _stick_home := Vector2.ZERO
var _look_by := -1
var _look_last := Vector2.ZERO
var _jump_by := -1
var _toast := ""
var _toast_left := 0.0
var _shown := {"food": 0.0, "shine": 0.0, "love": 0.0}
var _icons := {}
var _font: FontFile = preload("res://assets/lilita.ttf")


func setup(den: Node3D) -> void:
	_den = den
	words = WORDS.de if OS.get_locale_language() == "de" else WORDS.en
	for button: Array in BUTTONS + SIDE_BUTTONS + [["den", "den"], ["jump", "jump"], ["food", "berry"], ["shine", "spark"], ["love", "heart"], ["coin", "coin"], ["done", "done"], ["turn", "turn"], ["remove", "remove"]]:
		_icons[button[0]] = load("res://assets/ui_%s.svg" % button[1])
	for button: Array in BUILD_BUTTONS:
		_icons[button[0]] = load("res://assets/piece_%s.png" % button[0])
	for need: Array in NEEDS:
		_shown[need[0]] = den.care.needs[need[0]]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func toast(key: String, value := "") -> void:
	toast_text(words[key] % (value if value != "" else _den.genes.name) if "%s" in words[key] else words[key])


func toast_text(text: String) -> void:
	_toast = text
	_toast_left = 1.8


# --- touches -------------------------------------------------------------------

## Returns true if the touch belongs to a control.
func press(finger: int, point: Vector2) -> bool:
	if _den.riding:
		if den_rect().grow(4).has_point(point):
			_held = "den"
			_held_by = finger
		elif jump_center().distance_to(point) < 34.0:
			_jump_by = finger
			jump.emit(true)
		elif point.x < _view().x * 0.5 and _stick_by < 0:
			_stick_by = finger
			_stick_home = point
			stick = Vector2.ZERO
		elif _look_by < 0:
			_look_by = finger
			_look_last = point
		return true
	for id in _shown_buttons():
		if rect_of(id).grow(2).has_point(point):
			_held = id
			_held_by = finger
			return true
	return false


func release(finger: int, point: Vector2) -> void:
	if finger == _stick_by:
		_stick_by = -1
		stick = Vector2.ZERO
	if finger == _look_by:
		_look_by = -1
	if finger == _jump_by:
		_jump_by = -1
		jump.emit(false)
	if finger == _held_by:
		var id := _held
		_held = ""
		_held_by = -1
		if id != "" and rect_of(id).grow(8).has_point(point):
			pressed.emit(id)


## The rock whose menu button this finger is dragging upwards, once. Empty if there is none.
func pull_out(finger: int, point: Vector2) -> String:
	if finger != _held_by or not Builder.PIECES.has(_held) or point.y > rect_of(_held).position.y - 4.0:
		return ""
	var kind := _held
	_held = ""
	_held_by = -1
	return kind


## Moves the stick. Returns how far the looking finger moved.
func drag(finger: int, point: Vector2) -> Vector2:
	if finger == _stick_by:
		var off := point - _stick_home
		if off.length() > STICK_REACH:  # the stick follows a thumb that wanders off
			_stick_home = point - off.limit_length(STICK_REACH)
			off = point - _stick_home
		var strength := clampf((off.length() / STICK_REACH - 0.15) / 0.75, 0.0, 1.0)
		stick = off.normalized() * strength
	elif finger == _look_by:
		var by := point - _look_last
		_look_last = point
		return by
	return Vector2.ZERO


func let_go() -> void:
	_stick_by = -1
	_look_by = -1
	_jump_by = -1
	_held = ""
	_held_by = -1
	stick = Vector2.ZERO


func _shown_buttons() -> Array[String]:
	if _den.builder.active:
		var shown: Array[String] = ["done", "run", "stone", "wall", "pillar", "boulder"]
		if _den.builder.picked:
			shown.append_array(["turn", "remove"])
		return shown
	return ["feed", "groom", "train", "cup", "run", "new", "build"]


func _process(delta: float) -> void:
	_toast_left = maxf(0.0, _toast_left - delta)
	for key: String in _shown:
		_shown[key] = lerpf(_shown[key], _den.care.needs[key], minf(1.0, delta * 6.0))
	queue_redraw()


# --- layout ------------------------------------------------------------------

## Unsafe strips at the top (camera) and bottom (home bar), in menu units.
func insets() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2(8, 6)
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var ratio := get_viewport_rect().size.y / maxf(1.0, window.y)
	return Vector2(maxf(8.0, safe.position.y * ratio), maxf(6.0, (window.y - safe.end.y) * ratio)).ceil()


## The controls keep their 300 unit layout and stay centred on wider screens.
func _left() -> float:
	return floorf((get_viewport_rect().size.x - 300.0) / 2.0)


func _view() -> Vector2:
	return get_viewport_rect().size


func rect_of(id: String) -> Rect2:
	if id == "den":
		return den_rect()
	for i in BUTTONS.size():
		if BUTTONS[i][0] == id:
			return button_rect(i)
		if BUILD_BUTTONS[i][0] == id:
			return button_rect(i)
	match id:
		"turn", "remove":
			return pick_rect(0 if id == "turn" else 1)
		"done":
			return side_rect(0)
		"run":
			return side_rect(1 if _den.builder.active else 0)
		"new":
			return side_rect(1)
	return side_rect(2)


func side_rect(i: int) -> Rect2:
	return Rect2(_left() + 236, insets().x + 32 + i * 52, 54, 46)


func pick_rect(i: int) -> Rect2:
	return Rect2(_left() + 81 + i * 72, button_rect(0).position.y - 58, 66, 48)


func den_rect() -> Rect2:
	return Rect2(_view().x - 64, insets().x + 4, 54, 46)


func jump_center() -> Vector2:
	return Vector2(_view().x - 48, _view().y - insets().y - 62)


func button_rect(i: int) -> Rect2:
	return Rect2(_left() + 12 + i * 70, get_viewport_rect().size.y - insets().y - 54, 66, 48)


# --- drawing -------------------------------------------------------------------

func _draw() -> void:
	if _den == null:
		return
	for particle: Dictionary in _den.particles:
		_draw_particle(particle)
	var left := _left()
	var top := insets().x + 2
	if _den.riding:
		_draw_ride()
		_draw_toast(top)
		return
	if _den.builder.active:
		_draw_build(top)
		_draw_toast(top)
		return
	if _den.care.needs.food < 0.25 and _den.berries.is_empty() and _den.state == 0:
		var at: Vector2 = _den.screen_point(_den.hero.global_position + Vector3(0.9, 3.0, 0))
		_panel(Rect2(at, Vector2(30, 30)), 15)
		_icon("food", at + Vector2(15, 15), 19)
	# name, level and experience
	_panel(Rect2(left + 10, top, 122, 36), 11)
	_text(Vector2(left + 20, top + 5), _den.genes.name, 14)
	_text(Vector2(left + 122, top + 7), words.lv % _den.care.level, 11, Color("ffd45e"), 1.0)
	_bar(Rect2(left + 20, top + 24, 102, 6), _den.care.xp, Color("35c4f0"))
	var coins := str(_den.care.coins)
	var width := _width(coins, 13) + 34
	_panel(Rect2(left + 290 - width, top, width, 24), 12)
	_icon("coin", Vector2(left + 290 - width + 13, top + 12), 18)
	_text(Vector2(left + 280, top + 4), coins, 13, CREAM, 1.0)
	var row := button_rect(0).position.y - 29
	for i in NEEDS.size():
		var x := left + 12 + i * 95
		_panel(Rect2(x, row, 86, 21), 10.5)
		_icon(NEEDS[i][0], Vector2(x + 12, row + 10.5), 16)
		_bar(Rect2(x + 23, row + 7, 54, 7), _shown[NEEDS[i][0]], Color(NEEDS[i][1]))
	for button: Array in BUTTONS + SIDE_BUTTONS:
		_button(button[0], Color(button[2]))
	if _den.brush_pos.x > -900:
		_icon("groom", _den.brush_pos + Vector2(4, -8), 38)
	_draw_toast(top)


func _draw_toast(top: float) -> void:
	if _toast_left <= 0.0:
		return
	var shown := minf(1.0, _toast_left * 5.0)
	var w := _width(_toast, 14) + 30
	var rect := Rect2((_view().x - w) / 2.0, top + 48 - (1.0 - shown) * 6.0, w, 28)
	_panel(rect, 14, shown)
	_text(rect.position + Vector2(w / 2.0, 5), _toast, 14, Color(CREAM, shown), 0.5)


func _draw_build(top: float) -> void:
	_panel(Rect2(_left() + 10, top, _width(words.build, 14) + 46, 28), 14)
	_icon("build", Vector2(_left() + 26, top + 14), 19)
	_text(Vector2(_left() + 40, top + 5), words.build, 14)
	for button: Array in BUILD_SIDE + BUILD_BUTTONS + (PICK_BUTTONS if _den.builder.picked else []):
		_button(button[0], Color(button[1]))


func _draw_ride() -> void:
	_button("den", Color("ee5a3c"))
	var home := _stick_home if _stick_by >= 0 else Vector2(62, _view().y - insets().y - 70)
	var knob := home + stick * STICK_REACH if _stick_by >= 0 else home
	var seen := 1.0 if _stick_by >= 0 else 0.7
	_disc(home, STICK_REACH + 9.0, Color(GOLD[0], 0.75 * seen), Color(GOLD[1], 0.75 * seen))
	_disc(home, STICK_REACH + 7.0, Color(0.22, 0.17, 0.45, 0.62 * seen), Color(0.08, 0.05, 0.20, 0.62 * seen), 1.0)
	_disc(knob + Vector2(0, 2), 17, Color(INK, 0.45 * seen), Color(INK, 0.45 * seen), 4.0)
	_disc(knob, 16, Color(GOLD[0], seen), Color(GOLD[1], seen))
	_disc(knob, 14.5, Color(1.0, 0.99, 0.94, seen), Color(0.86, 0.78, 0.66, seen))
	var down := _jump_by >= 0
	var at := jump_center() + Vector2(0, 1.5 if down else 0.0)
	var green := Color("4fae48")
	_disc(jump_center() + Vector2(0, 4), 31, Color(INK, 0.5), Color(INK, 0.5), 6.0)
	_disc(at, 31, GOLD[0], GOLD[1])
	_disc(at, 29, INK, INK)
	_disc(at, 28, _vivid(green, 0.98 if down else 1.15), _vivid(green, 0.62))
	_disc(at - Vector2(0, 9), 17, Color(1, 1, 1, 0.10 if down else 0.30), Color(1, 1, 1, 0.0), 6.0)
	_icon("jump", at - Vector2(0, 7), 26)
	_text(at + Vector2(0, 7), words.jump, 13, Color.WHITE, 0.5)


func _draw_particle(particle: Dictionary) -> void:
	if particle.age <= 0.0:
		return
	var at: Vector2 = particle.at
	var part: float = particle.age / particle.life
	match particle.kind:
		"heart":
			_icon("love", at, 17.0 * minf(1.0, part * 6.0), minf(1.0, (1.0 - part) * 4.0))
		"crumb":
			_disc(at, 1.8, particle.color, particle.color.darkened(0.3))
		"spark":
			var reach := 1.0 + sin(part * PI) * 6.0
			var clear := Color(particle.color, 0.0)
			_disc(at, reach * 0.9, Color(particle.color, 0.30), Color(particle.color, 0.30), reach)
			for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
				var side := way.orthogonal() * reach * 0.18
				draw_polygon([at - way * reach, at + side, at + way * reach, at - side], [clear, particle.color, clear, particle.color])


func _button(id: String, base: Color) -> void:
	var rect := rect_of(id)
	var chosen: bool = _den.builder.active and _den.builder.chosen == id
	if chosen:
		base = Color("f0a02c")
	var down: bool = _held == id or (id == "groom" and _den.brushing)
	_round(Rect2(rect.position + Vector2(0, 3), rect.size), 12, Color(INK, 0.5), Color(INK, 0.5), 5.0)
	if down:
		rect.position.y += 1.5
	_round(rect, 12, GOLD[0], GOLD[1])
	_round(rect.grow(-1.6), 10.6, INK, INK)
	_round(rect.grow(-2.4), 9.8, _vivid(base, 0.98 if down else 1.12), _vivid(base, 0.55 if down else 0.68))
	_round(Rect2(rect.position + Vector2(5, 4), Vector2(rect.size.x - 10, rect.size.y * 0.40)), 7, Color(1, 1, 1, 0.10 if down else 0.36), Color(1, 1, 1, 0.0), 1.5)
	var middle := rect.position.x + rect.size.x / 2.0
	_icon(id, Vector2(middle, rect.position.y + 18), 31 if Builder.PIECES.has(id) else 25)
	_text(Vector2(middle, rect.end.y - 18), words[id], 12, Color.WHITE, 0.5)


## A brighter or darker version that keeps its full colour.
static func _vivid(color: Color, light: float) -> Color:
	return Color.from_hsv(color.h, minf(1.0, color.s * 1.12), minf(1.0, color.v * light), color.a)


func _icon(id: String, center: Vector2, size: float, seen := 1.0) -> void:
	draw_texture_rect(_icons[id], Rect2(center - Vector2.ONE * size / 2.0, Vector2.ONE * size), false, Color(1, 1, 1, seen))


## A dark glass plate with a golden rim.
func _panel(rect: Rect2, radius: float, seen := 1.0) -> void:
	_round(Rect2(rect.position + Vector2(0, 2.5), rect.size), radius, Color(INK, 0.42 * seen), Color(INK, 0.42 * seen), 5.0)
	_round(rect, radius, Color(GOLD[0], seen), Color(GOLD[1], seen))
	_round(rect.grow(-1.4), radius - 1.4, Color(PANEL[1], seen), Color(PANEL[1], seen))
	_round(rect.grow(-1.4), radius - 1.4, Color(PANEL[0], PANEL[0].a * seen), Color(PANEL[1], PANEL[1].a * seen))


func _bar(rect: Rect2, value: float, color: Color) -> void:
	var radius := rect.size.y / 2.0
	_round(rect.grow(1.0), radius + 1.0, Color(0.03, 0.02, 0.10, 0.95), Color(0.20, 0.16, 0.38, 0.95))
	var filled := rect.size.x * clampf(value, 0.0, 1.0)
	if filled < 1.0:
		return
	var full := Rect2(rect.position, Vector2(maxf(filled, rect.size.y), rect.size.y))
	_round(full, radius, _vivid(color, 1.1), _vivid(color, 0.8))
	_round(Rect2(full.position + Vector2(1.5, 0.9), Vector2(full.size.x - 3.0, rect.size.y * 0.32)), radius * 0.32, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.25))


func _disc(at: Vector2, radius: float, top: Color, bottom: Color, soft := 0.35) -> void:
	_round(Rect2(at - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), radius, top, bottom, soft)


## A rounded box that runs from one colour at the top to another at the bottom. Its edge fades out over `soft`.
func _round(rect: Rect2, radius: float, top: Color, bottom: Color, soft := 0.35) -> void:
	radius = minf(radius, minf(rect.size.x, rect.size.y) / 2.0)
	var points := PackedVector2Array([rect.get_center()])
	var colors := PackedColorArray([top.lerp(bottom, 0.5)])
	var indices := PackedInt32Array()
	var steps := clampi(ceili(radius * 0.8), 3, 12)
	var corners := [rect.position + Vector2(radius, radius), Vector2(rect.end.x - radius, rect.position.y + radius), rect.end - Vector2(radius, radius), Vector2(rect.position.x + radius, rect.end.y - radius)]
	var inner := maxf(0.0, radius - soft / 2.0)
	var count := 4 * (steps + 1)
	for corner in 4:
		for step in steps + 1:
			var way := Vector2.from_angle(PI + (corner + float(step) / steps) * PI / 2.0)
			var at: Vector2 = corners[corner] + way * inner
			var color := top.lerp(bottom, clampf((at.y - rect.position.y) / rect.size.y, 0.0, 1.0))
			points.append(at)
			colors.append(color)
			points.append(corners[corner] + way * (radius + soft / 2.0))
			colors.append(Color(color, 0.0))
	for i in count:
		var a := 1 + i * 2
		var b := 1 + (i + 1) % count * 2
		indices.append_array([0, a, b, a, a + 1, b, b, a + 1, b + 1])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, colors)


func _width(text: String, size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Text with a dark outline. align: 0 left, 0.5 centre, 1 right.
func _text(at: Vector2, text: String, size: int, color := CREAM, align := 0.0) -> void:
	var base := at + Vector2(-_width(text, size) * align, _font.get_ascent(size))
	draw_string_outline(_font, base + Vector2(0, 0.7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 3, Color(INK, color.a))
	draw_string(_font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
