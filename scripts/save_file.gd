class_name SaveFile
extends RefCounted

## ConfigFile storage that survives an interrupted or damaged write.
## Each save carries a checksum, and the last good copy stays next to it.
const CHECKSUM := "; checksum "
const TEMP := ".tmp"
const BACKUP := ".bak"
const DAMAGED := ".damaged"
## Local profiles contain only settings, counters and item identifiers.
const PROFILE_LIMIT := 1024 * 1024

## Texts that wait for the worker, the latest one for each path.
static var _queue: Dictionary[String, String] = {}
static var _guard := Mutex.new()
static var _task := -1

## Always returns a usable profile. Falls back to the backup, then to an empty one.
static func read(path: String) -> ConfigFile:
	finish_queue()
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
	finish_queue()
	return _store(path, config.encode_to_text())

## A checkpoint during play. The disk, or an antivirus that scans it, must not
## hold a frame. Callers still write() on a pause, a result and an exit.
static func write_later(path: String, config: ConfigFile) -> void:
	if not OS.has_feature("threads"):
		write(path, config)
		return
	_guard.lock()
	var idle := _queue.is_empty()
	_queue[path] = config.encode_to_text()
	_guard.unlock()
	if idle:
		if _task != -1:
			WorkerThreadPool.wait_for_task_completion(_task)
		_task = WorkerThreadPool.add_task(_store_queue, false, "Save checkpoint")

static func finish_queue() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

static func _store_queue() -> void:
	while true:
		_guard.lock()
		if _queue.is_empty():
			_guard.unlock()
			return
		var path: String = _queue.keys()[0]
		var body := _queue[path]
		_guard.unlock()
		_store(path, body)
		_guard.lock()
		# Keep a newer text that arrived during the write.
		if _queue[path] == body:
			_queue.erase(path)
		_guard.unlock()

static func _store(path: String, body: String) -> Error:
	var text := CHECKSUM + body.sha256_text() + "\n" + body
	if text.to_utf8_buffer().size() > PROFILE_LIMIT:
		return ERR_INVALID_DATA
	var file := FileAccess.open(path + TEMP, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	# The text waits in a buffer, so a full disk reports nothing. Read it back
	# before the good save and its copy are touched.
	if FileAccess.get_file_as_string(path + TEMP) != text:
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
	var source := FileAccess.open(path, FileAccess.READ)
	if source == null or source.get_length() > PROFILE_LIMIT:
		return null
	var text := source.get_as_text()
	source.close()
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
