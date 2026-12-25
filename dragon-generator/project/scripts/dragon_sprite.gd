class_name DragonSprite
extends Node2D
## One living dragon. Its position is the ground between its feet.

const PATH := "res://assets/parts/"
const PARTS := {"wings": "wings", "horns": "horns", "tail": "tail", "crest": "crest", "ears": "ears"}
const ANIMS := {
	"idle": [["idle0", "idle1", "idle2", "idle3"], 4.0],
	"blink": [["blink0", "blink1", "blink1", "blink0"], 14.0],
	"happy": [["happy0", "happy1", "happy2", "happy3", "happy2", "happy1", "happy2", "happy3"], 9.0],
}
static var _info := {}

var dragon: DragonGenes
var _anim := "idle"
var _time := randf() * 4.0
var _blink_in := randf_range(1.0, 4.0)
var _flash := 0.0
var _dot := PlaceholderTexture2D.new()


static func info() -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string(PATH + "dragon_parts.json"))
	return _info


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://scripts/dragon.gdshader")


func show_dragon(new_dragon: DragonGenes, flash := true) -> void:
	dragon = new_dragon
	var body := dragon.choice("body")
	var boxes: Dictionary = info().boxes[body]
	var places: Array[Vector4i] = [_box(boxes.skin_skin)]
	material.set_shader_parameter("skin", load(PATH + body + "_skin_skin.png"))
	material.set_shader_parameter("pattern_bits", load(PATH + body + "_skin_pattern.png"))
	for gene: String in PARTS:
		var key := "%s_%s" % [gene, dragon.choice(gene)]
		if boxes.has(key):
			places.append(_box(boxes[key]))
			material.set_shader_parameter(gene, load("%s%s_%s.png" % [PATH, body, key]))
		else:
			places.append(Vector4i.ZERO)
	material.set_shader_parameter("boxes", places)
	material.set_shader_parameter("palette", DragonPalette.make(dragon))
	material.set_shader_parameter("pattern", dragon.genes.pattern - 1)
	material.set_shader_parameter("glow", dragon.choice("mark") == "glow" and dragon.genes.pattern > 0)
	if flash:
		_flash = 1.0
	_update_shader()
	queue_redraw()


func cheer() -> void:
	_anim = "happy"
	_time = 0.0


func _box(values: Array) -> Vector4i:
	return Vector4i(values[0], values[1], values[2], values[3])


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 4.0)
	if _anim != "idle" and _time * ANIMS[_anim][1] >= ANIMS[_anim][0].size():
		_anim = "idle"
		_time = 0.0
	if _anim == "idle":
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink_in = randf_range(1.8, 4.5)
			_anim = "blink"
			_time = 0.0
	if _anim == "happy":
		queue_redraw()
	_update_shader()


func _update_shader() -> void:
	var data: Array = ANIMS[_anim]
	var frame: String = data[0][int(_time * data[1]) % data[0].size()]
	material.set_shader_parameter("frame", info().frames.find(frame))
	material.set_shader_parameter("flash", ceilf(_flash * 4.0) / 4.0)


func _draw() -> void:
	var size: float = info().size
	var foot := Vector2(info().foot[0], info().foot[1])
	var hop := floorf(absf(sin(_time * PI * 2.25)) * 9.0) if _anim == "happy" else 0.0
	draw_texture_rect(_dot, Rect2(-foot - Vector2(0, hop), Vector2(size, size)), false)
