extends GameScreen

## Sky Arena: the hub for everything that trains a dragon or sends it into a contest.

const PIXEL_ART := preload("res://scripts/ui/pixel_art.gd")


func build() -> void:
	var top_shift := safe_top_y(44.0) - 44.0
	var sky := PIXEL_ART.PixelSky.new()
	sky.size = canvas_size
	add_child(sky)

	var back := WidgetFactory.small_button("‹", Rect2(32, 44 + top_shift, 78, 72), UiTokens.CREAM)
	back.pressed.connect(navigate.bind("main", {}))
	add_child(back)
	var title := WidgetFactory.label(
		tr_text("NAV_ARENA"), 40, UiTokens.INK, HORIZONTAL_ALIGNMENT_CENTER, UiTokens.FONT_BOLD
	)
	title.position = Vector2(122, 46 + top_shift)
	title.size = Vector2(568, 67)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(title)

	var info := Panel.new()
	info.position = Vector2(40, 168 + top_shift)
	info.size = Vector2(640, 84)
	info.add_theme_stylebox_override(
		"panel",
		WidgetFactory.panel_style(UiTokens.CREAM, UiTokens.INK, 14, 5)
	)
	add_child(info)
	var info_text := WidgetFactory.label(
		tr_text("ARENA_HINT"), 27, UiTokens.INK, HORIZONTAL_ALIGNMENT_CENTER, UiTokens.FONT_BOLD
	)
	info_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	info.add_child(info_text)

	var flight_button := WidgetFactory.button(
		tr_text("ARENA_FLIGHT"),
		Rect2(72, 286 + top_shift, 576, 116),
		UiTokens.GOLD,
		Color("#d38a38")
	)
	flight_button.pressed.connect(navigate.bind("flight_select", {}))
	add_child(flight_button)
	WidgetFactory.add_button_caption(flight_button, tr_text("ARENA_FLIGHT_CAPTION"))

	var flame_button := WidgetFactory.button(
		tr_text("NAV_FLAME_RUN"),
		Rect2(72, 424 + top_shift, 576, 116),
		Color("#f47a4f"),
		Color("#a9433c")
	)
	flame_button.pressed.connect(
		navigate.bind("training_session", {"talent_id": "element_power", "return_route": "arena"})
	)
	add_child(flame_button)
	WidgetFactory.add_button_caption(flame_button, tr_text("ARENA_FLAME_CAPTION"))
