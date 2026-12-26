extends SceneTree
## Takes the menu pictures of the rocks for building, assets/piece_*.png. Needs a screen (or xvfb-run).
## godot --path . --script res://tools/shoot_pieces.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(512, 512)
	view.transparent_bg = true
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var sun := DirectionalLight3D.new()
	sun.look_at_from_position(Vector3(-0.62, 0.98, 0.58), Vector3.ZERO)
	view.add_child(sun)
	var world := DenWorld.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/world.gdshader")
	paint.set_shader_parameter("ramps", world._ramp_texture())
	var rock := MeshInstance3D.new()
	rock.material_override = paint
	view.add_child(rock)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	for kind: String in Builder.PIECES:
		rock.mesh = load("res://assets/world/piece_%s.res" % kind)
		rock.rotation.y = 0.4
		var box := rock.mesh.get_aabb()
		camera.size = 4.0
		camera.look_at_from_position(box.get_center() + Vector3(0, 6, 9), box.get_center())
		for i in 4:
			await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		# Cut out the rock, put a dark rim around it like the other menu pictures, and centre it.
		image = image.get_region(image.get_used_rect())
		var scale := 116.0 / maxi(image.get_width(), image.get_height())
		image.resize(roundi(image.get_width() * scale), roundi(image.get_height() * scale), Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGBA8)
		var card := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		var corner := (Vector2i(128, 128) - image.get_size()) / 2
		var shadow := image.duplicate() as Image
		for x in shadow.get_width():
			for y in shadow.get_height():
				shadow.set_pixel(x, y, Color(Color("24163f"), shadow.get_pixel(x, y).a))
		for i in 24:
			card.blend_rect(shadow, Rect2i(Vector2i.ZERO, shadow.get_size()), corner + Vector2i((Vector2.from_angle(i * TAU / 24) * 5.0).round()))
		card.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), corner)
		card.save_png("res://assets/piece_%s.png" % kind)
	world.free()
	quit()
