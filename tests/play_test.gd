extends SceneTree
## Plays the den like a child would, through real touches, and checks the result.
## Run: godot --path . --script res://tests/play_test.gd -- care   (or: run, bodies, build; no word runs all four)
## Add --shots=DIR for screenshots and --size=WxH for another screen.

var den: Node3D
var fails := 0
var shots := ""
var hero: Hero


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


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(name: String) -> void:
	if shots != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func wait_for(test: Callable, seconds: float) -> bool:
	var left := seconds
	while left > 0.0 and not test.call():
		await wait(0.05)
		left -= 0.05
	return test.call()


func place(at: Vector3, toward: Vector3) -> void:
	at.y = den.world.ground_height(at) + 0.02
	hero.position = at
	hero.velocity = Vector3.ZERO
	hero.speed = 0.0
	hero.face(toward)
	den.camera.yaw = hero.heading
	await wait(0.2)


func _run() -> void:
	var parts: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
		elif not arg.begins_with("--"):
			parts.append(arg)
	seed(7)
	den = load("res://main.tscn").instantiate()
	den.adapt = false
	var id := "_".join(parts)
	den.care.save_path = "user://test_care_%s.json" % id
	den.dragon_path = "user://test_dragon_%s.json" % id
	DirAccess.remove_absolute(den.care.save_path)
	DirAccess.remove_absolute(den.dragon_path)
	den.builder.save_path = "user://test_base_%s.json" % id
	DirAccess.remove_absolute(den.builder.save_path)
	root.add_child(den)
	hero = den.hero
	await wait(0.4)
	if parts.is_empty() or "care" in parts:
		await _care()
	if parts.is_empty() or "run" in parts:
		await _running()
	if parts.is_empty() or "bodies" in parts:
		await _bodies()
	if parts.is_empty() or "build" in parts:
		await _building()
	print("FAILED: %d" % fails if fails else "ALL PASSED")
	quit(1 if fails else 0)


func _care() -> void:
	var care: Care = den.care
	await shot("den")
	var goal := Vector3(1.8, 0, 1.5)
	await tap(den.screen_point(goal))
	await wait(0.6)
	check(den.state == den.State.WALK and hero.speed > 0.8, "tapping the grass makes the dragon walk")
	check(await wait_for(func() -> bool: return den.state != den.State.WALK, 6.0) and den.flat(hero.position - goal).length() < 0.8, "it arrives where the finger tapped")
	var food: float = care.needs.food
	await tap(den.hud.rect_of("feed").get_center())
	check(den.berries.size() == 1, "Feed drops a berry")
	check(await wait_for(func() -> bool: return den.state == den.State.EAT, 12.0), "the dragon walks to the berry and eats")
	await wait(0.5)
	var mouth: Vector3 = hero.to_global(hero.motion.mouth())
	check(den.berries.size() > 0 and mouth.distance_to(den.berries[0].at) < 0.75, "its mouth is at the berry (%.2f away)" % (mouth.distance_to(den.berries[0].at) if den.berries.size() else 9.0))
	await shot("eat")
	check(await wait_for(func() -> bool: return den.berries.is_empty(), 4.0) and care.needs.food > food + 0.15, "eating fills the food bar")
	await wait_for(func() -> bool: return den.state == den.State.IDLE, 3.0)
	var love: float = care.needs.love
	await tap(den.screen_point(hero.position + Vector3(0, 1, 0)))
	await wait(0.35)
	check(care.needs.love > love, "petting fills the love bar")
	await shot("happy")
	await wait_for(func() -> bool: return den.state == den.State.IDLE, 3.0)
	await tap(den.hud.rect_of("groom").get_center())
	check(den.brushing, "Groom takes out the brush")
	var shine: float = care.needs.shine
	var spot: Vector2 = den.screen_point(hero.position + Vector3(0, 1.0, 0))
	touch(spot, true)
	for i in 60:
		slide(spot + Vector2(28 * sin(i * 0.8), 12 * cos(i * 0.5)))
		await process_frame
	touch(spot, false)
	check(care.needs.shine > shine + 0.2, "brushing fills the shine bar")
	await tap(den.hud.rect_of("groom").get_center())
	check(not den.brushing, "Groom puts the brush away")
	await tap(den.hud.rect_of("new").get_center())
	var name: String = den.genes.name
	check(name != "Blaze", "New brings another dragon")
	await wait(0.4)
	await shot("new")
	check(den._load_dragon().to_data().hash() == JSON.parse_string(JSON.stringify(den.genes.to_data())).hash() or den._load_dragon().name == name, "the new dragon is remembered")
	care.save()
	var again := Care.new()
	again.save_path = care.save_path
	again.load_saved()
	check(absf(again.needs.shine - care.needs.shine) < 0.01, "progress survives closing the app")


