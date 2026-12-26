class_name ArcadeHud
extends "res://scripts/hud.gd"
## Everything drawn over the mini games, with the same plates, buttons and font as in the den.

const TEXT := {
	"en": {"title": "Training", "flap": "Flap Flight", "sky": "Fire Flight", "meadow": "Wild Meadow", "best": "Best %d", "back": "Den", "again": "Again", "games": "Games", "play": "Go on", "paused": "Break",
		"flap_hint": "Tap to flap!", "sky_hint": "Drag to fly!", "meadow_hint": "Drag to run!", "wave": "Wave %s", "boss": "Watch out!", "hotter": "Hotter fire!",
		"lost": "Well done!", "won": "You did it!", "record": "New record!", "choose": "Level up!",
		"flame": "Fireballs", "orbs": "Fire ring", "gust": "Wing gust", "bolt": "Lightning", "swift": "Fast paws", "magnet": "Magnet", "strong": "Hot fire", "heart": "Heart",
		"flame_say": "One more fireball", "orbs_say": "Flames circle around you", "gust_say": "Blows everyone away", "bolt_say": "Strikes from the sky", "swift_say": "Run faster", "magnet_say": "Gems fly to you", "strong_say": "Everything hits harder", "heart_say": "Two hearts back", "new": "New!"},
	"de": {"title": "Training", "flap": "Flatterflug", "sky": "Feuerflug", "meadow": "Wilde Wiese", "best": "Rekord %d", "back": "Höhle", "again": "Nochmal", "games": "Spiele", "play": "Weiter", "paused": "Pause",
		"flap_hint": "Tippe zum Flattern!", "sky_hint": "Ziehe zum Fliegen!", "meadow_hint": "Ziehe zum Rennen!", "wave": "Welle %s", "boss": "Pass auf!", "hotter": "Mehr Feuer!",
		"lost": "Gut gemacht!", "won": "Geschafft!", "record": "Neuer Rekord!", "choose": "Neue Kraft!",
		"flame": "Feuerball", "orbs": "Feuerring", "gust": "Windstoß", "bolt": "Blitz", "swift": "Flinke Füße", "magnet": "Magnet", "strong": "Heißes Feuer", "heart": "Herz",
		"flame_say": "Ein Feuerball mehr", "orbs_say": "Flammen kreisen um dich", "gust_say": "Pustet alle weg", "bolt_say": "Schlägt vom Himmel ein", "swift_say": "Schneller rennen", "magnet_say": "Edelsteine fliegen zu dir", "strong_say": "Alles trifft stärker", "heart_say": "Zwei Herzen zurück", "new": "Neu!"},
}
const COLORS := {"flap": "2f9be0", "sky": "ee5a3c", "meadow": "4fae48", "back": "ee5a3c", "again": "4fae48", "games": "2f9be0", "play": "4fae48", "pause": "5a4a9a",
	"flame": "ee5a3c", "orbs": "f0a02c", "gust": "2f9be0", "bolt": "c98a2e", "swift": "2fa79a", "magnet": "c8304a", "strong": "d8542c", "heart": "d8488c"}

var stick_home := Vector2.ZERO
var _arcade: Arcade
var _pictures := {}


func start(arcade: Arcade, den: Node3D) -> void:
	_arcade = arcade
	_den = den
	words = TEXT.de if OS.get_locale_language() == "de" else TEXT.en
	for id: String in {"back": 0, "again": 0, "games": 0, "play": 0, "pause": 0, "flame": 0, "orbs": 0, "gust": 0, "bolt": 0, "swift": 0, "magnet": 0, "strong": 0, "heart": 0, "coin": 0, "cup": 0}:
		_icons[id] = load("res://assets/ui_%s.svg" % {"back": "den", "again": "turn", "games": "wing", "swift": "run", "strong": "spark"}.get(id, id))
	for id: String in Arcade.GAMES:
		_pictures[id] = load("res://assets/games/%s.png" % id)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func toast(key: String, value := "") -> void:
	toast_text(words[key] % value if "%s" in words[key] else words[key])


