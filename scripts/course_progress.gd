class_name CourseProgress
extends RefCounted

const PATH := "user://challenges.cfg"
var _file := ConfigFile.new()
var _path: String

func _init(path: String = PATH) -> void:
	_path = path
	var error := _file.load(path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_warning("Cannot read challenges: " + error_string(error))
		_file.clear()

func best_ms(course: RunMode) -> int:
	var value: Variant = _file.get_value(course.course_id, "best_ms", 0)
	return maxi(0, value) if value is int else 0

func clean(course: RunMode) -> bool:
	var value: Variant = _file.get_value(course.course_id, "clean", false)
	return value is bool and value

func completed(courses: Array[RunMode], clean_only := false) -> int:
	var count := 0
	for course in courses:
		var achieved := clean(course) if clean_only else best_ms(course) > 0
		if achieved:
			count += 1
	return count

func register(course: RunMode, elapsed: float, mistakes: int) -> void:
	var duration := maxi(1, roundi(elapsed * 1000.0))
	var best := best_ms(course)
	if best == 0 or duration < best:
		_file.set_value(course.course_id, "best_ms", duration)
	if mistakes == 0:
		_file.set_value(course.course_id, "clean", true)
	var error := _file.save(_path)
	if error != OK:
		push_warning("Cannot save challenges: " + error_string(error))

static func format_time(ms: int) -> String:
	var seconds := ms / 1000
	var hundredths := ms / 10 % 100
	if seconds < 60:
		return String(TranslationServer.translate(&"DURATION_SECONDS")) % [seconds, hundredths]
	return String(TranslationServer.translate(&"DURATION_MINUTES")) % [seconds / 60, seconds % 60, hundredths]
