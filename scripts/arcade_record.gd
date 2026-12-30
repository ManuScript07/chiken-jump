class_name ArcadeRecord
extends RefCounted

const PATH := "user://arcade_record.cfg"
var best := 0
var file_path: String
var _dirty := false

func _init(path: String = PATH) -> void:
	file_path = path
	var value: Variant = SaveFile.read(file_path).get_value("arcade", "best", 0)
	if value is int:
		best = maxi(value, 0)

func register(score: int) -> void:
	if score <= best:
		return
	best = score
	_dirty = true
	# A browser can discard the tab without sending a pause or exit event.
	if OS.has_feature("web"):
		flush.call_deferred()

## Called between waves and on state changes, so a record run never writes mid-jump.
func flush() -> void:
	if not _dirty:
		return
	var config := ConfigFile.new()
	config.set_value("arcade", "best", best)
	var error := SaveFile.write(file_path, config)
	if error != OK:
		push_warning("Cannot save the arcade record: " + error_string(error))
		return
	_dirty = false