func _process(delta: float) -> void:
	if _arcade.state in [Arcade.State.PLAY, Arcade.State.RESULT]:
		_toast_left = maxf(0.0, _toast_left - delta)
	visible = _arcade.is_open()
	if visible:
		queue_redraw()


# --- touches -------------------------------------------------------------------

func _buttons() -> Array[String]:
	var ids: Array[String] = []
	match _arcade.state:
		Arcade.State.MENU: ids = ["flap", "sky", "meadow", "back"]
		Arcade.State.PLAY: ids = ["pause"]
		Arcade.State.PAUSE: ids = ["play", "games"]
		Arcade.State.RESULT: ids = ["again", "games"]
		Arcade.State.CHOOSE:
			for i in _arcade.powers.size():
				ids.append("power%d" % i)
	return ids


func press(finger: int, point: Vector2) -> bool:
	if _held_by >= 0 or not _arcade.ready_for_taps():
		return true
	for id in _buttons():
		if rect_of(id).grow(3).has_point(point):
			_held = id
			_held_by = finger
			return true
	return false


## The stick for running. It appears where the thumb lands and follows a thumb that wanders off.
func steer(point: Vector2) -> Vector2:
	var off := point - stick_home
	if off.length() > STICK_REACH:
		stick_home = point - off.limit_length(STICK_REACH)
		off = point - stick_home
	stick = off.normalized() * clampf((off.length() / STICK_REACH - 0.12) / 0.6, 0.0, 1.0)
	return stick


func rect_of(id: String) -> Rect2:
	var middle := _view() / 2.0
	match id:
		"flap": return _card(0)
		"sky": return _card(1)
		"meadow": return _card(2)
		"back": return Rect2(middle.x - 60, _card(2).end.y + 14, 120, 44)
		"pause": return Rect2(_view().x - 50, insets().x + 2, 40, 38)
		"play", "again": return Rect2(middle.x - 112, _panel_rect().end.y - 60, 108, 46)
		"games": return Rect2(middle.x + 4, _panel_rect().end.y - 60, 108, 46)
		"power0", "power1", "power2": return Rect2(middle.x - 128, middle.y - 92 + int(id.right(1)) * 74, 256, 66)
	return Rect2()


func _card(i: int) -> Rect2:
	var room := _view().y - insets().x - insets().y - 122.0
	var high := clampf(room / 3.0 - 10.0, 74.0, 142.0)
	var top := insets().x + 52.0 + maxf(0.0, (room - 3.0 * (high + 10.0)) / 2.0)
	return Rect2(_view().x / 2.0 - 138, top + i * (high + 10.0), 276, high)


func _panel_rect() -> Rect2:
	var size := Vector2(256, 218 if _arcade.state == Arcade.State.RESULT else 128)
	return Rect2((_view() - size) / 2.0 - Vector2(0, 20), size)


# --- drawing -------------------------------------------------------------------

func _draw() -> void:
	if _arcade == null or not _arcade.is_open():
		return
	var top := insets().x + 2
	if _arcade.state == Arcade.State.MENU:
		_dim(0.55)
		_text(Vector2(_view().x / 2.0, _card(0).position.y - 36), words.title, 24, Color("ffe08a"), 0.5)
		for id: String in Arcade.GAMES:
			_draw_card(id)
		_big_button("back")
		return
	_draw_play(top)
	match _arcade.state:
		Arcade.State.PLAY: _draw_toast(top)
		Arcade.State.CHOOSE: _draw_choice()
		Arcade.State.PAUSE:
			_dim(0.5)
			var box := _panel_rect()
			_panel(box, 18)
			_text(Vector2(box.get_center().x, box.position.y + 18), words.paused, 24, Color("ffe08a"), 0.5)
			_big_button("play")
			_big_button("games")
		Arcade.State.RESULT: _draw_result()


func _dim(amount: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, _view()), Color(0.06, 0.03, 0.15, amount))


