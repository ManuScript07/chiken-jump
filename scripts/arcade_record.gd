class_name ArcadeRecord
extends RefCounted

const PATH := "user://arcade_record.cfg"
var best := 0
var file_path: String

func _init(path: String = PATH) -> void:
	file_path = path
	var config := ConfigFile.new()
	if config.load(file_path)==OK:
		var value: Variant = config.get_value("arcade","best",0)
		if value is int:
			best = maxi(value,0)

func register(score: int) -> void:
	if score<=best:
		return
	best = score
	var config := ConfigFile.new()
	config.set_value("arcade","best",best)
	var result := config.save(file_path)
	if result!=OK:
		push_warning("Could not save the arcade record: %s" % error_string(result))