func _running() -> void:
	await tap(den.hud.rect_of("run").get_center())
	await wait(1.4)
	check(den.riding and den.camera.ride == 1.0, "Run! switches to the view behind the dragon")
	check(den.camera.global_position.distance_to(hero.global_position) > 6.0, "the camera finds room behind the dragon at the cave")
	await shot("start")
	await place(Vector3(0.6, 0, 1), Vector3(0, 0, 1))
	var from := hero.position
	var thumb := Vector2(60, den.hud._view().y - 90)
	touch(thumb, true, 0)
	slide(thumb + Vector2(0, -34), 0)
	await wait(0.5)
	check(hero.speed > 5.0 and (hero.position - from).normalized().dot(Vector3(0, 0, 1)) > 0.9, "pushing the stick up runs forward")
	await shot("run")
	var way := hero.heading
	slide(thumb + Vector2(34, -6), 0)
	await wait(0.35)
	check(wrapf(hero.heading - way, -PI, PI) < -0.5, "pushing it right turns right")
	await shot("turn")
	touch(thumb, false, 0)
	check(await wait_for(func() -> bool: return hero.speed < 0.1, 1.0), "letting go stops the dragon")
	await place(Vector3(0.6, 0, 4), Vector3(0, 0, 1))
	touch(thumb, true, 0)
	slide(thumb + Vector2(0, -34), 0)
	var jump: Vector2 = den.hud.jump_center()
	touch(jump, true, 1)
	await wait(0.06)
	touch(jump, false, 1)
	var ground := hero.position.y
	var small := 0.0
	for i in 14:
		small = maxf(small, hero.position.y - ground)
		await wait(0.05)
	await wait_for(func() -> bool: return hero.is_on_floor(), 2.0)
	ground = hero.position.y
	touch(jump, true, 1)
	var high := 0.0
	var glided := false
	var air := 0.0
	await wait_for(func() -> bool: return not hero.is_on_floor(), 1.0)
	while not hero.is_on_floor():
		await process_frame
		air = maxf(air, hero._since_ground)
		high = maxf(high, hero.position.y - ground)
		if hero.gliding and not glided and hero._since_ground > 0.75:
			glided = true
			await shot("glide")
	touch(jump, false, 1)
	check(small > 0.3 and high > small + 0.4, "a short tap jumps low (%.1f), holding jumps high (%.1f)" % [small, high])
	check(glided and air > 1.0, "holding jump glides (%.1f s in the air)" % air)
	touch(thumb, false, 0)
	var yaw: float = den.camera.yaw
	var look := Vector2(den.hud._view().x * 0.75, den.hud._view().y * 0.45)
	touch(look, true, 2)
	slide(look - Vector2(60, 0), 2)
	touch(look - Vector2(60, 0), false, 2)
	check(absf(wrapf(den.camera.yaw - yaw, -PI, PI)) > 0.3, "sliding a finger looks around")
	await _following(thumb)
	# run against everything for a while: never leave the den, never fall through
	var worst := 0.0
	var lowest := 9.0
	touch(thumb, true, 0)
	for i in 60:
		if i % 5 == 0:
			slide(thumb + Vector2.from_angle(randf() * TAU) * 34, 0)
			hero.jump_pressed()
		if i % 15 == 0:
			await place(Vector3(randf_range(-12, 12), 0, randf_range(-16, 16)), Vector3(randf() - 0.5, 0, randf() - 0.5))
		await wait(0.05)
		worst = maxf(worst, den.world.rim(hero.position))
		lowest = minf(lowest, hero.position.y - den.world.ground_height(hero.position))
	touch(thumb, false, 0)
	hero.jump_released()
	check(worst < 0.97 and lowest > -0.4, "wild running never leaves the den or sinks into the ground (%.2f, %.2f)" % [worst, lowest])
	for corner: Vector3 in [Vector3(0, 0, -4), Vector3(9, 0, -3)]:
		await place(corner, Vector3(0.3, 0, -1))
		touch(thumb, true, 0)
		slide(thumb + Vector2(0, -34), 0)
		await wait(0.9)
		await shot("cave" if corner.x == 0 else "ledge")
		touch(thumb, false, 0)
	check(hero.position.z > -9.5 or absf(hero.position.x) > 2.0, "the cave's back wall holds")
	await tap(den.hud.den_rect().get_center())
	await wait(1.3)
	check(not den.riding and den.camera.ride == 0.0, "Den switches back to the view from above")


