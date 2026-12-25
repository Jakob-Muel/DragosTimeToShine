extends PixelUi
## The generator screen: one dragon on a stage with a selector for every gene, or a group of six to pick from.

const BG_SIZE := Vector2(400, 800)
## Where the dragon stands in stage.png.
const STAGE := Vector2(200, 452)
## The smallest view that still fits the controls; screens get the largest zoom that shows at least this much.
const MIN_VIEW := Vector2i(294, 555)
const GENES: Array[String] = ["body", "horns", "wings", "tail", "crest", "ears", "pattern", "mark", "skin_color", "wing_color", "horn_color", "eye_color"]
const ROW := 30.0
const SAVE_PATH := "user://generator.json"
const MAX_HISTORY := 50

var current: DragonGenes
var history: Array[DragonGenes] = []
var group: Array[DragonGenes] = []
var showing_group := false
var save_path := SAVE_PATH
var rng := RandomNumberGenerator.new()

var _held := ""
var _sparks: Array[Dictionary] = []
var _sounds := {}
var _hero := DragonSprite.new()
var _members: Array[DragonSprite] = []
var _stage: Texture2D = preload("res://assets/stage.png")


func _ready() -> void:
	rng.randomize()
	add_child(_hero)
	for i in 6:
		var member := DragonSprite.new()
		member.visible = false
		add_child(member)
		_members.append(member)
	for id: String in ["tap", "drop", "shine", "happy"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/%s.wav" % id)
		add_child(player)
		_sounds[id] = player
	get_window().size_changed.connect(_fit)
	_fit()
	current = _load_saved()
	if current == null:
		current = DragonGenes.random(rng)
	_hero.show_dragon(current, false)


## Every game pixel covers a whole number of screen pixels, and the game fills the screen without borders.
func _fit() -> void:
	var window := get_window()
	var zoom := maxi(1, mini(window.size.x / MIN_VIEW.x, window.size.y / MIN_VIEW.y))
	window.content_scale_size = window.size / zoom
	_place()


func _view() -> Vector2:
	return Vector2(get_window().content_scale_size)


## The controls keep their 300 pixel layout and stay centred on wider screens.
func _left() -> float:
	return floorf((_view().x - 300.0) / 2.0)


func _place() -> void:
	_hero.position = Vector2(floorf(_view().x / 2.0) + 4, _ground())
	for i in _members.size():
		_members[i].position = _member_ground(i) + Vector2(5, 0)


# --- layout --------------------------------------------------------------------

func button_rect(id: String) -> Rect2:
	var y := _view().y - insets().y - 38
	match id:
		"undo", "close": return Rect2(_left() + 10, y, 66, 30)
		"new": return Rect2(_left() + 82, y, 136, 30)
		"group": return Rect2(_left() + 224, y, 66, 30)
		"more": return Rect2(_left() + 82, y, 208, 30)
	return Rect2()


func selector_rect(i: int) -> Rect2:
	var top := button_rect("new").position.y - 8 - ROW * 6
	return Rect2(_left() + 10 + (i % 2) * 142, top + floorf(i / 2.0) * ROW, 138, ROW - 5)


## The height of the ground under the dragon: in the space above the selectors, and not too low on tall screens.
func _ground() -> float:
	var free := selector_rect(0).position.y
	return floorf(free - 28.0 - maxf(0.0, (free - 300.0) * 0.25))


func member_rect(i: int) -> Rect2:
	var top := insets().x + 32
	var height := floorf((button_rect("more").position.y - top - 4) / 3.0)
	return Rect2(_left() + 8 + (i % 2) * 144, top + floorf(i / 2.0) * height, 140, height)


func _member_ground(i: int) -> Vector2:
	var rect := member_rect(i)
	return Vector2(rect.position.x + (81 if i % 2 == 0 else 75), rect.end.y - 30).floor()


# --- input ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if event.pressed:
		_held = _control_at(event.position)
	else:
		var id := _held
		_held = ""
		if id != "" and _control_at(event.position) == id:
			_press(id)


## The control under a point: a button, "<gene" or ">gene", "hero" or "member3".
func _control_at(point: Vector2) -> String:
	for id: String in ["close", "more"] if showing_group else ["undo", "new", "group"]:
		if button_rect(id).grow(3).has_point(point):
			return id
	if showing_group:
		for i in 6:
			if member_rect(i).has_point(point):
				return "member%d" % i
		return ""
	for i in GENES.size():
		var rect := selector_rect(i).grow(2)
		if rect.has_point(point):
			return ("<" if point.x < rect.get_center().x else ">") + GENES[i]
	if Rect2(_hero.position - Vector2(70, 130), Vector2(140, 145)).has_point(point):
		return "hero"
	return ""


func _press(id: String) -> void:
	match id:
		"new":
			_remember()
			_show(DragonGenes.random(rng))
			_play("drop")
			_sparkle()
		"undo":
			if not history.is_empty():
				_show(history.pop_back())
				_play("tap")
		"group":
			_play("tap")
			if group.is_empty():
				_new_group()
			_set_group_visible(true)
		"more":
			_play("drop")
			_new_group()
		"close":
			_play("tap")
			_set_group_visible(false)
		"hero":
			_play("happy")
			_hero.cheer()
		_:
			if id.begins_with("member"):
				_remember()
				_set_group_visible(false)
				_show(group[int(id.trim_prefix("member"))].copy())
				_play("happy")
				_hero.cheer()
			else:
				_remember()
				var changed := current.copy()
				changed.step(id.substr(1), -1 if id[0] == "<" else 1)
				_show(changed)
				_play("tap")


func _remember() -> void:
	history.append(current)
	if history.size() > MAX_HISTORY:
		history.pop_front()


func _show(dragon: DragonGenes) -> void:
	current = dragon
	_hero.show_dragon(dragon)
	_save()


func _new_group() -> void:
	group.clear()
	for member in _members:
		group.append(DragonGenes.random(rng))
		member.show_dragon(group[-1])


func _set_group_visible(on: bool) -> void:
	showing_group = on
	_hero.visible = not on
	_sparks.clear()
	for member in _members:
		member.visible = on


func _play(id: String) -> void:
	_sounds[id].play()


func _sparkle() -> void:
	for i in 14:
		_sparks.append({"at": _hero.position + Vector2(randf_range(-75, 75), randf_range(-130, 0)), "age": -randf() * 0.25, "life": 0.5})


# --- saving --------------------------------------------------------------------

func _save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the dragon.")
		return
	file.store_string(JSON.stringify({"version": 1, "dragon": current.to_data()}))


func _load_saved() -> DragonGenes:
	if not FileAccess.file_exists(save_path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	return DragonGenes.from_data(data.get("dragon")) if data is Dictionary else null


# --- drawing -------------------------------------------------------------------

func _process(delta: float) -> void:
	for spark in _sparks:
		spark.age += delta
	_sparks = _sparks.filter(func(s: Dictionary) -> bool: return s.age < s.life)
	queue_redraw()


func _draw() -> void:
	var middle := floorf(_view().x / 2.0)
	var top := insets().x + 2
	if showing_group:
		_draw_group(middle, top)
		return
	# The stage picture follows the dragon; the strips above and below it continue its sky and meadow.
	var at := Vector2(middle, _ground() + 2) - STAGE
	draw_rect(Rect2(Vector2.ZERO, _view()), Color("3f8cf0"))
	draw_rect(Rect2(0, at.y + BG_SIZE.y - 20, _view().x, _view().y), Color("6fcf5a"))
	for x in range(-ceili(maxf(0.0, at.x) / BG_SIZE.x), ceili((_view().x - at.x) / BG_SIZE.x)):
		if x == 0:
			draw_texture(_stage, at)
		else:  # wide screens: repeat the landscape without a second stage
			var from := 0.0 if x > 0 else 300.0
			for k in 4:
				draw_texture_rect_region(_stage, Rect2(at + Vector2(x * BG_SIZE.x + k * 100, 0), Vector2(100, BG_SIZE.y)), Rect2(from, 0, 100, BG_SIZE.y))
	_shadow(_hero.position, 50)
	var width := text_width(current.name) + 20
	draw_box(Rect2(middle - floorf(width / 2.0), top, width, 22))
	draw_text(Vector2(middle + 1, top + 7), current.name, TEXT, PAPER_LOW, 0.5)
	for i in GENES.size():
		_draw_selector(i)
	draw_button(button_rect("undo"), Words.ui("undo"), Color("8a83a6") if history.is_empty() else Color("2f9be0"), _held == "undo")
	draw_button(button_rect("new"), Words.ui("new"), Color("ee5a3c"), _held == "new")
	draw_button(button_rect("group"), Words.ui("group"), Color("4fae48"), _held == "group")
	for spark in _sparks:
		if spark.age > 0.0:
			var reach := 1.0 + floorf(sin(spark.age / spark.life * PI) * 4.0)
			var p: Vector2 = spark.at.floor()
			draw_rect(Rect2(p - Vector2(reach, 0), Vector2(reach * 2 + 1, 1)), Color("fff6b0"))
			draw_rect(Rect2(p - Vector2(0, reach), Vector2(1, reach * 2 + 1)), Color("fff6b0"))


func _draw_selector(i: int) -> void:
	var gene := GENES[i]
	var rect := selector_rect(i)
	var p := rect.position
	draw_box(rect)
	var idle: bool = gene == "mark" and current.genes.pattern == 0
	draw_text(p + Vector2(rect.size.x / 2.0, 4), Words.gene(gene), Color("1f8a80"), PAPER, 0.5)
	var value := "-" if idle else Words.choice(gene, current.choice(gene))
	var swatch: Array[Color] = []
	match gene:
		"skin_color": swatch = [Color(DragonGenes.SKIN_COLORS[current.choice(gene)][0]), Color(DragonGenes.SKIN_COLORS[current.choice(gene)][2])]
		"wing_color": swatch = [Color(DragonGenes.WING_COLORS[current.choice(gene)][0]), Color(DragonGenes.WING_COLORS[current.choice(gene)][1])]
		"horn_color": swatch = [Color(DragonGenes.HORN_COLORS[current.choice(gene)][1]), Color(DragonGenes.HORN_COLORS[current.choice(gene)][0])]
		"eye_color": swatch = [Color(DragonGenes.EYE_COLORS[current.choice(gene)][1]), Color(DragonGenes.EYE_COLORS[current.choice(gene)][0])]
	var middle := rect.size.x / 2.0 + (8.0 if not swatch.is_empty() else 0.0)
	draw_text(p + Vector2(middle, 14), value, TEXT, PAPER_LOW, 0.5)
	if not swatch.is_empty():
		var s := (p + Vector2(middle - text_width(value) / 2.0 - 17, 13)).floor()
		draw_rect(Rect2(s, Vector2(13, 8)), INK)
		draw_rect(Rect2(s + Vector2(1, 1), Vector2(6, 6)), swatch[0])
		draw_rect(Rect2(s + Vector2(7, 1), Vector2(5, 6)), swatch[1])
	draw_arrow(p + Vector2(7, 12), -1, Color("ee5a3c") if _held == "<" + gene else TEXT)
	draw_arrow(p + Vector2(rect.size.x - 12, 12), 1, Color("ee5a3c") if _held == ">" + gene else TEXT)


func _draw_group(middle: float, top: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, _view()), Color("7fc4f0"))
	for y in ceili(_view().y / 9.0):
		for x in range(y % 2, ceili(_view().x / 9.0), 2):
			draw_rect(Rect2(x * 9, y * 9, 9, 9), Color("74baea"))
	for i in 6:
		var ground := _member_ground(i)
		_disc(ground + Vector2(0, 5), 58, Color("3f8a4a"))
		_disc(ground, 58, Color("8fdc6a"))
		_disc(ground, 50, Color("74cc58"))
		_shadow(ground + Vector2(5, 0), 42)
	if _view().y < 620.0:  # no room above the wings
		_group_buttons()
		return
	var title := Words.ui("pick")
	var width := text_width(title) + 20
	draw_box(Rect2(middle - floorf(width / 2.0), top, width, 22))
	draw_text(Vector2(middle + 1, top + 7), title, TEXT, PAPER_LOW, 0.5)
	_group_buttons()


func _group_buttons() -> void:
	draw_button(button_rect("close"), Words.ui("close"), Color("2f9be0"), _held == "close")
	draw_button(button_rect("more"), Words.ui("more"), Color("ee5a3c"), _held == "more")


func _shadow(at: Vector2, radius: int) -> void:
	_disc(at, radius, Color(0.10, 0.07, 0.30, 0.34))


## A flat ellipse made of whole pixel rows.
func _disc(at: Vector2, radius: int, color: Color) -> void:
	var height := int(radius * 0.28)
	for y in range(-height, height + 1):
		var half := floorf(sqrt(1.0 - pow(y / (height + 0.5), 2.0)) * radius)
		draw_rect(Rect2(at + Vector2(-half, y), Vector2(half * 2, 1)), color)
