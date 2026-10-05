extends "res://scripts/screens/training_session_screen.gd"


func build() -> void:
	context["talent_id"] = "element_power"
	context["return_route"] = "arena"
	super.build()