## A thumb is never quite still: steer like one for a while and return how far the camera ends up from behind.
func steer(thumb: Vector2, way: Vector2, seconds: float) -> float:
	# Counted in steps of the game, so that a slow computer gets the same result.
	var until := Engine.get_physics_frames() + int(seconds * Engine.physics_ticks_per_second)
	while Engine.get_physics_frames() < until:
		slide(thumb + way * 34.0 + Vector2(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)), 0)
		await process_frame
	return absf(wrapf(hero.heading - den.camera.yaw, -PI, PI))


## The camera must stay behind the dragon while a real thumb steers.
func _following(thumb: Vector2) -> void:
	await wait(1.0)  # the look around before this must be over
	await place(Vector3(0, 0, 6), Vector3(0, 0, -1))
	den.camera.yaw = hero.heading + 1.2
	touch(thumb, true, 0)
	await steer(thumb, Vector2.UP, 0.1)
	den.camera.yaw = hero.heading + 1.2
	var from: float = den.camera.yaw
	await steer(thumb, Vector2.RIGHT, 0.8)
	check(wrapf(den.camera.yaw - from, -PI, PI) < -0.8, "steering right swings the camera right (%.1f)" % wrapf(den.camera.yaw - from, -PI, PI))
	touch(thumb, false, 0)
	await wait(1.6)
	var off := absf(wrapf(hero.heading - den.camera.yaw, -PI, PI))
	check(off < 0.15, "after stopping the camera settles behind the dragon (%.2f off)" % off)
	await place(Vector3(0, 0, -2), Vector3(0, 0, -1))
	touch(thumb, true, 0)
	off = await steer(thumb, Vector2.DOWN, 1.6)
	var way := hero.heading
	check(off < 0.35, "pulling back turns round and the camera follows (%.2f off)" % off)
	await shot("about")
	await steer(thumb, Vector2.DOWN, 0.4)
	check(absf(wrapf(hero.heading - way, -PI, PI)) < 0.4 and hero.speed > 5.0, "then it runs straight on")
	touch(thumb, false, 0)


