class_name CourseProgress
extends RefCounted

const PATH := "user://challenges.cfg"
const PROFILE := "_profile"
const CHECKPOINT_STARS := 5
const DAILY := "_daily"
const FIRST_CLEAR_COINS := 5
## A repeat pays for its time like the arcade does. This much is on top when
## the time drops by at least the given share.
const RECORD_COINS := 2
const RECORD_STEP := 0.97
## Active play that earns one coin.
const COIN_MS := 12000
# Historical pickup counts must not change when a published course is edited.
const LEGACY_STARS := {"light": 10, "lagoon": 13, "festival": 14, "orbit": 16, "aurora": 19}

signal daily_finished

var stars: int:
	get: return _read_count(PROFILE, "stars")
var coins: int:
	get: return _read_count(PROFILE, "coins")
var daily_day: int:
	get: return _read_count(DAILY, "day")
var daily_count: int:
	get: return _read_count(DAILY, "count")
var daily_done: bool:
	get: return _file.get_value(DAILY, "done", false) == true
## Tests set a fixed day here.
var today := -1

var _file: ConfigFile
var _path: String
var _unsaved := 0
var _dirty := false
var _queued := 0

func _init(path: String = PATH) -> void:
	_path = path
	_file = SaveFile.read(path)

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

## Profiles from before the wallet get the coins of the levels they finished.
func initialize_wallet() -> void:
	if _file.has_section_key(PROFILE, "coins"):
		return
	_add(&"coins", finished_levels() * FIRST_CLEAR_COINS)
	flush()

func _add(key: StringName, amount: int) -> void:
	_file.set_value(PROFILE, key, _read_count(PROFILE, key) + amount)
	_dirty = true

## Lifetime totals for the statistics, which also move the task of the day.
func count(kind: StringName, amount: int) -> void:
	_add(kind.to_lower(), amount)
	refresh_day()
	if daily_done or DailyTask.kind(daily_day) != kind:
		return
	_file.set_value(DAILY, "count", daily_count + amount)
	if daily_count >= DailyTask.goal(daily_day):
		_file.set_value(DAILY, "done", true)
		_add(&"coins", DailyTask.REWARD)
		daily_finished.emit()

func total(kind: StringName) -> int:
	return _read_count(PROFILE, kind.to_lower())

## Starts the task of a new day. A clock that was turned back does not. If it had
## run far ahead, the tasks go on tomorrow. A single day back can be a journey.
func refresh_day() -> void:
	var day := DailyTask.today() if today < 0 else today
	var turned_back := day < daily_day - 1
	if day > daily_day or turned_back:
		_file.set_value(DAILY, "day", day)
		_file.set_value(DAILY, "count", 0)
		_file.set_value(DAILY, "done", turned_back)
		_dirty = true

## Coins for active time. The remainder waits for the next run.
func earn_time(seconds: float) -> int:
	var pool := _read_count(PROFILE, "coin_ms") + roundi(seconds * 1000.0)
	var earned := pool / COIN_MS
	_file.set_value(PROFILE, "coin_ms", pool % COIN_MS)
	_add(&"coins", earned)
	return earned

func owns(item: WardrobeItem) -> bool:
	if item.price > 0:
		return _owned().has(item.id)
	return finished_levels() >= item.levels

func finished_levels() -> int:
	var cleared := 0
	for section in _file.get_sections():
		cleared += int(not section.begins_with("_") and _read_count(section, "best_ms") > 0)
	return cleared

func _owned() -> Array:
	var value: Variant = _file.get_value(PROFILE, "owned", [])
	return value if value is Array else []

## The coins and the item change in the same write.
func buy(item: WardrobeItem) -> bool:
	if owns(item) or item.price <= 0 or coins < item.price:
		return false
	var was_dirty := _dirty
	var balance := coins
	var wardrobe := _owned()
	_add(&"coins", -item.price)
	_file.set_value(PROFILE, "owned", wardrobe + [item.id])
	if flush():
		return true
	# Keep unrelated, unsaved progress. Never equip an item on a failed write.
	_file.set_value(PROFILE, "coins", balance)
	_file.set_value(PROFILE, "owned", wardrobe)
	_dirty = was_dirty
	return false

func track_timed(session: RunSession) -> void:
	session.star_collected.connect(_collect_timed_star.unbind(2))
	session.wave_completed.connect(checkpoint.unbind(1), CONNECT_DEFERRED)
	session.state_changed.connect(flush.unbind(1))

func _collect_timed_star() -> void:
	count(&"STARS", 1)
	_unsaved += 1
	# A browser can discard the tab without sending a pause or exit event.
	if OS.has_feature("web") or _unsaved % CHECKPOINT_STARS == 0:
		checkpoint.call_deferred()

func best_ms(course: CourseCard) -> int:
	return _read_count(course.course_id, "best_ms")

func completed(courses: Array[CourseCard]) -> int:
	var count := 0
	for course in courses:
		if best_ms(course) > 0:
			count += 1
	return count

func selected_index(chapter: CampaignChapter) -> int:
	var id := str(_file.get_value("_selection", chapter.id, ""))
	for i in chapter.courses.size():
		if chapter.courses[i].course_id == id:
			return i
	return 0

func remember(chapter: CampaignChapter, index: int) -> void:
	var id := chapter.courses[index].course_id
	if str(_file.get_value("_selection", chapter.id, "")) != id:
		_file.set_value("_selection", chapter.id, id)
		_dirty = true

## Returns the coins for this finish.
func register(course: CourseCard, elapsed: float, earned_stars: int) -> int:
	# A complete trial earns every stage's pickups, even on a slower replay.
	count(&"STARS", earned_stars)
	count(&"LEVELS", 1)
	var duration := maxi(1, roundi(elapsed * 1000.0))
	var best := best_ms(course)
	if best == 0 or duration < best:
		_file.set_value(course.course_id, "best_ms", duration)
	var reward := FIRST_CLEAR_COINS if best == 0 else RECORD_COINS if duration <= best * RECORD_STEP else 0
	_add(&"coins", reward)
	if best > 0:
		reward += earn_time(elapsed)
	flush()
	return reward

## During play. The state change that ends the run repeats it with flush().
func checkpoint() -> void:
	if _dirty and _unsaved != _queued:
		_queued = _unsaved
		SaveFile.write_later(_path, _file)

func flush() -> bool:
	if not _dirty:
		return true
	var error := SaveFile.write(_path, _file)
	if error != OK:
		push_warning("Cannot save challenges: " + error_string(error))
		return false
	_dirty = false
	_unsaved = 0
	_queued = 0
	return true

static func format_time(ms: int) -> String:
	var seconds := ms / 1000
	var hundredths := ms / 10 % 100
	if seconds < 60:
		return String(TranslationServer.translate(&"DURATION_SECONDS")) % [seconds, hundredths]
	return String(TranslationServer.translate(&"DURATION_MINUTES")) % [seconds / 60, seconds % 60, hundredths]
