extends SceneTree

## The main menu is a hub with exactly three destinations (Den, Shop, Sky Arena); training
## lives in the Sky Arena hub and returns there.

const BUILD_INFO := preload("res://scripts/build_info.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var game_state := root.get_node("GameState")
	game_state.reset_for_tests()
	var localization := root.get_node("Localization")
	BUILD_INFO.dev_tools_override = 1

	for locale: String in ["en", "de"]:
		localization.set_locale(locale)
		for height: float in [1280.0, 1565.0, 1700.0]:
			_check_main_menu(Vector2(720.0, height), locale)

	await _check_navigation()
	BUILD_INFO.reset_for_tests()
	print("Main hubs test: valid")
	quit()


func _check_main_menu(canvas: Vector2, locale: String) -> void:
	var localization := root.get_node("Localization")
	var screen: GameScreen = load("res://scenes/screens/main_menu_screen.tscn").instantiate()
	screen.configure({"canvas_size": canvas, "safe_top_inset": 122.0, "safe_bottom_inset": 64.0})
	root.add_child(screen)
	screen.build()

	var hubs: Array[Button] = []
	for child: Node in screen.get_children():
		var button := child as Button
		if button != null and button.size.x > 400.0:
			hubs.append(button)
	var context := "(%s, %d)" % [locale, int(canvas.y)]
	assert(hubs.size() == 3, "The main menu has exactly three hub buttons %s." % context)
	var expected: Array[String] = [
		localization.text("NAV_DEN"), localization.text("NAV_SHOP"), localization.text("NAV_ARENA")
	]
	for index in 3:
		assert(_title(hubs[index]) == expected[index], "Hub %d is %s %s." % [index, expected[index], context])
		assert(hubs[index].position.x >= 0.0 and hubs[index].get_rect().end.x <= canvas.x, "Hub fits the width %s." % context)
		if index > 0:
			assert(hubs[index].position.y >= hubs[index - 1].get_rect().end.y, "Hubs never overlap %s." % context)

	var version := _find_named(screen, "VersionLabel") as Control
	assert(version != null, "The version label exists %s." % context)
	assert(hubs[2].get_rect().end.y <= version.position.y, "Hubs end above the version label %s." % context)
	assert(version.get_rect().end.y <= canvas.y - 64.0, "The version label respects the bottom inset %s." % context)

	# Only the gold pill and the settings gear remain in the top bar; gems are not shown.
	var small_buttons := 0
	for child: Node in screen.get_children():
		var button := child as Button
		if button != null and button.size.x < 100.0:
			small_buttons += 1
			assert(button.position.x > canvas.x * 0.5, "The settings gear sits at the right %s." % context)
	assert(small_buttons == 1, "The top bar has only the settings gear %s." % context)
	assert(_find_text(screen, str(game_state_gems())) == null, "The unused gem counter is gone %s." % context)

	var routes: Array[String] = []
	screen.navigation_requested.connect(func(route: String, _params: Dictionary) -> void: routes.append(route))
	for button in hubs:
		button.pressed.emit()
	assert(routes == ["den", "shop", "arena"], "Hubs open den, shop and arena %s." % context)
	screen.queue_free()


func _check_navigation() -> void:
	var app: Control = load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame

	app.call("_on_screen_navigation", "arena", {})
	assert(app.get("current_screen") == "arena", "The arena route opens the Sky Arena.")
	var arena: GameScreen = app.get("screen_router").active_screen
	var routes: Array = []
	arena.navigation_requested.connect(func(route: String, params: Dictionary) -> void: routes.append([route, params]))
	var arena_buttons: Array[Button] = []
	for child: Node in arena.get_children():
		var button := child as Button
		if button != null and button.size.x > 400.0:
			arena_buttons.append(button)
	assert(arena_buttons.size() == 2, "The Sky Arena offers flight and Flame Run.")
	arena_buttons[0].pressed.emit()
	arena_buttons[1].pressed.emit()
	assert(routes[0][0] == "flight_select", "Flight opens the flier selection.")
	assert(routes[1][0] == "training_session" and routes[1][1]["talent_id"] == "element_power", "Flame Run starts Element Power.")
	assert(routes[1][1]["return_route"] == "arena", "Flame Run returns to the Sky Arena.")

	# Leaving a Flame Run lands in the arena, not on the main menu.
	app.call("_on_screen_navigation", "training_session", routes[1][1])
	app.get("screen_router").active_screen.call("_leave")
	assert(app.get("current_screen") == "arena", "A finished Flame Run returns to the Sky Arena.")

	# Back buttons of the flier selection and the arena.
	app.call("_on_screen_navigation", "flight_select", {})
	var select: GameScreen = app.get("screen_router").active_screen
	var back_routes: Array[String] = []
	select.navigation_requested.connect(func(route: String, _params: Dictionary) -> void: back_routes.append(route))
	_find_small_button(select, "back").pressed.emit()
	assert(back_routes == ["arena"], "The flier selection goes back to the Sky Arena.")
	app.call("_on_screen_navigation", "arena", {})
	var arena_again: GameScreen = app.get("screen_router").active_screen
	var arena_back: Array[String] = []
	arena_again.navigation_requested.connect(func(route: String, _params: Dictionary) -> void: arena_back.append(route))
	_find_small_button(arena_again, "back").pressed.emit()
	assert(arena_back == ["main"], "The Sky Arena goes back to the main menu.")
	app.queue_free()
	await process_frame


func game_state_gems() -> int:
	return int(root.get_node("GameState").get("gems"))


func _find_named(node: Node, node_name: String) -> Node:
	if node.name == node_name:
		return node
	for child: Node in node.get_children():
		var found := _find_named(child, node_name)
		if found != null:
			return found
	return null


func _find_text(node: Node, text_value: String) -> Label:
	if node is Label and (node as Label).text == text_value:
		return node
	for child: Node in node.get_children():
		var found := _find_text(child, text_value)
		if found != null:
			return found
	return null


## Captioned hub buttons keep their title in a child label.
func _title(button: Button) -> String:
	if not button.text.is_empty():
		return button.text
	for child: Node in button.get_children():
		if child is Label:
			return (child as Label).text
	return ""


func _find_small_button(node: Node, kind: String) -> Button:
	if node is Button and String((node as Button).get_meta("ui_small_button_kind", "")) == kind:
		return node
	for child: Node in node.get_children():
		var found := _find_small_button(child, kind)
		if found != null:
			return found
	return null