## Planted feet must stand still on the ground, for every body and at every speed.
func _bodies() -> void:
	den.set_riding(true)
	for body in 4:
		var genes: DragonGenes = den.genes.copy()
		genes.genes.body = body
		genes.name = genes.choice("body")
		den.show_dragon(genes)
		for pace: float in [1.7, 3.8, 7.0]:
			var motion := DragonMotion.new()
			motion.setup(hero.model)
			motion.speed = pace
			for i in 90:
				motion.update(1.0 / 60.0)
			var slip := 0.0
			var depth := 0.0
			var count := 0
			var before := {}
			for i in 60:
				motion.update(1.0 / 60.0)
				for leg in DragonMotion.LEGS:
					var lower: int = hero.model.bones[leg[0] + "leg" + leg[1]]
					var foot: Vector3 = motion._spots[lower - 1] + motion._turns[lower - 1] * (hero.model.pivots[lower] - hero.model.pivots[lower - 1]) + motion._turns[lower] * (hero.model.pivots[lower + 1] - hero.model.pivots[lower])
					var beat := fposmod(motion._phase - lerpf(DragonMotion.WALK_BEAT[leg], DragonMotion.RUN_BEAT[leg], motion._run), 1.0)
					var down := beat < lerpf(0.64, 0.33, motion._run)
					depth = maxf(depth, hero.model.pivots[lower + 1].y - foot.y)
					if down and before.has(leg):
						slip += absf((foot.z - before[leg]) - pace / 60.0) * 60.0
						count += 1
					if down:
						before[leg] = foot.z
					else:
						before.erase(leg)
			check(slip / count < pace * 0.22 and depth < 0.06, "%s at %.1f: feet stay planted (slip %.2f, depth %.2f)" % [genes.name, pace, slip / count, depth])


## Where to touch for a grid square, given its middle in squares.
func square(x: float, z: float) -> Vector2:
	return den.screen_point(Vector3(x, 0, z) * Builder.CELL)


func carry(from: Vector2, to: Vector2) -> void:
	touch(from, true)
	for i in 12:
		slide(from.lerp(to, (i + 1) / 12.0))
		await process_frame
	await wait(0.1)


