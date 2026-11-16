extends Node

func _ready() -> void:
	var level := preload("res://scenes/main.tscn").instantiate() as ChickenLevel
	level.start_in_lobby = true
	add_child(level)
