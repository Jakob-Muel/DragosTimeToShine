class_name DragonModel
extends Node3D
## One dragon in live 3D: builds the bones and the parts from its genes. DragonMotion moves the bones.

const PATH := "res://assets/dragons/"
const PARTS: Array[String] = ["horns", "wings", "tail", "crest", "ears"]
static var _rigs := {}

var dragon: DragonGenes
var rig := {}
var skeleton := Skeleton3D.new()
var paint := ShaderMaterial.new()
## Bone name -> index. Parents always come before their children.
var bones := {}
var parents: PackedInt32Array = []
## Where each bone turns, in the rest pose, from the ground between the feet.
var pivots: PackedVector3Array = []


static func rigs() -> Dictionary:
	if _rigs.is_empty():
		_rigs = JSON.parse_string(FileAccess.get_file_as_string(PATH + "rigs.json"))
	return _rigs


func _init() -> void:
	paint.shader = preload("res://shaders/dragon.gdshader")
	add_child(skeleton)


func show_dragon(new_dragon: DragonGenes) -> void:
	dragon = new_dragon
	var body := dragon.choice("body")
	rig = rigs()[body]
	for child in skeleton.get_children():
		skeleton.remove_child(child)
		child.queue_free()
	skeleton.clear_bones()
	bones.clear()
	parents.clear()
	pivots.clear()
	for bone: Array in rig.bones:
		var index := skeleton.add_bone(bone[0])
		var parent: int = bones[bone[1]] if bone[1] != "" else -1
		var pivot := Vector3(bone[2][0], bone[2][1], bone[2][2])
		bones[bone[0]] = index
		parents.append(parent)
		pivots.append(pivot)
		skeleton.set_bone_parent(index, parent)
		var rest := Transform3D(Basis.IDENTITY, pivot - (pivots[parent] if parent >= 0 else Vector3.ZERO))
		skeleton.set_bone_rest(index, rest)
		skeleton.set_bone_pose(index, rest)
	var skin := skeleton.create_skin_from_rest_transforms()
	_add_part(PATH + body + "_body.res", skin)
	for part in PARTS:
		if dragon.choice(part) != "none":
			_add_part("%s%s_%s_%s.res" % [PATH, body, part, dragon.choice(part)], skin)
	paint.set_shader_parameter("palette", DragonPalette.make(dragon))
	paint.set_shader_parameter("pattern", dragon.genes.pattern - 1)
	paint.set_shader_parameter("glow", dragon.choice("mark") == "glow" and dragon.genes.pattern > 0)
	paint.set_shader_parameter("head_center", Vector3(rig.hc[0], rig.hc[1], rig.hc[2]))
	paint.set_shader_parameter("eye_size", rig.eye)
	paint.set_shader_parameter("head_size", rig.hs)
	for key: String in ["hero", "snout", "leg", "al_tail", "al_mark", "al_neck", "al_end"]:
		paint.set_shader_parameter(key, rig[key])


func _add_part(path: String, skin: Skin) -> void:
	var part := MeshInstance3D.new()
	part.mesh = load(path)
	part.material_override = paint
	part.skin = skin
	# The wings and the tail reach far out of the rest pose, so keep the dragon from being culled too early.
	part.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 8, 8))
	skeleton.add_child(part)
	part.skeleton = part.get_path_to(skeleton)


func set_blink(amount: float) -> void:
	paint.set_shader_parameter("blink", amount)


func set_flash(amount: float) -> void:
	paint.set_shader_parameter("flash", amount)