func _draw_card(id: String) -> void:
	var rect := rect_of(id)
	if _held == id:
		rect = rect.grow(-2)
	_round(Rect2(rect.position + Vector2(0, 3), rect.size), 16, Color(INK, 0.5), Color(INK, 0.5), 6.0)
	_round(rect, 16, GOLD[0], GOLD[1])
	_picture(rect.grow(-2), 14, _pictures[id])
	# the name on a dark strip that fades upwards
	var strip := Rect2(rect.position.x + 2, rect.end.y - 42, rect.size.x - 4, 40)
	_round(strip, 14, Color(INK, 0.0), Color(INK, 0.92))
	_text(Vector2(rect.position.x + 14, rect.end.y - 30), words[id], 19)
	if _arcade.best[id] > 0:
		var best: String = words.best % _arcade.best[id]
		_icon("cup", Vector2(rect.end.x - 24 - _width(best, 13), rect.end.y - 18), 17)
		_text(Vector2(rect.end.x - 12, rect.end.y - 26), best, 13, Color("ffd45e"), 1.0)


## A picture with round corners, cut to fit.
func _picture(rect: Rect2, radius: float, texture: Texture2D) -> void:
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var size := texture.get_size()
	var part := rect.size / maxf(rect.size.x / size.x, rect.size.y / size.y) / size
	for corner in 4:
		var middle := Vector2(rect.position.x + radius if corner in [0, 3] else rect.end.x - radius, rect.position.y + radius if corner < 2 else rect.end.y - radius)
		for step in 9:
			var at := middle + Vector2.from_angle(PI + (corner + step / 8.0) * PI / 2.0) * radius
			points.append(at)
			uvs.append((at - rect.position) / rect.size * part + (Vector2.ONE - part) / 2.0)
	draw_colored_polygon(points, Color.WHITE, uvs, texture)


func _draw_play(top: float) -> void:
	var game := _arcade.game
	if game == null:
		return
	if game is MeadowGame and _arcade.state == Arcade.State.PLAY and _arcade.steering():
		_disc(stick_home, STICK_REACH + 9.0, Color(GOLD[0], 0.6), Color(GOLD[1], 0.6))
		_disc(stick_home, STICK_REACH + 7.0, Color(0.22, 0.17, 0.45, 0.45), Color(0.08, 0.05, 0.20, 0.45), 1.0)
		_disc(stick_home + stick * STICK_REACH, 16, GOLD[0], GOLD[1])
		_disc(stick_home + stick * STICK_REACH, 14.5, Color("fffdf0"), Color("dbc7a8"))
	# hearts
	_panel(Rect2(10, top, 13 + game.most_hearts * 17, 25), 12.5)
	for i in game.most_hearts:
		_icon("heart", Vector2(25 + i * 17, top + 12.5), 16, 1.0 if i < game.hearts else 0.22)
	# score or time left
	var middle := _view().x / 2.0
	if game is MeadowGame:
		var left := ceili(game.time_left())
		_text(Vector2(middle, top), "%d:%02d" % [left / 60, left % 60], 24, CREAM, 0.5)
		var bar := Rect2(12, top + 46, _view().x - 24, 8)
		_bar(bar, float(game.gems) / game.gems_needed(), Color("35c4f0"))
		_text(Vector2(middle, top + 27), words_level(game.level), 11, Color("9fe8ff"), 0.5)
	else:
		_text(Vector2(middle, top - 2), str(game.score), 30, CREAM, 0.5)
	var row := top + (60.0 if game is MeadowGame else 31.0)
	_icon("coin", Vector2(21, row + 9), 17)
	_text(Vector2(33, row), str(game.coins), 14, Color("ffd45e"))
	var boss := {}
	if game is SkyGame:
		boss = game.boss()
	elif game is MeadowGame:
		for foe: Dictionary in game.foes:
			if foe.kind == "boss":
				boss = foe
	if not boss.is_empty():
		_bar(Rect2(middle - 70, top + (66 if game is MeadowGame else 40), 140, 9), boss.hp / boss.full, Color("f0483c"))
	if _arcade.state == Arcade.State.PLAY:
		var rect := rect_of("pause")
		_plate(rect, Color(COLORS.pause), _held == "pause")
		_icon("pause", rect.get_center(), 19)


func words_level(level: int) -> String:
	return "Level %d" % level


