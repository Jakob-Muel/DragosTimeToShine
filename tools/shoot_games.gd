extends SceneTree
## Takes the pictures of the mini games for the training menu, assets/games/*.png. Needs a screen (or xvfb-run).
## godot --path . --script res://tools/shoot_games.gd

const Test := preload("res://tests/games_test.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(828, 1794)
	seed(21)
	var den: Node3D = load("res://main.tscn").instantiate()
	den.adapt = false
	den.care.save_path = "user://pictures_care.json"
	den.dragon_path = "user://pictures_dragon.json"
	den.builder.save_path = "user://pictures_base.json"
	den.arcade.save_path = "user://pictures_games.json"
	root.add_child(den)
	await create_timer(0.3).timeout
	var arcade: Arcade = den.arcade
	RenderingServer.render_loop_enabled = false  # drawn only for the pictures
	# name, seconds to play, how far above the dragon the middle of the picture lies (part of the screen height)
	# The sky waits for the big cloud, the meadow for a crowd.
	for plan: Array in [["flap", 8.6, 0.03], ["sky", 90.0, 0.045], ["meadow", 120.0, 0.0]]:
		arcade.start(plan[0])
		arcade.hud.hide()
		arcade.hud.set_process(false)
		if plan[0] == "flap":
			arcade.game.press(Vector2.ZERO)
		for i in int(plan[1] * 60.0):
			if arcade.state == Arcade.State.CHOOSE:
				arcade._on_button("power0")
			arcade.game.hearts = arcade.game.most_hearts
			match plan[0]:
				"flap": Test.flap_robot(arcade.game)
				"sky": Test.sky_robot(arcade.game)
				"meadow": Test.meadow_robot(arcade.game)
			arcade.game.advance(1.0 / 60.0)
			if plan[0] == "sky" and not arcade.game.boss().is_empty() and arcade.game.boss().age > 5.0:
				break
			if plan[0] == "meadow" and arcade.game.clock > 30.0 and arcade.game.safe <= 0.0 and arcade.game.foes.filter(func(foe: Dictionary) -> bool: return absf(foe.at.x - arcade.game.at.x) < 8.0 and absf(foe.at.y - arcade.game.at.y) < 5.0).size() >= 10:
				break
		if plan[0] == "sky":  # closer to the big cloud than a player would dare
			var boss: Dictionary = arcade.game.boss()
			arcade.game.at = Vector2(boss.x - 6.0, boss.z + 8.5)
			arcade.game.shots.clear()
			for i in 14:
				arcade.game.show_frame(1.0 / 60.0)
			for i in 3:
				arcade.game.shots.append({"at": arcade.game.at + Vector2((i - 1) * 0.9, -4.0), "way": Vector2(0, -36), "gone": false})
			arcade.game.show_frame(1.0 / 60.0)
		arcade.state = Arcade.State.PAUSE
		arcade.game.dragon.visible = true
		var game: MiniGame = arcade.game
		var middle: float = game.camera.unproject_position(game.dragon.global_position + Vector3(0, 1, 0)).y / den.view.size.y - plan[2]
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var image := root.get_texture().get_image()
		var high := image.get_width() * 284 / 552
		image = image.get_region(Rect2i(0, clampi(int(image.get_height() * middle) - high / 2, 0, image.get_height() - high), image.get_width(), high))
		image.resize(552, 284, Image.INTERPOLATE_LANCZOS)
		image.save_png("res://assets/games/%s.png" % plan[0])
	quit()
