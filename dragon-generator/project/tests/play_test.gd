extends SceneTree
## Uses the generator like a child would, through real input events, and checks the result.
## Run: godot --path . --script res://tests/play_test.gd   (add `-- --shots=DIR` for screenshots)

var screen: Node2D
var fails := 0
var shots := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += 0 if ok else 1


func tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		root.push_input(e, true)
		await process_frame


func shot(name: String) -> void:
	if shots != "":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


func _run() -> void:
	screen = load("res://main.tscn").instantiate()
	screen.save_path = "user://generator_test.json"
	DirAccess.remove_absolute(screen.save_path)
	root.add_child(screen)
	await process_frame
	screen.rng.seed = 11
	_check_parts()
	for i in 5:
		await tap(screen.button_rect("new").get_center())
		await shot("new%d" % i)
	check(screen.history.size() == 5, "every new dragon can be undone")
	var before: Dictionary = screen.current.genes.duplicate()
	var middle := 0
	for gene: String in screen.GENES:
		var rect: Rect2 = screen.selector_rect(middle)
		middle += 1
		await tap(rect.position + Vector2(rect.size.x - 10, 12))
		check(screen.current.genes[gene] == (before[gene] + 1) % DragonGenes.CHOICES[gene].size(), "right arrow changes %s" % gene)
		await tap(rect.position + Vector2(10, 12))
		check(screen.current.genes == before, "left arrow brings %s back" % gene)
	await tap(screen.button_rect("undo").get_center())
	check(screen.current.genes != before, "undo steps back")
	await tap(screen._hero.position - Vector2(0, 40))
	check(screen._hero._anim == "happy", "tapping the dragon makes it happy")
	await shot("happy")
	await tap(screen.button_rect("group").get_center())
	check(screen.showing_group and screen.group.size() == 6, "the group shows six dragons")
	for i in 3:
		await tap(screen.button_rect("more").get_center())
		await shot("group%d" % i)
	var chosen: Dictionary = screen.group[3].genes
	await tap(screen.member_rect(3).get_center())
	check(not screen.showing_group and screen.current.genes == chosen, "tapping one brings it to the stage")
	var saved: DragonGenes = screen._load_saved()
	check(saved != null and saved.genes == screen.current.genes and saved.name == screen.current.name, "the dragon is saved")
	check(DragonGenes.from_data({"genes": {"body": 99, "horns": "x"}}) != null and DragonGenes.from_data([1]) == null, "damaged saves are survived")
	DirAccess.remove_absolute(screen.save_path)
	print("RESULT: %s" % ("all good" if fails == 0 else "%d failed" % fails))
	quit(fails)


## The gene lists and the rendered parts must agree, and random dragons must follow the colour rules.
func _check_parts() -> void:
	var info := DragonSprite.info()
	check(info.bodies == Array(DragonGenes.BODIES) and info.patterns == Array(DragonGenes.PATTERNS).slice(1), "bodies and patterns match the art")
	var missing := 0
	for body in DragonGenes.BODIES:
		for gene: String in DragonSprite.PARTS:
			for choice: String in DragonGenes.CHOICES[gene]:
				if choice != "none" and not ResourceLoader.exists("res://assets/parts/%s_%s_%s.png" % [body, gene, choice]):
					missing += 1
	check(missing == 0, "every part exists for every body")
	var untranslated := 0
	for gene: String in DragonGenes.CHOICES:
		for choice: String in DragonGenes.CHOICES[gene]:
			if not Words.CHOICES["color" if gene.ends_with("_color") else gene].has(choice):
				untranslated += 1
	check(untranslated == 0, "every choice has a name")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var seen := {}
	var clashes := 0
	for i in 2000:
		var dragon := DragonGenes.random(rng)
		seen[str(dragon.genes)] = true
		clashes += 0 if dragon.colors_work() else 1
	check(seen.size() == 2000 and clashes == 0, "2000 random dragons are all different and follow the colour rules")
