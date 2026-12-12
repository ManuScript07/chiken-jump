class_name PlayerOptions
extends RefCounted

const PATH := "user://options.cfg"
const SKINS := [&"MINT", &"BERRY", &"HONEY", &"SKY", &"LILAC", &"PEARL"]
const COLORS := [Color("49dba1"), Color("ff516a"), Color("ffb22b"), Color("25baff"), Color("c48aff"), Color("fff3db")]
const SWITCHES := [&"MUSIC", &"SOUNDS", &"HAPTICS"]
var skin := 0
var enabled := {&"MUSIC": true, &"SOUNDS": true, &"HAPTICS": true}
var _path: String

func _init(path: String = PATH) -> void:
	_path = path
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key in SWITCHES:
		var value: Variant = file.get_value("enabled", key, true)
		if value is bool:
			enabled[key] = value
	var index: Variant = file.get_value("avatar", "skin", 0)
	if index is int and index >= 0 and index < COLORS.size():
		skin = index

func save() -> void:
	var file := ConfigFile.new()
	for key in SWITCHES:
		file.set_value("enabled", key, enabled[key])
	file.set_value("avatar", "skin", skin)
	var error := file.save(_path)
	if error != OK:
		push_warning("Cannot save preferences: " + error_string(error))
