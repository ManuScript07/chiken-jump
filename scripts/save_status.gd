class_name SaveStatus
extends RefCounted

signal changed
var failed := false

func write(path: String, data: ConfigFile) -> bool:
	var error := SaveFile.write(path, data)
	if error != OK and not failed:
		push_warning("Could not save %s: %s" % [path.get_file(), error_string(error)])
	set_failed(error != OK)
	return not failed

func set_failed(value: bool) -> void:
	if value != failed:
		failed = value
		changed.emit()
