class_name PixelUi
extends Node2D
## Boxes, buttons and text on the pixel grid, in the same style as the den.

const INK := Color("1d1230")
const RIM := Color("2fa79a")
const PAPER := Color("fff8e4")
const PAPER_LOW := Color("ecd9ad")
const TEXT := Color("33244a")
const FONT: FontFile = preload("res://assets/ps2p.ttf")


## Unsafe strips at the top (camera) and bottom (home bar), in game pixels.
func insets() -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2(8, 6)
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var ratio := get_viewport_rect().size.y / maxf(1.0, window.y)
	return Vector2(maxf(8.0, safe.position.y * ratio), maxf(6.0, (window.y - safe.end.y) * ratio)).ceil()


func draw_box(rect: Rect2) -> void:
	_rounded(Rect2(rect.position + Vector2(2, 3), rect.size), INK)
	_rounded(rect, INK)
	_rounded(rect.grow(-2), RIM)
	_rounded(rect.grow(-3), PAPER)
	draw_rect(Rect2(rect.position + Vector2(5, rect.size.y - 4), Vector2(rect.size.x - 10, 1)), PAPER_LOW)


func _rounded(r: Rect2, color: Color) -> void:
	draw_rect(Rect2(r.position + Vector2(2, 0), r.size - Vector2(4, 0)), color)
	draw_rect(Rect2(r.position + Vector2(0, 2), r.size - Vector2(0, 4)), color)
	draw_rect(r.grow(-1), color)


func draw_button(rect: Rect2, label: String, base: Color, down: bool) -> void:
	var low := Color(base.r * 0.66, base.g * 0.66, base.b * 0.66)
	var high := Color(minf(1, base.r + 0.24), minf(1, base.g + 0.24), minf(1, base.b + 0.24))
	var p := rect.position
	var s := rect.size
	var sink := 3.0 if down else 0.0
	draw_rect(Rect2(p + Vector2(1, sink), Vector2(s.x - 2, s.y + 1 - sink)), INK)
	draw_rect(Rect2(p + Vector2(0, 1 + sink), Vector2(s.x, s.y - 1 - sink)), INK)
	draw_rect(Rect2(p + Vector2(2, 2 + sink), Vector2(s.x - 4, s.y - 3 - sink)), low)
	draw_rect(Rect2(p + Vector2(2, 2 + sink), Vector2(s.x - 4, s.y - 7)), base)
	draw_rect(Rect2(p + Vector2(3, 2 + sink), Vector2(s.x - 6, 1)), high)
	draw_rect(Rect2(p + Vector2(2, 3 + sink), Vector2(1, s.y - 9)), high)
	for step in [0, 3, 6]:
		for k in range(step + 1):
			draw_rect(Rect2(p + Vector2(s.x - 4 - step + k, s.y - 7 - k + sink), Vector2.ONE), low)
	draw_text(p + Vector2(s.x / 2.0, floorf((s.y - 11.0) / 2.0) + sink), label, Color.WHITE, Color("2a2440"), 0.5)


## A small triangle, pointing left (-1) or right (1).
func draw_arrow(at: Vector2, direction: int, color: Color) -> void:
	for i in 5:
		var x := at.x + (i if direction < 0 else 4 - i)
		draw_rect(Rect2(x, at.y - i, 1, i * 2 + 1), color)


func text_width(text: String) -> float:
	return FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x


## align: 0 left, 0.5 centre, 1 right.
func draw_text(at: Vector2, text: String, color: Color, shade: Color, align := 0.0) -> void:
	var base := (at + Vector2(-text_width(text) * align, FONT.get_ascent(8))).floor()
	draw_string(FONT, base + Vector2.ONE, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, shade)
	draw_string(FONT, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, color)
