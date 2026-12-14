class_name CourseProgress
extends RefCounted

const PATH := "user://challenges.cfg"
const PROFILE := "_profile"
const CHECKPOINT_STARS := 5
# Historical pickup counts must not change when a published course is edited.
const LEGACY_STARS := {"light": 10, "lagoon": 13, "festival": 14, "orbit": 16, "aurora": 19}

var stars: int:
	get: return _read_count(PROFILE, "stars")

var _file := ConfigFile.new()
var _path: String
var _unsaved := 0
var _dirty := false
var _read_only := false

func _init(path: String = PATH) -> void:
	_path = path
	var error := _file.load(path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		push_warning("Cannot read challenges: " + error_string(error))
		_file.clear()
		_read_only = true

func _read_count(section: String, key: String) -> int:
	var value: Variant = _file.get_value(section, key, 0)
	return maxi(0, value) if value is int else 0

func initialize_stars(arcade_best: int) -> void:
	if _file.has_section_key(PROFILE, "stars"):
		return
	var initial := maxi(0, arcade_best)
	for id: String in LEGACY_STARS:
		if _read_count(id, "best_ms") > 0:
			initial += LEGACY_STARS[id]
	_file.set_value(PROFILE, "stars", initial)
	_dirty = true
	flush()

func track_timed(session: RunSession) -> void:
	session.star_collected.connect(_collect_timed_star.unbind(2))
	session.wave_completed.connect(flush.unbind(1), CONNECT_DEFERRED)
	session.state_changed.connect(flush.unbind(1))

func _add_stars(amount: int) -> void:
	_file.set_value(PROFILE, "stars", stars + amount)
	_dirty = true

func _collect_timed_star() -> void:
	_add_stars(1)
	_unsaved += 1
	# A browser can discard the tab without sending a pause or exit event.
	if OS.has_feature("web") or _unsaved % CHECKPOINT_STARS == 0:
		flush.call_deferred()

func best_ms(course: CourseCard) -> int:
	return _read_count(course.course_id, "best_ms")

func completed(courses: Array[CourseCard]) -> int:
	var count := 0
	for course in courses:
		if best_ms(course) > 0:
			count += 1
	return count

func selected_index(chapter: CampaignChapter) -> int:
	var id: Variant = _file.get_value("_selection", chapter.id, "")
	for i in chapter.courses.size():
		if chapter.courses[i].course_id == id:
			return i
	return 0

func remember(chapter: CampaignChapter, index: int) -> void:
	var id := chapter.courses[index].course_id
	if _file.get_value("_selection", chapter.id, "") != id:
		_file.set_value("_selection", chapter.id, id)
		_dirty = true

func register(course: CourseCard, elapsed: float, earned_stars: int) -> void:
	# A complete trial earns every stage's pickups, even on a slower replay.
	_add_stars(earned_stars)
	var duration := maxi(1, roundi(elapsed * 1000.0))
	var best := best_ms(course)
	if best == 0 or duration < best:
		_file.set_value(course.course_id, "best_ms", duration)
	flush()

func flush() -> void:
	if not _dirty or _read_only:
		return
	var temp := _path + ".tmp"
	var error := _file.save(temp)
	if error == OK:
		error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(_path))
	if error != OK:
		push_warning("Cannot save challenges: " + error_string(error))
		return
	_dirty = false
	_unsaved = 0

static func format_time(ms: int) -> String:
	var seconds := ms / 1000
	var hundredths := ms / 10 % 100
	if seconds < 60:
		return String(TranslationServer.translate(&"DURATION_SECONDS")) % [seconds, hundredths]
	return String(TranslationServer.translate(&"DURATION_MINUTES")) % [seconds / 60, seconds % 60, hundredths]