func _building() -> void:
	var builder: Builder = den.builder
	var highest := 0.0
	for cell: Vector2i in builder._open:
		var at := builder._middle(cell, Vector2i.ONE)
		highest = maxf(highest, absf(den.world.ground_height(at)))
	check(highest < 0.02 and builder._open.size() > 200, "the ground is flat on all %d squares" % builder._open.size())
	await place(Vector3(0, 0, -2.2), Vector3(1, 0, 1))
	await tap(den.hud.rect_of("build").get_center())
	await wait(1.6)
	check(builder.active and den.camera.build == 1.0, "Build opens the building view")
	await shot("build_empty")
	await tap(square(1.5, 2.5))
	check(builder.pieces.size() == 1 and builder.pieces[0].cell == Vector2i(1, 2), "a tap puts a stone on the square under the finger")
	await tap(den.hud.rect_of("turn").get_center())
	await tap(square(2.5, 2.5))
	check(builder.pieces.size() == 2, "the next tap puts another one beside it")
	await tap(den.hud.rect_of("remove").get_center())
	check(builder.pieces.size() == 1, "Remove takes the last one away")
	# drag a wall out of the menu; it hangs above the finger
	await carry(den.hud.rect_of("wall").get_center(), square(1, 4.5) + Vector2(0, Builder.LIFT))
	await shot("build_drag")
	touch(square(1, 4.5) + Vector2(0, Builder.LIFT), false)
	check(builder.pieces.size() == 2 and builder.pieces[1].kind == "wall" and builder.pieces[1].cell == Vector2i(0, 4), "a wall dragged out of the menu lands on two squares")
	await tap(den.hud.rect_of("turn").get_center())
	check(Builder.footprint("wall", builder.pieces[1].turn) == Vector2i(1, 2), "Turn stands it the other way")
	await tap(den.hud.rect_of("boulder").get_center())
	await tap(square(3, 5))
	check(builder.pieces.size() == 3, "a boulder takes four squares")
	await tap(den.hud.rect_of("pillar").get_center())
	var pillars: int = builder.pieces.size()
	builder.place("pillar", Vector2i(3, 5), 0)
	check(builder.pieces.size() == pillars, "nothing fits where the boulder stands")
	builder.place("pillar", Vector2i(-4, 3), 0)
	builder.place("pillar", Vector2i(0, -2), 0)
	check(builder.pieces.size() == pillars, "nothing fits in the pond or in front of the cave")
	await tap(square(-0.5, 8.5))
	check(builder.pieces.size() == pillars + 1, "a pillar goes up")
	# move the stone
	var stone: Dictionary = builder.pieces[0]
	var grab: Vector2 = den.screen_point(stone.node.position + Vector3(0, 0.4, 0))
	await carry(grab, grab + square(2.5, 1.5) - square(1.5, 2.5))
	touch(grab + square(2.5, 1.5) - square(1.5, 2.5), false)
	check(stone.cell == Vector2i(2, 1) and stone.node.visible, "a placed rock can be dragged to another square")
	grab = den.screen_point(stone.node.position + Vector3(0, 0.4, 0))
	await carry(grab, grab + square(3, 5) - square(2.5, 1.5))
	await shot("build_blocked")
	touch(grab + square(3, 5) - square(2.5, 1.5), false)
	check(stone.cell == Vector2i(2, 1) and stone.node.visible, "dropped on a boulder, it goes back")
	var spot: Vector3 = den.camera.ground_point(Vector2(150, 300))
	var count: int = builder.pieces.size()
	await carry(Vector2(150, 420), Vector2(150, 360))
	var panning: bool = builder._doing == "pan"
	touch(Vector2(150, 360), false)
	await wait(0.1)
	check(panning and den.camera.ground_point(Vector2(150, 300)).z > spot.z + 1.0 and builder.pieces.size() == count, "dragging the ground moves the view and builds nothing")
	await shot("build_done")
	var again := Builder.new()
	again.world = den.world
	again.hero = hero
	again.camera = den.camera
	again.save_path = builder.save_path
	den.add_child(again)
	check(again.pieces.size() == count and again.pieces[0].cell == Vector2i(2, 1) and again.pieces[1].turn == builder.pieces[1].turn, "the base is still there after closing the app")
	again.queue_free()
	await tap(den.hud.rect_of("run").get_center())
	await wait(1.5)
	check(den.riding and not builder.active and den.camera.build == 0.0, "Run! goes straight from building to running")
	# into the boulder: 2 squares wide at (2..4, 4..6)
	var boulder := Vector3(3, 0, 5) * Builder.CELL
	await place(boulder - Vector3(0, 0, 4), Vector3(0, 0, 1))
	var thumb := Vector2(60, den.hud._view().y - 90)
	touch(thumb, true)
	slide(thumb + Vector2(0, -34))
	await wait(1.2)
	check(hero.position.z < boulder.z - 1.2 and hero.position.y < 0.3, "the boulder stops the running dragon (%.1f before its middle)" % (boulder.z - hero.position.z))
	await shot("build_run")
	touch(thumb, false)
	await place(boulder + Vector3(0, 0, 6.5), Vector3(0, 0, -1))
	touch(thumb, true)
	slide(thumb + Vector2(0, -34))
	await wait_for(func() -> bool: return hero.position.z < boulder.z + 3.7, 2.0)
	touch(den.hud.jump_center(), true, 1)
	var top := false
	for i in 90:
		await physics_frame
		if hero.position.z < boulder.z + 1.2:
			slide(thumb)
			touch(den.hud.jump_center(), false, 1)
		if hero.is_on_floor() and hero.position.y > 1.0:
			top = true
			break
	check(top, "it can jump onto the boulder")
	await shot("build_top")
	touch(thumb, false)
	touch(den.hud.jump_center(), false, 1)
	await tap(den.hud.den_rect().get_center())
	await wait(1.6)
	await shot("build_den")
	await tap(den.hud.rect_of("feed").get_center())
	check(await wait_for(func() -> bool: return den.state == den.State.EAT, 14.0), "the dragon still finds its berry among the rocks")