func _draw_choice() -> void:
	_dim(0.5)
	var ready := minf(1.0, _arcade._since * 5.0)
	_text(Vector2(_view().x / 2.0, rect_of("power0").position.y - 42), words.choose, 26, Color("ffe08a", ready), 0.5)
	for i in _arcade.powers.size():
		var id: String = _arcade.powers[i]
		var rect := rect_of("power%d" % i)
		rect.position.y += (1.0 - minf(1.0, maxf(0.0, _arcade._since * 5.0 - i * 0.4))) * 24.0
		_plate(rect, Color(COLORS[id]), _held == "power%d" % i, 15)
		_disc(rect.position + Vector2(34, 33), 23, Color(INK, 0.35), Color(INK, 0.35))
		_icon(id, rect.position + Vector2(34, 33), 34)
		_text(rect.position + Vector2(66, 10), words[id], 18, Color.WHITE)
		_text(rect.position + Vector2(66, 34), words[id + "_say"], 12)
		if id == "heart":
			continue
		var level: int = _arcade.game.levels[id]
		if level == 0:
			_text(Vector2(rect.end.x - 10, rect.position.y + 11), words.new, 12, Color("ffe08a"), 1.0)
		else:
			for dot in MeadowGame.MOST_LEVEL:
				_disc(Vector2(rect.end.x - 50 + dot * 9, rect.position.y + 19), 3.4, INK, INK)
				if dot <= level:
					_disc(Vector2(rect.end.x - 50 + dot * 9, rect.position.y + 19), 2.4, Color("fff3a0") if dot < level else Color.WHITE, Color("ffc933") if dot < level else Color.WHITE)


func _draw_result() -> void:
	var game := _arcade.game
	_dim(0.5 * minf(1.0, _arcade._since * 3.0))
	var box := _panel_rect()
	var middle := box.get_center().x
	_panel(box, 18)
	var record: bool = _arcade.record
	_text(Vector2(middle, box.position.y + 16), words.won if _arcade.won else (words.record if record else words.lost), 26, Color("ffe08a"), 0.5)
	_text(Vector2(middle, box.position.y + 50), str(roundi(game.score * minf(1.0, _arcade._since * 1.6))), 46, Color.WHITE, 0.5)
	var best: String = words.best % _arcade.best[_arcade.playing]
	var coins := "+%d" % _arcade.earned
	var width := _width(best, 15) + _width(coins, 17) + 66
	var x := middle - width / 2.0
	_icon("cup", Vector2(x + 10, box.position.y + 122), 20)
	_text(Vector2(x + 24, box.position.y + 112), best, 15)
	_icon("coin", Vector2(middle + width / 2.0 - _width(coins, 17) - 13, box.position.y + 122), 20)
	_text(Vector2(middle + width / 2.0, box.position.y + 111), coins, 17, Color("ffd45e"), 1.0)
	_big_button("again")
	_big_button("games")


## A glossy button without words.
func _plate(rect: Rect2, base: Color, down: bool, radius := 12.0) -> void:
	_round(Rect2(rect.position + Vector2(0, 3), rect.size), radius, Color(INK, 0.5), Color(INK, 0.5), 5.0)
	if down:
		rect.position.y += 1.5
	_round(rect, radius, GOLD[0], GOLD[1])
	_round(rect.grow(-1.6), radius - 1.4, INK, INK)
	_round(rect.grow(-2.4), radius - 2.2, _vivid(base, 0.98 if down else 1.12), _vivid(base, 0.55 if down else 0.68))
	_round(Rect2(rect.position + Vector2(5, 4), Vector2(rect.size.x - 10, rect.size.y * 0.40)), radius - 5.0, Color(1, 1, 1, 0.10 if down else 0.30), Color(1, 1, 1, 0.0), 1.5)


func _big_button(id: String) -> void:
	var rect := rect_of(id)
	_plate(rect, Color(COLORS[id]), _held == id)
	var width := _width(words[id], 16) + 28
	var x := rect.get_center().x - width / 2.0
	_icon(id, Vector2(x + 11, rect.get_center().y), 22)
	_text(Vector2(x + 27, rect.get_center().y - 10), words[id], 16, Color.WHITE)
