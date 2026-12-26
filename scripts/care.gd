class_name Care
extends RefCounted
## The dragon's needs and level. Pure numbers, no drawing, saved on the device.

signal levelled_up(level: int)

const SAVE_PATH := "user://den.json"
## Points lost per minute. A full bar lasts several hours, also while the app is closed.
const DECAY := {"food": 0.0040, "shine": 0.0030, "love": 0.0025}
## Needs never drop below this, so a child who was away for a week comes back to a sad dragon, not a lost one.
const FLOOR := 0.12
const XP_PER_LEVEL := 1.0

var needs := {"food": 0.45, "shine": 0.35, "love": 0.6}
var xp := 0.0
var level := 1
var coins := 0
var save_path := SAVE_PATH


func pass_time(seconds: float) -> void:
	for key: String in needs:
		needs[key] = maxf(minf(needs[key], FLOOR), needs[key] - DECAY[key] * seconds / 60.0)


## Fills a need. Only real improvement gives experience, so tapping a full dragon is just for fun.
func improve(key: String, amount: float) -> void:
	var before: float = needs[key]
	needs[key] = minf(1.0, before + amount)
	_learn((needs[key] - before) * 0.8)


## What a mini game brings home.
func earn(new_coins: int, experience: float) -> void:
	coins += new_coins
	_learn(experience)


func _learn(amount: float) -> void:
	xp += amount
	while xp >= XP_PER_LEVEL:
		xp -= XP_PER_LEVEL
		level += 1
		coins += 20
		levelled_up.emit(level)


func save() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the den.")
		return
	file.store_string(JSON.stringify({
		"version": 1, "needs": needs, "xp": xp, "level": level, "coins": coins,
		"saved_at": Time.get_unix_time_from_system(),
	}))


func load_saved() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary:
		return
	var stored: Variant = data.get("needs", {})
	if stored is Dictionary:
		for key: String in needs:
			needs[key] = clampf(float(stored.get(key, needs[key])), 0.0, 1.0)
	xp = clampf(float(data.get("xp", 0.0)), 0.0, XP_PER_LEVEL)
	level = maxi(1, int(data.get("level", 1)))
	coins = maxi(0, int(data.get("coins", 0)))
	pass_time(maxf(0.0, Time.get_unix_time_from_system() - float(data.get("saved_at", 0.0))))
