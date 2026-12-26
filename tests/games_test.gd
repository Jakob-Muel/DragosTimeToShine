extends SceneTree
## Plays the mini games: opens them through real touches, then lets simple robots play them for a while.
## Run: godot --path . --script res://tests/games_test.gd -- flap   (or: sky, meadow, menu; no word runs all)
## Add --shots=DIR for screenshots, --size=WxH for another screen.

var den: Node3D
var arcade: Arcade
var fails := 0
var shots := ""


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func touch(at: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.pressed = down
	e.position = at
	root.push_input(e, true)


func slide(at: Vector2, finger := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	root.push_input(e, true)


func tap(at: Vector2) -> void:
	touch(at, true)
	await wait(0.05)
	touch(at, false)
	await wait(0.05)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	if shots != "":
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


## Lets the game run ahead without drawing. `robot` is called before every step.
func play_ahead(seconds: float, robot: Callable) -> void:
	var game := arcade.game
	var steps := int(seconds * 60.0)
	while steps > 0 and arcade.game == game and arcade.state != Arcade.State.RESULT:
		if arcade.state == Arcade.State.CHOOSE:
			arcade._on_button("power%d" % (randi() % arcade.powers.size()))
		robot.call(game)
		game.advance(1.0 / 60.0)
		steps -= 1


func _run() -> void:
	var parts: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
		elif arg.begins_with("--size="):
			root.size = Vector2i(int(arg.trim_prefix("--size=").get_slice("x", 0)), int(arg.get_slice("x", 1)))
		elif not arg.begins_with("--"):
			parts.append(arg)
	# Nothing is drawn except for screenshots: that is most of the work on a computer without a graphics card.
	RenderingServer.render_loop_enabled = false
	seed(7)
	den = load("res://main.tscn").instantiate()
	den.adapt = false
	var id := "games_" + "_".join(parts)
	den.care.save_path = "user://test_care_%s.json" % id
	den.dragon_path = "user://test_dragon_%s.json" % id
	den.builder.save_path = "user://test_base_%s.json" % id
	arcade = den.arcade
	arcade.save_path = "user://test_games_%s.json" % id
	for path: String in [den.care.save_path, den.dragon_path, den.builder.save_path, arcade.save_path]:
		DirAccess.remove_absolute(path)
	root.add_child(den)
	await wait(0.4)
	for part: String in ["menu", "flap", "sky", "meadow"]:
		if parts.is_empty() or part in parts:
			await call("_" + part)
	print("FAILED: %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)


func open(id: String) -> void:
	if not arcade.is_open():
		await tap(den.hud.rect_of("train").get_center())
	await tap(arcade.hud.rect_of(id).get_center())
	await wait(0.2)


func _menu() -> void:
	await tap(den.hud.rect_of("train").get_center())
	check(arcade.state == Arcade.State.MENU, "Train opens the menu with the games")
	await shot("menu")
	await tap(arcade.hud.rect_of("back").get_center())
	check(not arcade.is_open() and den.world.visible, "Den closes it again")
	for id: String in Arcade.GAMES:
		await open(id)
		check(arcade.state == Arcade.State.PLAY and arcade.playing == id and not den.world.visible, "%s starts from its picture" % id)
		await tap(arcade.hud.rect_of("pause").get_center())
		var clock: float = arcade.game.clock
		await wait(0.3)
		check(arcade.state == Arcade.State.PAUSE and arcade.game.clock == clock, "%s stands still in the break" % id)
		if id == "flap":
			await shot("pause")
		await tap(arcade.hud.rect_of("play").get_center())
		check(arcade.state == Arcade.State.PLAY, "%s goes on" % id)
		await tap(arcade.hud.rect_of("pause").get_center())
		await tap(arcade.hud.rect_of("games").get_center())
		check(arcade.state == Arcade.State.MENU and arcade.game == null, "%s goes back to the menu" % id)
		await tap(arcade.hud.rect_of("back").get_center())
	await wait(0.2)
	check(den.world.visible and den.hero.visible and den.hud.visible and den.camera.is_current(), "the den is back as before")
	await shot("den")


func _end(id: String) -> void:
	var coins: int = den.care.coins
	var game := arcade.game
	var score := game.score
	game.hearts = 1
	game.safe = 0.0
	game.hurt()
	check(arcade.state == Arcade.State.RESULT and arcade.best[id] == score, "%s ends without hearts and keeps the best score (%d)" % [id, score])
	check(den.care.coins >= coins + game.coins, "%s: the coins come home (%d)" % [id, game.coins])
	await wait(1.0)
	await shot(id + "_result")
	await tap(arcade.hud.rect_of("again").get_center())
	await wait(0.2)
	check(arcade.state == Arcade.State.PLAY and arcade.game != game and arcade.game.score == 0, "%s: Again starts a new round" % id)
	arcade.close()
	var again := Arcade.new()
	again.save_path = arcade.save_path
	again.load_saved()
	check(again.best[id] == score, "%s: the best score is still there after closing the app" % id)
	again.free()


static func flap_robot(game: FlapGame) -> void:
	var goal := 19.0
	for tower in game.towers:
		if tower.x > game.at.x - 2.6:
			goal = tower.mid
			break
	if game.at.y < goal - 1.6 and game.rise < 3.0:
		game.press(Vector2.ZERO)


func _flap() -> void:
	await open("flap")
	await wait(0.4)
	var game: FlapGame = arcade.game
	check(game.waiting and game.hearts == 3, "nothing happens before the first tap")
	await shot("flap_start")
	await tap(Vector2(150, 400))
	check(not game.waiting and (game.rise > 0.0 or game.at.y > 19.0), "a tap beats the wings")
	play_ahead(9.0, flap_robot)
	for i in 3:
		await shot("flap_%d" % i)
		play_ahead(1.3, flap_robot)
	play_ahead(60.0, flap_robot)
	check(game.score >= 15 and game.coins >= 10, "a careful player gets far (%d towers, %d coins, %d hearts left)" % [game.score, game.coins, game.hearts])
	await shot("flap_later")
	game.hearts = 3
	var hearts := game.hearts
	if not game.over:
		game.safe = 0.0
		play_ahead(3.0, func(_g: FlapGame) -> void: pass)
		check(game.hearts < hearts and game.hearts > 0, "crashing costs one heart, not the game")
		if not game.over:
			await _end("flap")
	arcade.close()


static func sky_robot(game: SkyGame) -> void:
	# Lines up with the next pest and steps aside from what comes close.
	var way := Vector2.ZERO
	for orb in game.orbs:
		var off: Vector2 = game.at - orb.at
		if off.length() < 6.0:
			way += off.normalized() * 2.0
	var best := 99.0
	var goal := 0.0
	for foe in game.foes:
		var off := Vector2(game.at.x - foe.x, game.at.y - foe.z)
		if off.length() < foe.r + 4.0:
			way.x += signf(off.x) * 2.0
		elif foe.z < game.at.y and absf(off.x) < best:
			best = absf(off.x)
			goal = -off.x
	if way == Vector2.ZERO:
		way = Vector2(clampf(goal, -1, 1), clampf(14.0 - game.at.y, -1, 1))
	game.stick = way.limit_length()


func _sky() -> void:
	await open("sky")
	await wait(0.5)
	var game: SkyGame = arcade.game
	var from := game.at
	touch(Vector2(150, 500), true)
	slide(Vector2(190, 440))
	await wait(0.1)
	check(game.at.x > from.x + 2.0 and game.at.y < from.y - 2.0, "the dragon follows the finger")
	await shot("sky_start")
	touch(Vector2(190, 440), false)
	var spots := {5: "sky_1", 11: "sky_2", 22: "sky_3", 34: "sky_4"}
	for second in 46:
		play_ahead(1.0, sky_robot)
		if second in spots:
			await shot(spots[second])
		if not game.boss().is_empty() and game.boss().age > 4.0 and not spots.has("boss"):
			spots["boss"] = true
			await shot("sky_boss")
	check(game.wave >= 4 and game.score > 200, "waves come and are beaten (wave %d, %d points, %d hearts, fire %d)" % [game.wave, game.score, game.hearts, game.fire])
	game.hearts = 3
	for second in 60:
		play_ahead(1.0, sky_robot)
		game.hearts = maxi(game.hearts, 2)
		if not game.boss().is_empty() and game.boss().age > 4.0 and not spots.has("boss"):
			spots["boss"] = true
			await shot("sky_boss")
	check(game.wave > 5, "the big cloud can be beaten (wave %d)" % game.wave)
	await _end("sky")


static func meadow_robot(game: MeadowGame) -> void:
	# Keeps away from the crowd and picks up what lies near.
	var way := Vector2.ZERO
	for foe in game.foes:
		var off: Vector2 = game.at - foe.at
		if off.length() < 6.0:
			way += off.normalized() * (6.0 - off.length()) / 3.0
	var near := 12.0
	var goal := Vector2.ZERO
	for thing in game.loot:
		var off: Vector2 = thing.at - game.at
		if off.length() < near:
			near = off.length()
			goal = off.normalized()
	game.stick = (way + goal).limit_length()


func _meadow() -> void:
	await open("meadow")
	await wait(0.5)
	var game: MeadowGame = arcade.game
	touch(Vector2(100, 480), true)
	slide(Vector2(140, 480))
	await wait(0.4)
	check(game.at.x > 1.0, "the dragon runs where the thumb points")
	await shot("meadow_start")
	touch(Vector2(140, 480), false)
	await wait(0.05)
	check(game.stick == Vector2.ZERO, "letting go stops it")
	var seen := false
	for i in 40:
		if arcade.state == Arcade.State.CHOOSE:
			seen = true
			break
		game.stick = Vector2.ZERO
		var steps := 60
		while steps > 0 and arcade.state == Arcade.State.PLAY:
			meadow_robot(game)
			game.advance(1.0 / 60.0)
			steps -= 1
	check(seen and arcade.powers.size() == 3, "a full bar offers three powers (after %d s)" % game.clock)
	await wait(0.7)
	await shot("meadow_choose")
	var chosen: String = arcade.powers[1] if seen else "flame"
	var before: int = game.levels[chosen]
	await tap(arcade.hud.rect_of("power1").get_center())
	check(arcade.state == Arcade.State.PLAY and game.levels[chosen] == before + 1, "a tap on a power takes it")
	var log := ""
	for i in 12:
		play_ahead(12.0, meadow_robot)
		if arcade.state == Arcade.State.RESULT:
			break
		log += " %d:%d/%d" % [game.clock, game.hearts, game.foes.size()]
		if i in [1, 4, 6, 8, 10]:
			await shot("meadow_%d" % i)
	print("      seconds:hearts/pests", log)
	while game.foes.size() < MeadowGame.MOST_FOES:
		game._add_foe("beetle")
	var before_ms := Time.get_ticks_usec()
	for i in 60:
		if arcade.state == Arcade.State.CHOOSE:
			arcade._on_button("power0")
		game.advance(1.0 / 60.0)
	var each := (Time.get_ticks_usec() - before_ms) / 60000.0
	check(each < 6.0, "a full meadow stays quick (%.1f ms for each step)" % each)
	check(game.clock > 60.0, "a careful player lasts a while (%d s, level %d, %d beaten, %s)" % [game.clock, game.level, game.beaten, game.levels])
	if not game.over:
		game.most_hearts = 99
		game.hearts = 99
		play_ahead(100.0, meadow_robot)
		check(game.over and arcade.won, "beating the last golem wins (after %d s)" % game.clock)
		await wait(1.0)
		await shot("meadow_result")
	arcade.close()
	await open("meadow")
	arcade.game.score = 5
	await _end("meadow") if arcade.best.meadow <= 5 else arcade.close()
