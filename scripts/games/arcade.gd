class_name Arcade
extends Node
## The mini games behind the Train button: the menu, starting and stopping a game, powers to choose, pause and result.
## While a game runs, the den is hidden and stands still.

enum State { CLOSED, MENU, PLAY, CHOOSE, PAUSE, RESULT }

const GAMES: Array[String] = ["flap", "sky", "meadow"]
const SAVE_PATH := "user://games.json"
const SOUNDS := {"fire": -17.0, "poof": -7.0, "coin": -6.0, "ouch": -1.0, "power": -3.0, "zap": -7.0, "flap": -4.0, "tap": -6.0, "shine": -15.0, "level": 0.0, "land": -4.0}

var state := State.CLOSED
var game: MiniGame
var playing := ""
var best := {"flap": 0, "sky": 0, "meadow": 0}
var powers: Array[String] = []
var won := false
var record := false
var earned := 0
var save_path := SAVE_PATH
var hud := ArcadeHud.new()

var _den: Node3D
var _sounds := {}
var _finger := -1
var _finger_at := Vector2.ZERO
var _since := 0.0
var _started := 0


func setup(den: Node3D) -> void:
	_den = den
	for id: String in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/%s.wav" % id)
		player.volume_db = SOUNDS[id]
		player.max_polyphony = 4
		add_child(player)
		_sounds[id] = player
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	layer.add_child(hud)
	hud.start(self, den)
	hud.pressed.connect(_on_button)
	load_saved()


func is_open() -> bool:
	return state != State.CLOSED


func sound(id: String) -> void:
	_sounds[id].play()


func open_menu() -> void:
	state = State.MENU
	hud.let_go()


func close() -> void:
	_stop()
	state = State.CLOSED
	_show_den(true)


func start(id: String) -> void:
	_stop()
	_show_den(false)
	playing = id
	match id:
		"flap": game = FlapGame.new()
		"sky": game = SkyGame.new()
		"meadow": game = MeadowGame.new()
	add_child(game)
	game.setup(_den)
	game.ended.connect(_on_ended)
	game.sounded.connect(sound)
	game.toasted.connect(func(key: String, value: String) -> void: hud.toast(key, value))
	if game is MeadowGame:
		game.choosing.connect(func(picks: Array[String]) -> void:
			powers = picks
			state = State.CHOOSE
			_since = 0.0
			_let_go())
	game.camera.make_current()
	state = State.PLAY
	_since = 0.0
	_let_go()
	hud.toast(game.hint())


func _stop() -> void:
	if game:
		game.queue_free()
		game = null


func _show_den(on: bool) -> void:
	if on == _den.world.visible:
		return
	_den.world.visible = on
	# The sky belongs to the den's world but is used by the games as well.
	_den.world.sky.top_level = true
	_den.world.sky.reparent(_den.world if on else self)
	_den.hero.visible = on
	_den.hero.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_den.builder.visible = on
	_den.hud.visible = on
	for berry: Dictionary in _den.berries:
		berry.node.visible = on
	_den._blob.visible = false
	_den.particles.clear()
	_den.set_process(on)
	_den.set_physics_process(on)
	_den.camera.set_process(on)
	if on:
		_den.camera.make_current()
		_den.care.pass_time((Time.get_ticks_msec() - _started) / 1000.0)
	else:
		_started = Time.get_ticks_msec()


func _process(delta: float) -> void:
	_since += delta
	if game == null:
		return
	_den._watch_speed()  # the 3D picture gets coarser if the phone is too slow
	if state == State.PLAY:
		if _finger < 0:
			game.stick = _den._keys()
		game.advance(minf(delta, 0.1))
	elif state == State.RESULT:
		game.advance(minf(delta, 0.1))  # it is over, only the picture goes on


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and state == State.PLAY:
		pause()


func pause() -> void:
	if state == State.PLAY:
		state = State.PAUSE
		_let_go()


func _on_ended(new_won: bool) -> void:
	won = new_won
	state = State.RESULT
	_since = 0.0
	_let_go()
	record = game.score > int(best[playing])
	best[playing] = maxi(best[playing], game.score)
	earned = game.coins
	sound("level" if won or record else "land")
	save()
	_den.care.earn(earned, clampf(game.clock / 240.0 + earned * 0.01, 0.0, 0.8))
	_den.care.save()


func _on_button(id: String) -> void:
	sound("tap")
	match id:
		"flap", "sky", "meadow": start(id)
		"back": close()
		"pause": pause()
		"play": state = State.PLAY
		"again": start(playing)
		"games":
			close()
			open_menu()
		"power0", "power1", "power2":
			game.choose(powers[int(id.right(1))])
			state = State.PLAY


## The first moment after a card or a result appears does not count: the thumb is still busy with the game.
func ready_for_taps() -> bool:
	return _since > (0.45 if state == State.CHOOSE else 0.7) or state not in [State.CHOOSE, State.RESULT]


# --- input ---------------------------------------------------------------------

func _let_go() -> void:
	_finger = -1
	hud.let_go()
	if game:
		game.stick = Vector2.ZERO


func input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if hud.press(event.index, event.position) or state != State.PLAY:
				return
			game.press(event.position)
			if _finger < 0:
				_finger = event.index
				_finger_at = event.position
				hud.stick_home = event.position
		else:
			if event.index == _finger:
				_let_go()
			else:
				hud.release(event.index, event.position)
	elif event is InputEventScreenDrag and event.index == _finger and state == State.PLAY:
		game.drag(event.position - _finger_at)
		_finger_at = event.position
		if game is MeadowGame:
			game.stick = hud.steer(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE, KEY_ENTER:
				if state == State.PLAY:
					game.press(Vector2.ZERO)
				elif state == State.PAUSE:
					_on_button("play")
				elif state == State.RESULT and ready_for_taps():
					_on_button("again")
			KEY_ESCAPE, KEY_P:
				_on_button({State.PLAY: "pause", State.PAUSE: "play", State.MENU: "back", State.RESULT: "games"}.get(state, ""))
			KEY_1, KEY_2, KEY_3:
				var i: int = event.physical_keycode - KEY_1
				if state == State.CHOOSE and i < powers.size():
					_on_button("power%d" % i)


## Which finger steers, for drawing the stick.
func steering() -> bool:
	return _finger >= 0


# --- saving --------------------------------------------------------------------

func save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"version": 1, "best": best}))


func load_saved() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is Dictionary and data.get("best") is Dictionary:
		for id: String in best:
			best[id] = maxi(0, int(data.best.get(id, 0)))
