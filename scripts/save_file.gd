class_name SaveFile
extends RefCounted

## ConfigFile storage that survives an interrupted or damaged write.
## Each save carries a checksum, and the last good copy stays next to it.
const CHECKSUM := "; checksum "
const TEMP := ".tmp"
const BACKUP := ".bak"
const DAMAGED := ".damaged"

## Always returns a usable profile. Falls back to the backup, then to an empty one.
static func read(path: String) -> ConfigFile:
	var config := _load(path)
	if config != null:
		return config
	if FileAccess.file_exists(path):
		# Set the broken file aside, so that the next write cannot copy it over the backup.
		push_warning("Damaged save moved aside: " + path)
		_rename(path, path + DAMAGED)
	config = _load(path + BACKUP)
	return config if config != null else ConfigFile.new()

static func write(path: String, config: ConfigFile) -> Error:
	var body := config.encode_to_text()
	var file := FileAccess.open(path + TEMP, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var stored := file.store_string(CHECKSUM + body.sha256_text() + "\n" + body)
	file.close()
	if not stored:
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(path):
		# Copy instead of renaming. The current save has to exist at every moment.
		var error := DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + BACKUP))
		if error != OK:
			push_warning("Cannot back up %s: %s" % [path, error_string(error)])
	return _rename(path + TEMP, path)

static func _load(path: String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_string(path)
	if text.begins_with(CHECKSUM):
		var line_end := text.find("\n")
		var body := text.substr(line_end + 1)
		if line_end < 0 or text.substr(CHECKSUM.length(), line_end - CHECKSUM.length()) != body.sha256_text():
			return null
		text = body
	# Saves from 0.3.0 and earlier have no checksum. Accept them if they hold any data.
	var config := ConfigFile.new()
	if config.parse(text) != OK or config.get_sections().is_empty():
		return null
	return config

static func _rename(from: String, to: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to))
