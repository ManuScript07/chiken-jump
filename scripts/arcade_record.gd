class_name ArcadeRecord
extends RefCounted

const PATH := "user://arcade_record.cfg"
const GHOST_PATH := "user://ghost_record.cfg"
var best := 0
var file_path: String
var storage := SaveStatus.new()
var _dirty := false
var _queued := -1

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

## Takes back what a slowed run has registered.
func retract(score: int) -> void:
	if best == score:
		return
	best = score
	_dirty = true
	_queued = -1

## Between waves. The state change that ends the run repeats it with flush().
func checkpoint() -> void:
	if _dirty and _queued != best:
		_queued = best
		SaveFile.write_later(file_path, _contents())

func _contents() -> ConfigFile:
	var config := ConfigFile.new()
	config.set_value("arcade", "best", best)
	return config

func flush() -> void:
	if not _dirty:
		return
	if not storage.write(file_path, _contents()):
		return
	_dirty = false
